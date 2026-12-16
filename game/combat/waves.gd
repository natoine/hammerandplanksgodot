class_name Waves
extends RefCounted
## Suite des vagues, reprise des premiers combats de Level1.cs (phase 3). Après la dernière, les plus dures
## recommencent, avec un skiff de plus à chaque tour, jusqu'à la défaite. La mise en scène du niveau 1 viendra avec l'histoire.

const ORDER: Array[Dictionary] = [
	{"skiff": 1},
	{"skiff": 2},
	{"skiff": 3},
	{"skiff": 4},
	{"skiff": 3, "submarine": 1},
	{"skiff": 2, "submarine": 2},
	{"skiff": 2, "submarine": 3, "kamikaze": 1},
	{"kamikaze": 2},
	{"submarine": 2, "skiff": 2},
	{"skiff": 6},
	{"submarine": 4},
]
const LOOP_FROM := 4
const BARRELS := 6 ## Tonneaux flottants avant le premier combat.
const CALM := 6.0 ## Temps laissé pour les ramasser.
const SPAWN_INTERVAL := 0.4
const PAUSE := 1.0 ## Entre deux vagues.

var number := 0 ## Vagues commencées.

var _queue: Array[String] = []
var _wait := CALM


static func content(index: int) -> Dictionary:
	if index < ORDER.size():
		return ORDER[index]
	var looped := index - LOOP_FROM
	var length := ORDER.size() - LOOP_FROM
	var wave := ORDER[LOOP_FROM + looped % length].duplicate()
	@warning_ignore("integer_division")
	wave["skiff"] = int(wave.get("skiff", 0)) + looped / length
	return wave


## Ennemi à faire apparaître maintenant, ou une chaîne vide. `enemies` : nombre d'ennemis encore là.
func update(delta: float, enemies: int) -> String:
	if _queue.is_empty() and number > 0 and enemies > 0:
		_wait = PAUSE
		return ""
	_wait -= delta
	if _wait > 0.0:
		return ""
	if _queue.is_empty():
		var wave := content(number)
		number += 1
		for kind: String in wave:
			for i in int(wave[kind]):
				_queue.append(kind)
	_wait = SPAWN_INTERVAL
	return _queue.pop_front()
