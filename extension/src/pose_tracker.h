// Classe exposée à Godot : webcam et inférence sur deux threads, le jeu lit la dernière pose.
#pragma once

#include "pose_model.h"
#include "webcam.h"

#include <godot_cpp/classes/image.hpp>
#include <godot_cpp/classes/ref_counted.hpp>
#include <godot_cpp/variant/dictionary.hpp>
#include <godot_cpp/variant/packed_string_array.hpp>

#include <atomic>
#include <chrono>
#include <condition_variable>
#include <memory>
#include <mutex>
#include <thread>

namespace hap {

class PoseTracker : public godot::RefCounted {
	GDCLASS(PoseTracker, godot::RefCounted)

public:
	enum Status { OFF, LOADING, RUNNING, NO_CAMERA, CAMERA_DENIED, CAMERA_ERROR, MODEL_ERROR };

	~PoseTracker() override;

	// Chemins absolus : runtime_library, webgpu_library, network, body ; prefer_gpu et threads facultatifs.
	void configure(const godot::Dictionary &options);
	godot::PackedStringArray list_cameras() const;

	void start(int camera_index);
	void stop();

	Status get_status() const { return status_; }
	godot::String get_error() const;

	// Vide tant qu'aucune pose n'existe. Clés : sequence, age, joints_3d, joints_2d, image_size.
	godot::Dictionary get_pose() const;
	// Dernière image de la webcam si elle est plus récente que `after_sequence`, sinon null.
	godot::Ref<godot::Image> get_frame(int64_t after_sequence) const;
	int64_t get_frame_sequence() const;
	godot::Dictionary get_stats() const;

	// Analyse immédiate d'une image, sur le thread appelant : tests et outils, jamais pendant le jeu.
	godot::Dictionary analyze(const godot::Ref<godot::Image> &image);

protected:
	static void _bind_methods();

private:
	using Clock = std::chrono::steady_clock;

	// Cadence moyenne, lissée.
	struct Rate {
		Clock::time_point last{};
		double hz = 0;
		void tick(Clock::time_point now);
	};

	void capture_loop(int camera_index);
	void inference_loop();
	void fail(Status status, const std::string &message);
	static godot::Dictionary to_dictionary(const Pose &pose);

	ModelConfig config_;
	std::unique_ptr<PoseModel> offline_; // pour analyze()

	std::thread capture_, inference_;
	std::atomic<bool> running_{ false };
	std::atomic<Status> status_{ OFF };

	mutable std::mutex mutex_; // protège tout ce qui suit
	std::condition_variable new_frame_;
	std::shared_ptr<const RgbImage> frame_;
	Clock::time_point frame_time_{};
	int64_t frame_sequence_ = 0;
	std::optional<Pose> pose_;
	Clock::time_point pose_time_{};
	int64_t pose_sequence_ = 0;
	Rate camera_rate_, pose_rate_;
	double inference_ms_ = 0;
	std::string error_, provider_, fallback_, camera_format_;
};

} // namespace hap

VARIANT_ENUM_CAST(hap::PoseTracker::Status);
