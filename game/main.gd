extends Node
## Premier écran : le jeu, ou un outil demandé après `--` (--diagnostics, --gallery).

const PLAY := "res://play/play.tscn"
const TOOLS := {
	"--diagnostics": "res://diagnostics/pose_diagnostics.tscn",
	"--gallery": "res://gallery/asset_gallery.tscn",
}


func _ready() -> void:
	get_tree().change_scene_to_file.call_deferred(scene_for(OS.get_cmdline_user_args()))


static func scene_for(arguments: PackedStringArray) -> String:
	for argument in arguments:
		if argument in TOOLS:
			return TOOLS[argument]
	return PLAY
