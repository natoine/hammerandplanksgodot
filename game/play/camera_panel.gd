class_name CameraPanel
extends PanelContainer
## Retour caméra en miroir, avec un halo autour du joueur suivi, ou un message tant qu'il n'y a pas d'image.
## Les images restent en mémoire : rien n'est enregistré.

## Une pose plus ancienne ne montre plus de halo.
const STALE_AFTER := 0.5
const CAMERA_ON := preload("res://assets/ui/input_motion.png")
const CAMERA_OFF := preload("res://assets/ui/camera_off.png")

var _texture := ImageTexture.new()
var _sequence := 0

@onready var _image: TextureRect = %Image
@onready var _message: Control = %Message
@onready var _message_icon: TextureRect = %MessageIcon
@onready var _message_text: Label = %MessageText


func reset() -> void:
	_sequence = 0
	_image.texture = null


func refresh(body: BodyInput) -> void:
	var sequence: int = body.tracker.get_frame_sequence()
	var image: Image = body.tracker.get_frame(_sequence)
	if image != null:
		_sequence = sequence
		if _texture.get_size() == Vector2(image.get_size()):
			_texture.update(image)
		else:
			_texture.set_image(image)
		_image.texture = _texture
	var live := _image.texture != null and not body.camera_failed()
	_image.visible = live
	_message.visible = not live
	if not live:
		_message_text.text = body.camera_key()
		_message_icon.texture = CAMERA_OFF if body.camera_failed() else CAMERA_ON
		return
	var shader := _image.material as ShaderMaterial
	shader.set_shader_parameter("image_size", _texture.get_size())
	shader.set_shader_parameter("crop", mirrored_crop(_texture.get_size(), _image.size))
	var pose: Dictionary = body.tracker.get_pose()
	var halo := {} if pose.is_empty() or pose.age > STALE_AFTER else PlayerHalo.shape(pose.joints_2d)
	shader.set_shader_parameter("halo_width", halo.get("width", 0.0))
	if not halo.is_empty():
		shader.set_shader_parameter("segments", halo.segments)
		shader.set_shader_parameter("radii", halo.radii)


## Coordonnées de texture qui remplissent `target` sans déformer l'image, gauche et droite échangées.
static func mirrored_crop(source: Vector2, target: Vector2) -> Vector4:
	if source.x <= 0.0 or source.y <= 0.0 or target.x <= 0.0 or target.y <= 0.0:
		return Vector4(1.0, 0.0, 0.0, 1.0)
	var keep := target / source
	keep /= maxf(keep.x, keep.y)
	var edge := (Vector2.ONE - keep) / 2.0
	return Vector4(1.0 - edge.x, edge.y, edge.x, 1.0 - edge.y)
