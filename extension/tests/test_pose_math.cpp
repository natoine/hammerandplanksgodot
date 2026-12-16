// Tests purs, sans framework : le programme renvoie 1 au premier échec.
#include "../src/pose_math.h"

#include <cmath>
#include <cstdio>
#include <cstdlib>
#include <limits>

using namespace hap;

static int checks = 0;
#define CHECK(condition)                                                        \
	do {                                                                        \
		checks++;                                                               \
		if (!(condition)) {                                                     \
			std::printf("ÉCHEC %s:%d : %s\n", __FILE__, __LINE__, #condition); \
			std::exit(1);                                                       \
		}                                                                       \
	} while (0)

static bool near(double a, double b, double eps = 1e-5) { return std::abs(a - b) <= eps; }

static std::array<Vec2, JOINT_COUNT> joints_in(float x1, float y1, float x2, float y2) {
	std::array<Vec2, JOINT_COUNT> j;
	j.fill({ (x1 + x2) / 2, (y1 + y2) / 2 });
	j[0] = { x1, y1 };
	j[5] = { x2, y2 };
	return j;
}

int main() {
	const double focal = default_focal(640, 480);
	CHECK(near(focal, 840));

	// Image entière : carré de 1,2 fois la largeur, centré, angles nuls.
	Crop full = make_crop({ 0, 0, 640, 480 }, 640, 480, focal);
	CHECK(full.x == -64 && full.y == -144 && full.width == 768 && full.height == 768);
	CHECK(near(full.cliff[0], 0) && near(full.cliff[1], 0) && near(full.cliff[2], 640 / focal));

	// Boîte décalée à droite et en haut : angles de signes opposés.
	Crop side = make_crop({ 400, 100, 500, 200 }, 640, 480, focal);
	CHECK(near(side.cliff[0], std::atan(130 / focal)) && near(side.cliff[1], std::atan(-90 / focal)));

	// Image blanche : 1 normalisé au centre, noir normalisé hors de l'image.
	RgbImage white{ 64, 48, std::vector<uint8_t>(64 * 48 * 3, 255) };
	CHECK(white.valid());
	const int size = 32;
	std::vector<float> tensor(3 * size * size);
	fill_tensor(white, make_crop({ 0, 0, 64, 48 }, 64, 48, default_focal(64, 48)), size, tensor.data());
	CHECK(near(tensor[16 * size + 16], (1 - 0.485) / 0.229, 1e-4));
	CHECK(near(tensor[0], -0.485 / 0.229, 1e-4));
	CHECK(near(tensor[2 * size * size], -0.406 / 0.225, 1e-4));
	CHECK(!(RgbImage{ 64, 48, {} }).valid());

	// Points du modèle : les coins et le centre du carré.
	std::vector<float> normalized(2 * JOINT_COUNT, 0.f);
	normalized[0] = normalized[1] = -1;
	normalized[2] = normalized[3] = 1;
	std::array<Vec2, JOINT_COUNT> points;
	joints_to_image(normalized.data(), { 10, 20, 100, 102, {} }, points);
	CHECK(near(points[0].x, 10) && near(points[0].y, 20) && near(points[1].x, 110) && near(points[1].y, 122));
	CHECK(near(points[2].x, 60) && near(points[2].y, 71));

	// Suivi : image entière, puis boîte élargie (marge double en bas), puis lissage.
	RoiTracker tracker;
	CHECK(!tracker.tracking() && near(tracker.current(640, 480).x2, 640));
	tracker.update(joints_in(200, 100, 400, 300), 640, 480);
	Box b = tracker.current(640, 480);
	CHECK(near(b.x1, 130) && near(b.y1, 30) && near(b.x2, 470) && near(b.y2, 440));
	tracker.update(joints_in(220, 100, 420, 300), 640, 480);
	CHECK(near(tracker.current(640, 480).x1, 140));

	// Suivi perdu : trop petit, hors de l'image, ou valeur non finie.
	for (auto bad : { joints_in(300, 200, 310, 210), joints_in(700, 100, 900, 300),
				 joints_in(std::numeric_limits<float>::quiet_NaN(), 0, 100, 100) }) {
		tracker.update(joints_in(200, 100, 400, 300), 640, 480);
		CHECK(tracker.tracking());
		tracker.update(bad, 640, 480);
		CHECK(!tracker.tracking());
	}
	std::printf("%d vérifications réussies\n", checks);
}
