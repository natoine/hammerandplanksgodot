extends Control
## Scène de contrôle de l'étape 3 : tous les sprites, à la même échelle que le bateau du joueur.

const GROUPS: Array[String] = ["enemies", "icebergs", "bonuses", "reefs", "animals"]
const MARGIN := 16.0
const TOP := 96.0
const LABEL_HEIGHT := 26.0
const MAX_PX_PER_UNIT := 96.0
const TURN_SPEED := 40.0

var page := 0
var sprites: Array[Sprite2D] = []
var _heading := 0.0

@onready var _board: Control = %Board
@onready var _title: Label = %Title


func _ready() -> void:
	resized.connect(show_page)
	show_page()


func _process(delta: float) -> void:
	_heading = wrapf(_heading + TURN_SPEED * delta, 0.0, 360.0)
	for sprite in sprites:
		SpriteCatalog.set_heading(sprite, _heading)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event.is_pressed() or event.is_echo():
		return
	match (event as InputEventKey).keycode:
		KEY_RIGHT:
			page = posmod(page + 1, GROUPS.size())
			show_page()
		KEY_LEFT:
			page = posmod(page - 1, GROUPS.size())
			show_page()
		KEY_ESCAPE:
			get_tree().quit()


func show_page() -> void:
	for child in _board.get_children():
		_board.remove_child(child)
		child.queue_free()
	sprites.clear()
	_title.text = tr("GALLERY_TITLE").format({
		"group": tr("GROUP_" + GROUPS[page].to_upper()), "page": page + 1, "pages": GROUPS.size()})
	var ids: Array[String] = ["player"]
	ids.append_array(SpriteCatalog.names_in(GROUPS[page]))
	# La plus grande échelle pour laquelle toute la page tient à l'écran.
	var scale_px := MAX_PX_PER_UNIT
	var cells := layout(ids, scale_px, size)
	while cells.is_empty() and scale_px > 8.0:
		scale_px *= 0.94
		cells = layout(ids, scale_px, size)
	for i in cells.size():
		_place(ids[i], cells[i], scale_px)


## Range les images en lignes. Renvoie une liste vide si la page déborde.
static func layout(ids: Array[String], px_per_unit: float, area: Vector2) -> Array[Rect2]:
	var cells: Array[Rect2] = []
	var cursor := Vector2(MARGIN, TOP)
	var row_height := 0.0
	for id in ids:
		var entry: Dictionary = SpriteCatalog.entries()[id]
		var side: float = entry.size / entry.px_per_unit * px_per_unit
		var cell := Vector2(maxf(side, 120.0), side + LABEL_HEIGHT)
		if cursor.x + cell.x > area.x - MARGIN:
			cursor = Vector2(MARGIN, cursor.y + row_height + MARGIN)
			row_height = 0.0
		if cursor.x + cell.x > area.x - MARGIN or cursor.y + cell.y > area.y - MARGIN:
			return []
		cells.append(Rect2(cursor, cell))
		cursor.x += cell.x + MARGIN
		row_height = maxf(row_height, cell.y)
	return cells


func _place(id: String, cell: Rect2, px_per_unit: float) -> void:
	var sprite := SpriteCatalog.create(id, px_per_unit)
	_board.add_child(sprite)
	sprite.position = cell.position + Vector2(cell.size.x, cell.size.y - LABEL_HEIGHT) / 2.0
	sprites.append(sprite)
	var label := Label.new()
	var parts := SpriteCatalog.label_of(id)
	label.text = (tr(parts[0]) + " " + parts[1]).strip_edges()
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_font_size_override("font_size", 14)
	label.add_theme_constant_override("outline_size", 5)
	label.add_theme_color_override("font_outline_color", Color(0.05, 0.1, 0.2))
	label.position = cell.position + Vector2(0, cell.size.y - LABEL_HEIGHT)
	label.size = Vector2(cell.size.x, LABEL_HEIGHT)
	_board.add_child(label)
