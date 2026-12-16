class_name Sea
extends ColorRect
## Mer animée plein écran.

var waves := SeaWaves.new()
var scrolled := 0.0 ## Pixels parcourus vers le bas.

var _texture: Texture2D = preload("res://assets/sea/sea.jpg")
var _time := 0.0


func _ready() -> void:
	var shader_material := ShaderMaterial.new()
	shader_material.shader = preload("res://sea/sea.gdshader")
	shader_material.set_shader_parameter("sea_texture", _texture)
	material = shader_material
	advance(0.0, 0.0)


func advance(delta: float, scroll_speed: float) -> void:
	_time += delta
	scrolled += scroll_speed * delta
	if size.x <= 0.0 or size.y <= 0.0:
		return
	var values := waves.uniforms(size, _texture.get_size(), _time, scrolled)
	for key: String in values:
		(material as ShaderMaterial).set_shader_parameter(key, values[key])
