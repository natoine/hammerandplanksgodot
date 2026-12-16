class_name SmoothDamp
extends RefCounted
## Amortissement critique vers une cible : portage de Mathf.SmoothDamp de Unity, utilisé par l'ancien jeu.

var smooth_time: float ## Secondes, environ, pour atteindre la cible.
var velocity := 0.0 ## Conservée d'une image à l'autre.


func _init(p_smooth_time: float) -> void:
	assert(p_smooth_time > 0.0)
	smooth_time = p_smooth_time


func step(current: float, target: float, max_speed: float, delta: float) -> float:
	if delta <= 0.0:
		return current
	var omega := 2.0 / smooth_time
	var x := omega * delta
	var decay := 1.0 / (1.0 + x + 0.48 * x * x + 0.235 * x * x * x)
	var max_change := max_speed * smooth_time
	var change := clampf(current - target, -max_change, max_change)
	var temp := (velocity + omega * change) * delta
	velocity = (velocity - omega * temp) * decay
	var output := current - change + (change + temp) * decay
	if (target > current) == (output > target): # ne dépasse pas la cible
		output = target
		velocity = 0.0
	return output
