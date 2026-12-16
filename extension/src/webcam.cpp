#include "webcam.h"

#include <SDL3/SDL.h>

#include <cstring>

namespace hap {
namespace {

constexpr int WIDTH = 640, HEIGHT = 480, FPS = 30;

std::vector<SDL_CameraID> camera_ids() {
	int count = 0;
	SDL_CameraID *ids = SDL_GetCameras(&count);
	std::vector<SDL_CameraID> result(ids, ids + (ids ? count : 0));
	SDL_free(ids);
	return result;
}

} // namespace

Webcam::Webcam() {
	SDL_SetHint(SDL_HINT_NO_SIGNAL_HANDLERS, "1"); // laisser Ctrl+C à Godot
	if (!SDL_InitSubSystem(SDL_INIT_CAMERA)) {
		throw CameraError(CameraError::FAILED, SDL_GetError());
	}
}

Webcam::~Webcam() {
	if (camera_) {
		SDL_CloseCamera(camera_);
	}
	SDL_QuitSubSystem(SDL_INIT_CAMERA);
}

std::vector<std::string> Webcam::names() const {
	std::vector<std::string> result;
	for (SDL_CameraID id : camera_ids()) {
		const char *name = SDL_GetCameraName(id);
		result.emplace_back(name ? name : "");
	}
	return result;
}

void Webcam::open(int index) {
	const auto ids = camera_ids();
	if (index < 0 || index >= int(ids.size())) {
		throw CameraError(CameraError::NOT_FOUND, "no camera");
	}
	// SDL choisit le format matériel le plus proche et convertit (YUY2, NV12, MJPEG...) vers celui-ci.
	SDL_CameraSpec wanted{};
	wanted.format = SDL_PIXELFORMAT_RGB24;
	wanted.colorspace = SDL_COLORSPACE_SRGB;
	wanted.width = WIDTH;
	wanted.height = HEIGHT;
	wanted.framerate_numerator = FPS;
	wanted.framerate_denominator = 1;
	camera_ = SDL_OpenCamera(ids[index], &wanted);
	if (!camera_) {
		throw CameraError(CameraError::FAILED, SDL_GetError());
	}
}

bool Webcam::read(RgbImage &out, double &age_s) {
	if (!approved_) {
		const auto state = SDL_GetCameraPermissionState(camera_);
		if (state < 0) {
			throw CameraError(CameraError::DENIED, "camera access denied");
		}
		if (state == 0) {
			return false;
		}
		approved_ = true;
		SDL_CameraSpec spec{};
		if (SDL_GetCameraFormat(camera_, &spec)) {
			format_ = std::to_string(spec.width) + "x" + std::to_string(spec.height) + " @ " +
					std::to_string(spec.framerate_denominator ? spec.framerate_numerator / spec.framerate_denominator : 0);
		}
	}
	// On vide la file : seule l'image la plus récente compte.
	Uint64 timestamp = 0;
	SDL_Surface *frame = nullptr;
	for (Uint64 t = 0; SDL_Surface *next = SDL_AcquireCameraFrame(camera_, &t);) {
		if (frame) {
			SDL_ReleaseCameraFrame(camera_, frame);
		}
		frame = next;
		timestamp = t;
	}
	if (!frame) {
		return false;
	}
	const bool ok = frame->format == SDL_PIXELFORMAT_RGB24;
	if (ok) {
		out.width = frame->w;
		out.height = frame->h;
		const size_t row = size_t(frame->w) * 3;
		out.data.resize(row * frame->h);
		for (int y = 0; y < frame->h; y++) {
			std::memcpy(out.data.data() + y * row, static_cast<const uint8_t *>(frame->pixels) + y * frame->pitch, row);
		}
	}
	SDL_ReleaseCameraFrame(camera_, frame);
	if (!ok) {
		throw CameraError(CameraError::FAILED, "unexpected camera format");
	}
	const Uint64 now = SDL_GetTicksNS();
	age_s = timestamp > 0 && timestamp <= now ? double(now - timestamp) / 1e9 : 0;
	return true;
}

} // namespace hap
