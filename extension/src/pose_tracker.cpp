#include "pose_tracker.h"

#include <godot_cpp/variant/packed_vector2_array.hpp>
#include <godot_cpp/variant/packed_vector3_array.hpp>
#include <godot_cpp/variant/vector2i.hpp>

#include <cstring>

using namespace godot;

namespace hap {
namespace {

constexpr auto NO_FRAME_TIMEOUT = std::chrono::seconds(5);

std::filesystem::path to_path(const Variant &value) {
	const CharString utf8 = String(value).utf8();
	return std::filesystem::path(reinterpret_cast<const char8_t *>(utf8.get_data()));
}

double seconds(std::chrono::steady_clock::duration d) {
	return std::chrono::duration<double>(d).count();
}

} // namespace

void PoseTracker::Rate::tick(Clock::time_point now) {
	if (last != Clock::time_point{}) {
		const double dt = seconds(now - last);
		if (dt > 0) {
			hz = hz == 0 ? 1 / dt : hz + (1 / dt - hz) * 0.1;
		}
	}
	last = now;
}

PoseTracker::~PoseTracker() {
	stop();
}

void PoseTracker::configure(const Dictionary &o) {
	ERR_FAIL_COND_MSG(running_, "PoseTracker: stop() before configure().");
	config_.runtime_library = to_path(o.get("runtime_library", ""));
	config_.webgpu_library = to_path(o.get("webgpu_library", ""));
	config_.network = to_path(o.get("network", ""));
	config_.body = to_path(o.get("body", ""));
	config_.prefer_gpu = o.get("prefer_gpu", false);
	config_.threads = std::max(1, int(o.get("threads", 4)));
	offline_.reset();
}

PackedStringArray PoseTracker::list_cameras() const {
	PackedStringArray result;
	try {
		for (const std::string &name : Webcam().names()) {
			result.push_back(String::utf8(name.c_str()));
		}
	} catch (const std::exception &e) {
		WARN_PRINT(String("PoseTracker: ") + String::utf8(e.what()));
	}
	return result;
}

void PoseTracker::start(int camera_index) {
	stop();
	{
		std::lock_guard lock(mutex_);
		frame_.reset();
		pose_.reset();
		camera_rate_ = pose_rate_ = {};
		inference_ms_ = 0;
		error_.clear();
		provider_.clear();
		fallback_.clear();
		camera_format_.clear();
	}
	status_ = LOADING;
	running_ = true;
	capture_ = std::thread(&PoseTracker::capture_loop, this, camera_index);
	inference_ = std::thread(&PoseTracker::inference_loop, this);
}

void PoseTracker::stop() {
	{
		std::lock_guard lock(mutex_);
		running_ = false;
	}
	new_frame_.notify_all();
	if (capture_.joinable()) {
		capture_.join();
	}
	if (inference_.joinable()) {
		inference_.join();
	}
	status_ = OFF;
}

void PoseTracker::fail(Status status, const std::string &message) {
	std::lock_guard lock(mutex_);
	if (running_) { // la première erreur l'emporte
		error_ = message;
		status_ = status;
		running_ = false;
	}
	new_frame_.notify_all();
}

void PoseTracker::capture_loop(int camera_index) {
	try {
		Webcam camera;
		camera.open(camera_index);
		auto last = Clock::now();
		while (running_) {
			auto image = std::make_shared<RgbImage>();
			double age = 0;
			if (!camera.read(*image, age)) {
				if (Clock::now() - last > NO_FRAME_TIMEOUT) {
					throw CameraError(CameraError::FAILED, "camera sends no image");
				}
				std::this_thread::sleep_for(std::chrono::milliseconds(2));
				continue;
			}
			last = Clock::now();
			{
				std::lock_guard lock(mutex_);
				frame_ = std::move(image);
				frame_time_ = last - std::chrono::duration_cast<Clock::duration>(std::chrono::duration<double>(age));
				frame_sequence_++;
				camera_rate_.tick(last);
				camera_format_ = camera.format();
			}
			new_frame_.notify_one();
		}
	} catch (const CameraError &e) {
		fail(e.kind == CameraError::NOT_FOUND ? NO_CAMERA : e.kind == CameraError::DENIED ? CAMERA_DENIED : CAMERA_ERROR, e.what());
	} catch (const std::exception &e) {
		fail(CAMERA_ERROR, e.what());
	}
}

void PoseTracker::inference_loop() {
	try {
		PoseModel model(config_);
		{
			std::lock_guard lock(mutex_);
			provider_ = model.provider();
			fallback_ = model.fallback_reason();
		}
		int64_t done = 0;
		{
			std::lock_guard lock(mutex_);
			done = frame_sequence_; // les images arrivées pendant le chargement sont périmées
		}
		while (true) {
			std::shared_ptr<const RgbImage> image;
			Clock::time_point captured;
			{
				std::unique_lock lock(mutex_);
				new_frame_.wait(lock, [&] { return !running_ || (frame_ && frame_sequence_ != done); });
				if (!running_) {
					return;
				}
				image = frame_;
				captured = frame_time_;
				done = frame_sequence_;
			}
			const auto begin = Clock::now();
			Pose pose = model.estimate(*image);
			const auto end = Clock::now();
			std::lock_guard lock(mutex_);
			pose_ = pose;
			pose_time_ = captured;
			pose_sequence_++;
			pose_rate_.tick(end);
			const double ms = seconds(end - begin) * 1e3;
			inference_ms_ = inference_ms_ == 0 ? ms : inference_ms_ + (ms - inference_ms_) * 0.1;
			if (running_) {
				status_ = RUNNING;
			}
		}
	} catch (const std::exception &e) {
		fail(MODEL_ERROR, e.what());
	}
}

String PoseTracker::get_error() const {
	std::lock_guard lock(mutex_);
	return String::utf8(error_.c_str());
}

Dictionary PoseTracker::to_dictionary(const Pose &pose) {
	PackedVector3Array j3;
	PackedVector2Array j2;
	j3.resize(JOINT_COUNT);
	j2.resize(JOINT_COUNT);
	for (int i = 0; i < JOINT_COUNT; i++) {
		j3.set(i, Vector3(pose.joints_3d[i][0], pose.joints_3d[i][1], pose.joints_3d[i][2]));
		j2.set(i, Vector2(pose.joints_2d[i].x, pose.joints_2d[i].y));
	}
	Dictionary d;
	d["joints_3d"] = j3;
	d["joints_2d"] = j2;
	d["image_size"] = Vector2i(pose.image_width, pose.image_height);
	return d;
}

Dictionary PoseTracker::get_pose() const {
	std::optional<Pose> pose;
	int64_t sequence;
	double age;
	{
		std::lock_guard lock(mutex_);
		pose = pose_;
		sequence = pose_sequence_;
		age = seconds(Clock::now() - pose_time_);
	}
	if (!pose) {
		return {};
	}
	Dictionary d = to_dictionary(*pose);
	d["sequence"] = sequence;
	d["age"] = age;
	return d;
}

int64_t PoseTracker::get_frame_sequence() const {
	std::lock_guard lock(mutex_);
	return frame_sequence_;
}

Ref<Image> PoseTracker::get_frame(int64_t after_sequence) const {
	std::shared_ptr<const RgbImage> frame;
	{
		std::lock_guard lock(mutex_);
		if (frame_sequence_ <= after_sequence) {
			return {};
		}
		frame = frame_;
	}
	if (!frame) {
		return {};
	}
	PackedByteArray bytes;
	bytes.resize(int64_t(frame->data.size()));
	std::memcpy(bytes.ptrw(), frame->data.data(), frame->data.size());
	return Image::create_from_data(frame->width, frame->height, false, Image::FORMAT_RGB8, bytes);
}

Dictionary PoseTracker::get_stats() const {
	std::lock_guard lock(mutex_);
	Dictionary d;
	d["camera_hz"] = camera_rate_.hz;
	d["camera_format"] = String::utf8(camera_format_.c_str());
	d["pose_hz"] = pose_rate_.hz;
	d["inference_ms"] = inference_ms_;
	d["provider"] = String::utf8(provider_.c_str());
	d["gpu_fallback"] = String::utf8(fallback_.c_str());
	return d;
}

Dictionary PoseTracker::analyze(const Ref<Image> &image) {
	ERR_FAIL_COND_V(image.is_null() || image->is_empty(), {});
	Ref<Image> rgb = image;
	if (image->get_format() != Image::FORMAT_RGB8) {
		rgb = image->duplicate();
		rgb->convert(Image::FORMAT_RGB8);
	}
	try {
		if (!offline_) {
			offline_ = std::make_unique<PoseModel>(config_);
		}
		const PackedByteArray bytes = rgb->get_data();
		RgbImage input;
		input.width = rgb->get_width();
		input.height = rgb->get_height();
		input.data.assign(bytes.ptr(), bytes.ptr() + int64_t(input.width) * input.height * 3);
		offline_->reset_tracking();
		return to_dictionary(offline_->estimate(input));
	} catch (const std::exception &e) {
		std::lock_guard lock(mutex_);
		error_ = e.what();
		return {};
	}
}

void PoseTracker::_bind_methods() {
	ClassDB::bind_method(D_METHOD("configure", "options"), &PoseTracker::configure);
	ClassDB::bind_method(D_METHOD("list_cameras"), &PoseTracker::list_cameras);
	ClassDB::bind_method(D_METHOD("start", "camera_index"), &PoseTracker::start, DEFVAL(0));
	ClassDB::bind_method(D_METHOD("stop"), &PoseTracker::stop);
	ClassDB::bind_method(D_METHOD("get_status"), &PoseTracker::get_status);
	ClassDB::bind_method(D_METHOD("get_error"), &PoseTracker::get_error);
	ClassDB::bind_method(D_METHOD("get_pose"), &PoseTracker::get_pose);
	ClassDB::bind_method(D_METHOD("get_frame", "after_sequence"), &PoseTracker::get_frame, DEFVAL(0));
	ClassDB::bind_method(D_METHOD("get_frame_sequence"), &PoseTracker::get_frame_sequence);
	ClassDB::bind_method(D_METHOD("get_stats"), &PoseTracker::get_stats);
	ClassDB::bind_method(D_METHOD("analyze", "image"), &PoseTracker::analyze);
	BIND_ENUM_CONSTANT(OFF);
	BIND_ENUM_CONSTANT(LOADING);
	BIND_ENUM_CONSTANT(RUNNING);
	BIND_ENUM_CONSTANT(NO_CAMERA);
	BIND_ENUM_CONSTANT(CAMERA_DENIED);
	BIND_ENUM_CONSTANT(CAMERA_ERROR);
	BIND_ENUM_CONSTANT(MODEL_ERROR);
}

} // namespace hap
