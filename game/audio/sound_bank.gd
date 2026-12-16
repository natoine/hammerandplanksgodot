class_name SoundBank
extends Node
## Bruitages. Plusieurs peuvent se superposer, et la hauteur varie un peu pour éviter la répétition.

## Volume en décibels.
const SOUNDS := {
	"cannon": -10.0, "hit": -9.0, "miss": -20.0, "explosion": -6.0, "crash": -6.0, "sink": -8.0,
	"flame": -18.0, "repair": -16.0, "pickup": -14.0,
}
const PITCH_VARIATION := 0.1
const VOICES := 4

var last := "" ## Dernier bruitage demandé.

var _players := {}


func _ready() -> void:
	for id: String in SOUNDS:
		var player := AudioStreamPlayer.new()
		player.stream = load("res://assets/sounds/%s.wav" % id)
		player.volume_db = SOUNDS[id]
		player.max_polyphony = VOICES
		add_child(player)
		_players[id] = player


func play(id: String, gain_db := 0.0) -> void:
	assert(id in SOUNDS)
	last = id
	var player: AudioStreamPlayer = _players[id]
	player.volume_db = SOUNDS[id] + gain_db
	player.pitch_scale = randf_range(1.0 - PITCH_VARIATION, 1.0 + PITCH_VARIATION)
	player.play()
