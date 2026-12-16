// InstantHMR et le corps MHR, exécutés par ONNX Runtime.
#pragma once

#include "pose_math.h"

#include <filesystem>
#include <memory>
#include <string>

namespace hap {

struct Pose {
	std::array<std::array<float, 3>, JOINT_COUNT> joints_3d{}; // mètres, centré sur le corps, y vers le bas
	std::array<Vec2, JOINT_COUNT> joints_2d{}; // pixels de l'image
	int image_width = 0, image_height = 0;
};

struct ModelConfig {
	std::filesystem::path runtime_library; // libonnxruntime.so ou onnxruntime.dll
	std::filesystem::path webgpu_library; // plugin WebGPU, facultatif
	std::filesystem::path network; // instanthmr-medium-commercial.onnx
	std::filesystem::path body; // mhr-body.onnx
	bool prefer_gpu = false;
	int threads = 4;
};

// Pas de synchronisation : un seul thread à la fois. Les erreurs sont des std::exception.
class PoseModel {
public:
	explicit PoseModel(const ModelConfig &config);
	~PoseModel();

	Pose estimate(const RgbImage &image);
	void reset_tracking();

	// "webgpu" ou "cpu" : ce qui est réellement utilisé, après repli éventuel.
	const std::string &provider() const;
	// Raison du repli sur le processeur, vide sinon.
	const std::string &fallback_reason() const;

private:
	struct Impl;
	std::unique_ptr<Impl> impl_;
};

} // namespace hap
