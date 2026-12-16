#include "pose_math.h"

#include <algorithm>
#include <cmath>
#include <limits>

namespace hap {
namespace {

constexpr double CROP_EXPAND = 1.2;
constexpr double FOCAL_DIAGONAL = 1.05;
constexpr float MEAN[3] = { 0.485f, 0.456f, 0.406f };
constexpr float STD[3] = { 0.229f, 0.224f, 0.225f };

// Nez, yeux, oreilles, épaules, coudes, acromions, cou : visibles quand le joueur est cadré en buste.
constexpr int UPPER_BODY[] = { 0, 1, 2, 3, 4, 5, 6, 7, 8, 67, 68, 69 };
constexpr double ROI_MARGIN = 0.35;
constexpr double ROI_SMOOTHING = 0.5;
constexpr double ROI_MIN_SIDE = 0.15;

} // namespace

double default_focal(int width, int height) {
	return FOCAL_DIAGONAL * std::hypot(width, height);
}

Crop make_crop(const Box &b, int w, int h, double focal) {
	const double cx = (b.x1 + b.x2) / 2, cy = (b.y1 + b.y2) / 2;
	const double size = std::max(b.x2 - b.x1, b.y2 - b.y1);
	const double side = size * CROP_EXPAND;
	Crop c;
	c.x = int(std::floor(cx - side / 2));
	c.y = int(std::floor(cy - side / 2));
	c.width = std::max(1, int(std::ceil(cx - side / 2 + side)) - c.x);
	c.height = std::max(1, int(std::ceil(cy - side / 2 + side)) - c.y);
	c.cliff = { float(std::atan((cx - w / 2.0) / focal)), float(std::atan((cy - h / 2.0) / focal)), float(size / focal) };
	return c;
}

void fill_tensor(const RgbImage &image, const Crop &crop, int size, float *out) {
	const double sx = double(crop.width) / size, sy = double(crop.height) / size;
	const int w = image.width, h = image.height, plane = size * size;
	const uint8_t *data = image.data.data();
	static constexpr uint8_t BLACK[3] = { 0, 0, 0 };
	auto pixel = [&](int x, int y) {
		return (x < 0 || y < 0 || x >= w || y >= h) ? BLACK : data + (size_t(y) * w + x) * 3;
	};
	for (int dy = 0; dy < size; dy++) {
		const double y = crop.y + (dy + 0.5) * sy - 0.5;
		const int y0 = int(std::floor(y));
		const float fy = float(y - y0);
		for (int dx = 0; dx < size; dx++) {
			const double x = crop.x + (dx + 0.5) * sx - 0.5;
			const int x0 = int(std::floor(x));
			const float fx = float(x - x0);
			const uint8_t *p00 = pixel(x0, y0), *p10 = pixel(x0 + 1, y0);
			const uint8_t *p01 = pixel(x0, y0 + 1), *p11 = pixel(x0 + 1, y0 + 1);
			for (int c = 0; c < 3; c++) {
				const float top = p00[c] + (p10[c] - p00[c]) * fx;
				const float bottom = p01[c] + (p11[c] - p01[c]) * fx;
				// Arrondi sur 8 bits, comme OpenCV dans la référence Python et à l'entraînement.
				const float value = std::floor(top + (bottom - top) * fy + 0.5f);
				out[c * plane + dy * size + dx] = (value / 255.f - MEAN[c]) / STD[c];
			}
		}
	}
}

void joints_to_image(const float *n, const Crop &crop, std::array<Vec2, JOINT_COUNT> &out) {
	for (int i = 0; i < JOINT_COUNT; i++) {
		out[i].x = (n[2 * i] + 1.f) * 0.5f * crop.width + crop.x;
		out[i].y = (n[2 * i + 1] + 1.f) * 0.5f * crop.height + crop.y;
	}
}

Box RoiTracker::current(int width, int height) const {
	return box_.value_or(Box{ 0, 0, double(width), double(height) });
}

void RoiTracker::update(const std::array<Vec2, JOINT_COUNT> &joints, int width, int height) {
	double x1 = std::numeric_limits<double>::max(), y1 = x1, x2 = -x1, y2 = -x1;
	for (int j : UPPER_BODY) {
		const double x = joints[j].x, y = joints[j].y;
		if (!std::isfinite(x) || !std::isfinite(y)) {
			reset();
			return;
		}
		x1 = std::min(x1, x);
		y1 = std::min(y1, y);
		x2 = std::max(x2, x);
		y2 = std::max(y2, y);
	}
	const double side = std::max(x2 - x1, y2 - y1);
	const double cx = (x1 + x2) / 2, cy = (y1 + y2) / 2;
	if (side < ROI_MIN_SIDE * std::min(width, height) || cx < 0 || cx > width || cy < 0 || cy > height) {
		reset();
		return;
	}
	// Le buste s'étend surtout sous les épaules : marge double vers le bas.
	const double m = side * ROI_MARGIN;
	const Box next{ x1 - m, y1 - m, x2 + m, y2 + 2 * m };
	if (!box_) {
		box_ = next;
		return;
	}
	auto mix = [](double a, double b) { return a + (b - a) * ROI_SMOOTHING; };
	box_ = Box{ mix(box_->x1, next.x1), mix(box_->y1, next.y1), mix(box_->x2, next.x2), mix(box_->y2, next.y2) };
}

} // namespace hap
