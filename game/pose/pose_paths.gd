class_name PosePaths
extends RefCounted
## Emplacement des bibliothèques et des modèles, dans l'éditeur et dans le jeu exporté.

const NETWORK := "instanthmr-medium-commercial.onnx"
const BODY := "mhr-body.onnx"


static func tracker_options(prefer_gpu := false, threads := 4) -> Dictionary:
	var exported := OS.has_feature("template")
	var executable_dir := OS.get_executable_path().get_base_dir()
	var libraries := executable_dir if exported else ProjectSettings.globalize_path("res://addons/hap_pose/bin")
	var models := executable_dir.path_join("models") if exported \
			else ProjectSettings.globalize_path("res://").path_join("../models").simplify_path()
	var windows := OS.get_name() == "Windows"
	return {
		"runtime_library": libraries.path_join("onnxruntime.dll" if windows else "libonnxruntime.so"),
		"webgpu_library": libraries.path_join(
				"onnxruntime_providers_webgpu.dll" if windows else "libonnxruntime_providers_webgpu.so"),
		"network": models.path_join(NETWORK),
		"body": models.path_join(BODY),
		"prefer_gpu": prefer_gpu,
		"threads": threads,
	}
