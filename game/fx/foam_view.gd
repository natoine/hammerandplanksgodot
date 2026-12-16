class_name FoamView
extends MultiMeshInstance2D
## Dessine des particules avec la planche d'écume, en un seul appel au GPU.

## Hauteur d'une plaque d'écume vue par la caméra de l'ancien jeu : cos 57,8°.
const BILLBOARD_SQUASH := 0.53
## Planche d'écume dans foam.png : lignes 84 à 938 sur 1024.
const PLATE_TOP := 84.0 / 1024.0
const PLATE_BOTTOM := 939.0 / 1024.0

var particles: FoamParticles
var tint: Color
var squash: float


func _init(p_particles: FoamParticles, p_tint: Color, p_squash := BILLBOARD_SQUASH) -> void:
	particles = p_particles
	tint = p_tint
	squash = p_squash
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_2D
	multimesh.use_colors = true
	multimesh.mesh = _make_quad()
	multimesh.instance_count = particles.capacity
	multimesh.visible_instance_count = 0
	texture = preload("res://assets/sea/foam.png")
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var additive := CanvasItemMaterial.new() # l'écume éclaircit l'eau
	additive.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = additive


func refresh() -> void:
	var buffer := PackedFloat32Array()
	buffer.resize(particles.capacity * 12)
	multimesh.visible_instance_count = particles.fill_buffer(buffer, tint, squash)
	multimesh.buffer = buffer


static func _make_quad() -> ArrayMesh:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector2Array([Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)])
	arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2(0, PLATE_TOP), Vector2(1, PLATE_TOP), Vector2(1, PLATE_BOTTOM), Vector2(0, PLATE_BOTTOM)])
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2, 0, 2, 3])
	var quad := ArrayMesh.new()
	quad.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return quad
