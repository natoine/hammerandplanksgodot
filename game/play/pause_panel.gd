class_name PausePanel
extends PanelContainer
## Pause. Avec le corps, la reprise passe par un décompte : le temps de quitter le clavier et de se replacer.

signal resumed

const COUNTDOWN := 3.0

var _left := -1.0 ## Secondes avant la reprise ; négatif si aucune reprise n'est demandée.

@onready var _hint: Label = %ResumeHint


func open() -> void:
	_left = -1.0
	show()


## Espace ou Start pendant la pause : reprend, ou annule le décompte en cours.
func toggle(mode: int) -> void:
	if mode != InputMode.MOTION:
		_resume()
	elif _left >= 0.0:
		_left = -1.0
	else:
		_left = COUNTDOWN


func tick(delta: float, mode: int) -> void:
	if _left >= 0.0:
		_left -= delta
		if _left <= 0.0:
			_resume()
			return
		_hint.text = tr("PAUSE_COUNTDOWN").format({"seconds": ceili(_left)})
		return
	_hint.text = tr("PAUSE_RESUME_GAMEPAD" if mode == InputMode.GAMEPAD else "PAUSE_RESUME_KEYBOARD")


func _resume() -> void:
	_left = -1.0
	hide()
	resumed.emit()
