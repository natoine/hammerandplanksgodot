shader_type canvas_item;
// Mer animée, portée de la version Kotlin (assets/shaders/sea.frag), elle-même tirée de l'ancien jeu Unity
// (PerlinNormalHeight.shader). Une turbulence de bruit 3D donne la hauteur de vague, qui décale la texture
// (parallaxe) et dessine l'écume là où elle approche 1. Réglages : sea_waves.gd.

uniform sampler2D sea_texture : repeat_enable, filter_linear_mipmap;
uniform vec2 screen_size; // pixels
uniform float tile_height; // hauteur d'une tuile de texture, en pixels
uniform float sea_offset; // défilement de la texture, dans [0, tile_height[
uniform float noise_unit; // unité du bruit, en pixels
uniform vec2 noise_scale;
uniform float noise_offset; // modulo 289
uniform float phase; // modulo 289
uniform int octaves;
uniform vec2 perlin_params; // lacunarité, gain
uniform float parallax_px;
uniform vec3 foam_band; // position, largeur, lissage
uniform vec4 foam_color; // alpha : intensité
uniform vec3 grade_scale;
uniform vec3 grade_offset;

// ---------------------------------------------------------------------------------------------
// Bruit simplex 3D. Description : Ian McEwan, Ashima Arts, et Stefan Gustavson.
// Copyright (C) 2011 Ashima Arts. Licence MIT (https://github.com/ashima/webgl-noise).
// Périodique de période 289 : les décalages peuvent être ramenés modulo 289 sans couture.
// ---------------------------------------------------------------------------------------------
vec3 mod289(vec3 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 mod289(vec4 x) { return x - floor(x * (1.0 / 289.0)) * 289.0; }
vec4 permute(vec4 x) { return mod289(((x * 34.0) + 1.0) * x); }
vec4 taylorInvSqrt(vec4 r) { return 1.79284291400159 - 0.85373472095314 * r; }

float snoise(vec3 v) {
	const vec2 C = vec2(1.0 / 6.0, 1.0 / 3.0);
	const vec4 D = vec4(0.0, 0.5, 1.0, 2.0);

	vec3 i = floor(v + dot(v, C.yyy));
	vec3 x0 = v - i + dot(i, C.xxx);

	vec3 g = step(x0.yzx, x0.xyz);
	vec3 l = 1.0 - g;
	vec3 i1 = min(g.xyz, l.zxy);
	vec3 i2 = max(g.xyz, l.zxy);

	vec3 x1 = x0 - i1 + C.xxx;
	vec3 x2 = x0 - i2 + C.yyy;
	vec3 x3 = x0 - D.yyy;

	i = mod289(i);
	vec4 p = permute(permute(permute(
				i.z + vec4(0.0, i1.z, i2.z, 1.0))
			  + i.y + vec4(0.0, i1.y, i2.y, 1.0))
			  + i.x + vec4(0.0, i1.x, i2.x, 1.0));

	float n_ = 0.142857142857;
	vec3 ns = n_ * D.wyz - D.xzx;

	vec4 j = p - 49.0 * floor(p * ns.z * ns.z);
	vec4 x_ = floor(j * ns.z);
	vec4 y_ = floor(j - 7.0 * x_);

	vec4 x = x_ * ns.x + ns.yyyy;
	vec4 y = y_ * ns.x + ns.yyyy;
	vec4 h = 1.0 - abs(x) - abs(y);

	vec4 b0 = vec4(x.xy, y.xy);
	vec4 b1 = vec4(x.zw, y.zw);
	vec4 s0 = floor(b0) * 2.0 + 1.0;
	vec4 s1 = floor(b1) * 2.0 + 1.0;
	vec4 sh = -step(h, vec4(0.0));

	vec4 a0 = b0.xzyw + s0.xzyw * sh.xxyy;
	vec4 a1 = b1.xzyw + s1.xzyw * sh.zzww;

	vec3 p0 = vec3(a0.xy, h.x);
	vec3 p1 = vec3(a0.zw, h.y);
	vec3 p2 = vec3(a1.xy, h.z);
	vec3 p3 = vec3(a1.zw, h.w);

	vec4 norm = taylorInvSqrt(vec4(dot(p0, p0), dot(p1, p1), dot(p2, p2), dot(p3, p3)));
	p0 *= norm.x;
	p1 *= norm.y;
	p2 *= norm.z;
	p3 *= norm.w;

	vec4 m = max(0.6 - vec4(dot(x0, x0), dot(x1, x1), dot(x2, x2), dot(x3, x3)), 0.0);
	m = m * m;
	return 42.0 * dot(m * m, vec4(dot(p0, x0), dot(p1, x1), dot(p2, x2), dot(p3, x3)));
}
// ---------------------------------------------------------------------------------------------

float turbulence(vec3 p) {
	float sum = 0.0;
	float frequency = 1.0;
	float amplitude = 1.0;
	for (int i = 0; i < octaves; i++) {
		sum += amplitude * snoise(p * frequency);
		frequency *= perlin_params.x;
		amplitude *= perlin_params.y;
	}
	return abs(sum);
}

void fragment() {
	vec2 position = vec2(UV.x, 1.0 - UV.y) * screen_size; // origine en bas à gauche
	vec2 noise_position = position / noise_unit * noise_scale;
	float h = 1.0 - turbulence(vec3(noise_position.x, noise_position.y + noise_offset, phase));

	float shift = (h - 0.5) * parallax_px;
	vec2 uv = vec2(UV.x, -(position.y + sea_offset + shift) / tile_height);
	vec3 water = clamp(texture(sea_texture, uv).rgb * grade_scale + grade_offset, 0.0, 1.0);

	float edge = foam_band.x - foam_band.y;
	float far_edge = -foam_band.x - foam_band.y;
	float foam = smoothstep(edge - foam_band.z, edge, h) * smoothstep(far_edge - foam_band.z, far_edge, -h);
	COLOR = vec4(water + foam * foam_color.rgb * foam_color.a, 1.0);
}
