class_name DefeatPanel
extends PanelContainer
## Fin de partie : score, temps de jeu et façon de recommencer. Avec le corps, la partie repart seule après un compte à rebours.

signal restart

const AUTO_RESTART := 10.0
## Une touche encore enfoncée au moment de la défaite ne doit pas relancer la partie aussitôt.
const GUARD := 1.0

var _elapsed := 0.0

@onready var _score: Label = %FinalScore
@onready var _clock: Label = %FinalTime
@onready var _hint: Label = %RestartHint


func open(score: int, seconds: float) -> void:
	_elapsed = 0.0
	_score.text = tr("DEFEAT_SCORE").format({"score": score})
	_clock.text = tr("HUD_TIME").format({"time": Hud.clock(seconds)})
	show()


func tick(delta: float, mode: int) -> void:
	_elapsed += delta
	match mode:
		InputMode.MOTION:
			_hint.text = tr("DEFEAT_RESTART_SOON").format({"seconds": ceili(maxf(AUTO_RESTART - _elapsed, 0.0))})
			if _elapsed >= AUTO_RESTART:
				restart.emit()
		InputMode.GAMEPAD:
			_hint.text = tr("DEFEAT_RESTART_GAMEPAD")
		_:
			_hint.text = tr("DEFEAT_RESTART_KEYBOARD")


## Demande du joueur : Entrée, Espace ou bouton A.
func confirm() -> void:
	if visible and _elapsed >= GUARD:
		restart.emit()
