// Calculs purs de la chaîne de pose, sans Godot, SDL ni ONNX Runtime.
// Découpage et vecteur CLIFF portés de instanthmr/inference.py (InstantHMR, Apache-2.0,
// https://github.com/Naturalpad-studio/InstantHMR, commit 6b187ea) ; suivi de zone porté de RoiTracker.kt.
#pragma once

#include <array>
#include <cstdint>
#include <optional>
#include <vector>

namespace hap {

constexpr int JOINT_COUNT = 70;

struct Vec2 {
	float x = 0, y = 0;
};

// Boîte en pixels de l'image.
struct Box {
	double x1 = 0, y1 = 0, x2 = 0, y2 = 0;
};

// Image RGB 8 bits, lignes contiguës de haut en bas.
struct RgbImage {
	int width = 0, height = 0;
	std::vector<uint8_t> data;
	bool valid() const { return width > 0 && height > 0 && data.size() == size_t(width) * height * 3; }
};

// Carré découpé, aux bornes entières (largeur et hauteur peuvent différer d'un pixel).
struct Crop {
	int x = 0, y = 0, width = 0, height = 0;
	std::array<float, 3> cliff{};
};

// Focale supposée quand la caméra n'est pas calibrée : 1,05 fois la diagonale de l'image.
double default_focal(int width, int height);

Crop make_crop(const Box &box, int image_width, int image_height, double focal);

// Tenseur 3 × size × size, normalisé ImageNet ; noir hors de l'image.
void fill_tensor(const RgbImage &image, const Crop &crop, int size, float *out);

// Points du modèle ([-1, 1] dans le carré) vers les pixels de l'image.
void joints_to_image(const float *normalized, const Crop &crop, std::array<Vec2, JOINT_COUNT> &out);

// Zone de la personne déduite des points du haut du corps de l'image précédente.
// Au départ, ou si le suivi est perdu, l'image entière.
class RoiTracker {
public:
	Box current(int width, int height) const;
	void update(const std::array<Vec2, JOINT_COUNT> &joints, int width, int height);
	void reset() { box_.reset(); }
	bool tracking() const { return box_.has_value(); }

private:
	std::optional<Box> box_;
};

} // namespace hap
