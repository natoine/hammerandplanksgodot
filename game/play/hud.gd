class_name Hud
extends Control
## État de la coque, score et temps de jeu, pendant le combat.

const GOOD := Color(0.45, 0.78, 0.4)
const LOW := Color(0.9, 0.3, 0.2)
const LOW_LIFE := 0.3

@onready var _life: ProgressBar = %Life
@onready var _score: Label = %Score
@onready var _clock: Label = %Clock


func display(life: int, score: int, seconds: float) -> void:
	_life.max_value = Battle.MAX_LIFE
	_life.value = life
	var fill: StyleBoxFlat = _life.get_theme_stylebox("fill")
	fill.bg_color = LOW if life <= Battle.MAX_LIFE * LOW_LIFE else GOOD
	_score.text = tr("HUD_SCORE").format({"score": score})
	_clock.text = tr("HUD_TIME").format({"time": clock(seconds)})


## Durée lisible : 2:35, ou 1:02:35 au-delà d'une heure.
static func clock(seconds: float) -> String:
	var total := maxi(floori(seconds), 0)
	var hours := total / 3600
	var minutes := total / 60 % 60
	if hours > 0:
		return "%d:%02d:%02d" % [hours, minutes, total % 60]
	return "%d:%02d" % [minutes, total % 60]
