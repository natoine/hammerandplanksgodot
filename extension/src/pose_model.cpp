#include "pose_model.h"

#define ORT_API_MANUAL_INIT
#include <onnxruntime_cxx_api.h>

#include <mutex>
#include <stdexcept>

#ifdef _WIN32
#include <windows.h>
#else
#include <dlfcn.h>
#endif

namespace hap {
namespace {

// Bibliothèque chargée par chemin absolu : sous Windows, System32 contient souvent un autre onnxruntime.dll.
// Elle reste chargée jusqu'à la fin du processus, comme l'environnement ONNX Runtime.
void load_runtime(const std::filesystem::path &path) {
	static std::mutex mutex;
	static bool loaded = false;
	std::lock_guard lock(mutex);
	if (loaded) {
		return;
	}
#ifdef _WIN32
	HMODULE library = LoadLibraryExW(path.c_str(), nullptr, LOAD_WITH_ALTERED_SEARCH_PATH);
	if (!library) {
		throw std::runtime_error("ONNX Runtime not loaded: " + path.string() + " (error " + std::to_string(GetLastError()) + ")");
	}
	auto get_base = reinterpret_cast<const OrtApiBase *(ORT_API_CALL *)()>(
			reinterpret_cast<void *>(GetProcAddress(library, "OrtGetApiBase")));
#else
	void *library = dlopen(path.c_str(), RTLD_NOW | RTLD_LOCAL);
	if (!library) {
		throw std::runtime_error(std::string("ONNX Runtime not loaded: ") + dlerror());
	}
	auto get_base = reinterpret_cast<const OrtApiBase *(*)()>(dlsym(library, "OrtGetApiBase"));
#endif
	const OrtApi *api = get_base ? get_base()->GetApi(ORT_API_VERSION) : nullptr;
	if (!api) {
		throw std::runtime_error("ONNX Runtime is too old: " + path.string());
	}
	Ort::InitApi(api);
	loaded = true;
}

Ort::Env &environment() {
	// Jamais détruit : l'ordre de destruction en fin de processus n'est pas garanti avec le plugin GPU.
	static Ort::Env *env = new Ort::Env(ORT_LOGGING_LEVEL_ERROR, "hap");
	return *env;
}

void add_webgpu(Ort::SessionOptions &options, const std::filesystem::path &library) {
	static std::mutex mutex;
	static bool registered = false;
	std::lock_guard lock(mutex);
	if (!registered) {
		if (!std::filesystem::exists(library)) {
			throw std::runtime_error("WebGPU plugin not found: " + library.string());
		}
		environment().RegisterExecutionProviderLibrary("webgpu", library.native());
		registered = true;
	}
	for (const auto &device : environment().GetEpDevices()) {
		if (std::string(device.EpName()) == "WebGpuExecutionProvider") {
			// Un seul périphérique accepté : Dawn choisit lui-même la carte la plus puissante.
			options.AppendExecutionProvider_V2(environment(), { device }, std::unordered_map<std::string, std::string>{});
			return;
		}
	}
	throw std::runtime_error("no WebGPU device");
}

int read_image_size(const Ort::Session &session) {
	Ort::AllocatorWithDefaultOptions allocator;
	auto value = session.GetModelMetadata().LookupCustomMetadataMapAllocated("image_size", allocator);
	if (!value) {
		throw std::runtime_error("model without image_size metadata");
	}
	return std::stoi(value.get());
}

} // namespace

struct PoseModel::Impl {
	std::optional<Ort::Session> network, body;
	Ort::MemoryInfo memory = Ort::MemoryInfo::CreateCpu(OrtArenaAllocator, OrtMemTypeDefault);
	int size = 0;
	std::vector<float> tensor;
	RoiTracker tracker;
	std::string provider = "cpu", fallback;
};

PoseModel::PoseModel(const ModelConfig &config) {
	load_runtime(config.runtime_library);
	impl_ = std::make_unique<Impl>();
	Impl &m = *impl_;
	for (const auto &path : { config.network, config.body }) {
		if (!std::filesystem::exists(path)) {
			throw std::runtime_error("model not found: " + path.string());
		}
	}
	auto cpu_options = [&] {
		Ort::SessionOptions options;
		options.SetIntraOpNumThreads(config.threads);
		// Sans attente active : les threads ne volent pas de temps au rendu entre deux images.
		options.AddConfigEntry("session.intra_op.allow_spinning", "0");
		return options;
	};
	if (config.prefer_gpu) {
		try {
			Ort::SessionOptions options;
			add_webgpu(options, config.webgpu_library);
			m.network.emplace(environment(), config.network.c_str(), options);
			m.provider = "webgpu";
		} catch (const std::exception &e) {
			m.network.reset();
			m.fallback = e.what();
		}
	}
	if (!m.network) {
		m.network.emplace(environment(), config.network.c_str(), cpu_options());
	}
	// Le corps reste sur le processeur : 2 ms, plus rapide que sur GPU.
	m.body.emplace(environment(), config.body.c_str(), cpu_options());
	m.size = read_image_size(*m.network);
	m.tensor.resize(size_t(3) * m.size * m.size);
}

PoseModel::~PoseModel() = default;

Pose PoseModel::estimate(const RgbImage &image) {
	if (!image.valid()) {
		throw std::runtime_error("invalid image");
	}
	Impl &m = *impl_;
	Crop crop = make_crop(m.tracker.current(image.width, image.height), image.width, image.height,
			default_focal(image.width, image.height));
	fill_tensor(image, crop, m.size, m.tensor.data());

	const int64_t image_shape[] = { 1, 3, m.size, m.size }, cliff_shape[] = { 1, 3 };
	Ort::Value inputs[] = {
		Ort::Value::CreateTensor<float>(m.memory, m.tensor.data(), m.tensor.size(), image_shape, 4),
		Ort::Value::CreateTensor<float>(m.memory, crop.cliff.data(), crop.cliff.size(), cliff_shape, 2),
	};
	const char *input_names[] = { "image", "cliff_cond" };
	const char *output_names[] = { "mhr_params", "shape_params", "joints_2d" };
	auto out = m.network->Run(Ort::RunOptions{ nullptr }, input_names, inputs, 2, output_names, 3);

	Pose pose;
	pose.image_width = image.width;
	pose.image_height = image.height;
	joints_to_image(out[2].GetTensorData<float>(), crop, pose.joints_2d);
	m.tracker.update(pose.joints_2d, image.width, image.height);

	// Seulement joints_3d : le maillage (18 439 sommets) est inutile au jeu.
	const char *body_inputs[] = { "mhr_params", "shape_params" };
	const char *body_outputs[] = { "joints_3d" };
	auto joints = m.body->Run(Ort::RunOptions{ nullptr }, body_inputs, out.data(), 2, body_outputs, 1);
	const float *p = joints[0].GetTensorData<float>();
	for (int i = 0; i < JOINT_COUNT; i++) {
		pose.joints_3d[i] = { p[3 * i], p[3 * i + 1], p[3 * i + 2] };
	}
	return pose;
}

void PoseModel::reset_tracking() {
	impl_->tracker.reset();
}

const std::string &PoseModel::provider() const {
	return impl_->provider;
}

const std::string &PoseModel::fallback_reason() const {
	return impl_->fallback;
}

} // namespace hap
