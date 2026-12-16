// Webcam par SDL3. Toutes les méthodes s'appellent depuis le même thread.
#pragma once

#include "pose_math.h"

#include <stdexcept>
#include <string>
#include <vector>

struct SDL_Camera;

namespace hap {

struct CameraError : std::runtime_error {
	enum Kind { NOT_FOUND, DENIED, FAILED } kind;
	CameraError(Kind kind, const std::string &message) : std::runtime_error(message), kind(kind) {}
};

class Webcam {
public:
	Webcam(); // initialise SDL ; CameraError en cas d'échec
	~Webcam();
	Webcam(const Webcam &) = delete;
	Webcam &operator=(const Webcam &) = delete;

	std::vector<std::string> names() const;
	void open(int index);

	// Vrai si une nouvelle image RGB a été copiée. Ne bloque pas.
	// age_s : temps écoulé depuis la capture, selon SDL.
	bool read(RgbImage &out, double &age_s);
	std::string format() const { return format_; }

private:
	SDL_Camera *camera_ = nullptr;
	bool approved_ = false;
	std::string format_;
};

} // namespace hap
