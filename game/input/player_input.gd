class_name PlayerInput
extends RefCounted
## Entrée commune : clavier, manette et corps donnent le même axe. Le jeu ignore lequel est utilisé.

signal mode_changed(mode: int)

var body: BodyInput
var mode := -1


func _init(p_body: BodyInput) -> void:
	body = p_body


## La webcam n'est allumée qu'en mode caméra, et libérée dès qu'on le quitte.
func select(new_mode: int) -> void:
	if new_mode == mode:
		return
	mode = new_mode
	if mode == InputMode.MOTION:
		body.start()
	else:
		body.stop()
	mode_changed.emit(mode)


## Direction demandée : -1 à gauche, 1 à droite.
func read_axis() -> float:
	match mode:
		InputMode.KEYBOARD:
			return Steering.keyboard(Input.is_physical_key_pressed(KEY_LEFT), Input.is_physical_key_pressed(KEY_RIGHT))
		InputMode.GAMEPAD:
			if gamepad_connected():
				var pad := Input.get_connected_joypads()[0]
				return Steering.gamepad(Vector2(
						Input.get_joy_axis(pad, JOY_AXIS_LEFT_X), Input.get_joy_axis(pad, JOY_AXIS_LEFT_Y)))
		InputMode.MOTION:
			return body.read_axis()
	return 0.0


static func gamepad_connected() -> bool:
	return not Input.get_connected_joypads().is_empty()
