class_name InputMode
## Modes d'interaction, dans l'ordre de la touche Tab. Le jeu ne dépend d'aucun en particulier.

enum { KEYBOARD, GAMEPAD, MOTION }

const NAMES: Array[String] = ["keyboard", "gamepad", "motion"]


static func next(mode: int) -> int:
	return (mode + 1) % NAMES.size()


## Relit une valeur sauvegardée ou une option ; absente ou inconnue : clavier.
static func parse(text: String) -> int:
	return maxi(NAMES.find(text.strip_edges().to_lower()), KEYBOARD)
