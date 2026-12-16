class_name SeaWaves
extends RefCounted
## Réglages et calculs de la mer, portés de SeaWaves.kt. Valeurs du matériau Sea de l'ancien jeu, couleurs calées
## sur une de ses captures. Longueurs en fraction du petit côté de l'écran.

const NOISE_PERIOD := 289.0 ## Période du bruit du shader (mod289).
const MAX_OCTAVES := 5

var phase_speed := 0.2 ## Évolution des vagues sur place, par seconde.
var noise_scale := Vector2(1.6, 6.5) ## Plus serré en y : crêtes allongées.
var octaves := 4
var perlin_params := Vector2(2.0, 0.5) ## Lacunarité, gain.
var parallax := 0.03
var foam_band := Vector3(1.0, 0.02, 0.02) ## Position, largeur, lissage.
var foam_color := Color(0.20, 0.26, 0.27, 1.0) ## Ajoutée sur les crêtes ; alpha : intensité.
var grade_scale := Vector3(1.08, 0.61, 0.66)
var grade_offset := Vector3(-0.080, 0.078, 0.104)


func phase(time: float) -> float:
	return fposmod(time * phase_speed, NOISE_PERIOD)


## Décalage du bruit pour qu'il défile avec la texture.
func noise_offset(scrolled: float, unit: float) -> float:
	return fposmod(scrolled / unit * noise_scale.y, NOISE_PERIOD)


## Uniformes du shader pour une mer de `size` pixels, après `scrolled` pixels de défilement vers le bas.
func uniforms(size: Vector2, texture_size: Vector2, time: float, scrolled: float) -> Dictionary:
	var unit := minf(size.x, size.y)
	var tile_height := texture_size.y * size.x / texture_size.x
	return {
		"screen_size": size,
		"tile_height": tile_height,
		"sea_offset": fposmod(scrolled, tile_height),
		"noise_unit": unit,
		"noise_scale": noise_scale,
		"noise_offset": noise_offset(scrolled, unit),
		"phase": phase(time),
		"octaves": clampi(octaves, 1, MAX_OCTAVES),
		"perlin_params": perlin_params,
		"parallax_px": parallax * unit,
		"foam_band": foam_band,
		"foam_color": foam_color,
		"grade_scale": grade_scale,
		"grade_offset": grade_offset,
	}


## Poids de l'écume pour une hauteur de vague : même formule que le shader.
func foam_weight(height: float) -> float:
	var edge := foam_band.x - foam_band.y
	var far_edge := -foam_band.x - foam_band.y
	return smoothstep(edge - foam_band.z, edge, height) * smoothstep(far_edge - foam_band.z, far_edge, -height)
