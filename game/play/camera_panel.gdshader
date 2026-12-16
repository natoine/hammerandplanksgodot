shader_type canvas_item;
// Retour caméra : image recadrée en miroir, avec un liseré doré autour du joueur (voir player_halo.gd).

const int CAPSULES = 8;

uniform vec2 image_size = vec2(640.0, 480.0);
uniform vec4 crop = vec4(0.0, 0.0, 1.0, 1.0); // u et v à gauche et en haut, u et v à droite et en bas
uniform vec4 segments[CAPSULES]; // x1, y1, x2, y2 en pixels de l'image
uniform float radii[CAPSULES];
uniform float halo_width = 0.0; // 0 : pas de halo
uniform vec4 halo_color = vec4(1.0, 0.85, 0.35, 0.55);

float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	float t = clamp(dot(p - a, ab) / max(dot(ab, ab), 1e-6), 0.0, 1.0);
	return distance(p, a + t * ab);
}

void fragment() {
	vec2 uv = mix(crop.xy, crop.zw, UV);
	vec3 color = texture(TEXTURE, uv).rgb;
	if (halo_width > 0.0) {
		float outside = 1e6; // distance à la silhouette, négative à l'intérieur
		for (int i = 0; i < CAPSULES; i++) {
			outside = min(outside, segment_distance(uv * image_size, segments[i].xy, segments[i].zw) - radii[i]);
		}
		// Six passes de plus en plus étroites dans la version Kotlin : même fondu, sans marches.
		float passes = 6.0 * clamp(1.0 - outside / halo_width, 0.0, 1.0);
		float glow = (1.0 - pow(1.0 - 1.0 / 6.0 - 0.1, passes)) * smoothstep(-1.0, 1.0, outside);
		color = mix(color, halo_color.rgb, glow * halo_color.a);
	}
	COLOR = vec4(color, COLOR.a);
}
