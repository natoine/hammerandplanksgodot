class_name SpriteCatalog
## Planches rendues par assets-src/build_sprites.py : images, échelle et orientation.
## La position d'un objet dans le jeu est le point de la mer sous son centre. Cap en degrés, 0 vers le haut,
## positif vers la droite.

const FOLDER := "res://assets/sprites/"

static var _entries: Dictionary = {}


static func entries() -> Dictionary:
	if _entries.is_empty():
		_entries = (load(FOLDER + "sprites.json") as JSON).data
	return _entries


static func groups() -> Array[String]:
	var found: Array[String] = []
	for entry: Dictionary in entries().values():
		if entry.group not in found:
			found.append(entry.group)
	return found


static func names_in(group: String) -> Array[String]:
	var found: Array[String] = []
	for id: String in entries():
		if entries()[id].group == group:
			found.append(id)
	return found


## Clé de traduction et numéro de variante (vide s'il n'y en a pas) : reef_03 → ["SPRITE_REEF", "3"].
static func label_of(id: String) -> Array[String]:
	var cut := id.rfind("_")
	var suffix := id.substr(cut + 1)
	if cut > 0 and suffix.is_valid_int():
		return ["SPRITE_" + id.left(cut).to_upper(), str(suffix.to_int())]
	return ["SPRITE_" + id.to_upper(), ""]


## Image la plus proche du cap, et petit reste à tourner en degrés. Les planches tournent dans le sens
## inverse des aiguilles d'une montre.
static func frame_for(heading_deg: float, frames: int) -> Dictionary:
	if frames <= 1:
		return {"frame": 0, "rest": 0.0}
	var step := 360.0 / frames
	var index := posmod(roundi(-heading_deg / step), frames)
	return {"frame": index, "rest": wrapf(heading_deg + index * step, -180.0, 180.0)}


## Sprite prêt à poser, à `px_per_unit` pixels par unité de l'ancien jeu. Null si le nom est inconnu.
static func create(id: String, px_per_unit: float) -> Sprite2D:
	var entry: Dictionary = entries().get(id, {})
	if entry.is_empty():
		push_warning("Sprite inconnu : %s" % id)
		return null
	var sprite := Sprite2D.new()
	sprite.name = id
	sprite.texture = load(FOLDER + id + ".png")
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sprite.hframes = int(entry.columns)
	sprite.vframes = ceili(entry.frames / entry.columns)
	sprite.offset = -Vector2(entry.origin[0], entry.origin[1])
	sprite.scale = Vector2.ONE * (px_per_unit / entry.px_per_unit)
	return sprite


static func set_heading(sprite: Sprite2D, heading_deg: float) -> void:
	var entry: Dictionary = entries()[String(sprite.name)]
	var pose := frame_for(heading_deg, int(entry.frames))
	sprite.frame = pose.frame
	sprite.rotation_degrees = pose.rest
