class_name ModeBadge
extends PanelContainer
## Mode d'interaction : picto, nom, état du pilotage par le corps et touches utiles. Un clic change de mode.

signal pressed

const ICONS := {
	InputMode.KEYBOARD: preload("res://assets/ui/input_keyboard.png"),
	InputMode.GAMEPAD: preload("res://assets/ui/input_gamepad.png"),
	InputMode.MOTION: preload("res://assets/ui/input_motion.png"),
}
const GAMEPAD_OFF := preload("res://assets/ui/input_gamepad_off.png")
const LABELS := {
	InputMode.KEYBOARD: "INPUT_KEYBOARD",
	InputMode.GAMEPAD: "INPUT_GAMEPAD",
	InputMode.MOTION: "INPUT_MOTION",
}

@onready var _icon: TextureRect = %Icon
@onready var _name: Label = %Mode
@onready var _status: Label = %MotionStatus
@onready var _recalibrate: Label = %Recalibrate


func display(mode: int, gamepad_connected: bool, status_key: String) -> void:
	var missing := mode == InputMode.GAMEPAD and not gamepad_connected
	_icon.texture = GAMEPAD_OFF if missing else ICONS[mode]
	_name.text = "INPUT_GAMEPAD_MISSING" if missing else LABELS[mode]
	_status.text = status_key
	_status.visible = status_key != ""
	_recalibrate.visible = mode == InputMode.MOTION


func _gui_input(event: InputEvent) -> void:
	var click := event as InputEventMouseButton
	if click and click.pressed and click.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		pressed.emit()
