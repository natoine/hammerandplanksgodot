class_name GameOptions
extends RefCounted
## Réglages du jeu : choix sauvegardé du mode, et options de lancement après `--`, qui ne sont pas sauvegardées :
## --mode=keyboard|gamepad|motion, --control=momentum|position|velocity|force, --speed=0..1,
## --tilt=shoulders|head, --camera=N, --threads=N, --gpu|--cpu, --bench=SECONDES.

const SAVE_PATH := "user://settings.cfg"

var save_path := SAVE_PATH
var mode: int = InputMode.KEYBOARD
var control: BoatMotion.Mode = BoatMotion.Mode.MOMENTUM
var speed_factor := 1.0
var tilt_source: BodyTilt.Source = BodyTilt.Source.SHOULDERS
var camera := 0
var threads := 4
var gpu := true ## Calcul de la pose. Sans carte utilisable, l'extension revient au processeur.
var bench_seconds := 0.0


## Valeurs absentes ou invalides : valeurs par défaut.
static func read(arguments: PackedStringArray, path := SAVE_PATH) -> GameOptions:
	var options := GameOptions.new()
	options.save_path = path
	var file := ConfigFile.new()
	if file.load(path) == OK:
		options.mode = InputMode.parse(str(file.get_value("input", "mode", "")))
	for argument in arguments:
		var value := argument.get_slice("=", 1) if "=" in argument else ""
		match argument.get_slice("=", 0):
			"--mode":
				options.mode = InputMode.parse(value)
			"--control":
				options.control = maxi(BoatMotion.MODE_NAMES.find(value.to_lower()), 0) as BoatMotion.Mode
			"--speed":
				if value.is_valid_float() and value.to_float() >= 0.0 and value.to_float() <= 1.0:
					options.speed_factor = value.to_float()
			"--tilt":
				options.tilt_source = BodyTilt.Source.HEAD if value == "head" else BodyTilt.Source.SHOULDERS
			"--camera":
				options.camera = maxi(value.to_int(), 0)
			"--threads":
				options.threads = value.to_int() if value.to_int() > 0 else 4
			"--gpu":
				options.gpu = true
			"--cpu":
				options.gpu = false
			"--bench":
				options.bench_seconds = maxf(value.to_float(), 0.0)
	return options


func save_mode() -> Error:
	var file := ConfigFile.new()
	file.load(save_path) # absent au premier lancement
	file.set_value("input", "mode", InputMode.NAMES[mode])
	return file.save(save_path)
