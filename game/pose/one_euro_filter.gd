class_name OneEuroFilter
extends RefCounted
## Filtre One Euro (Casiez, Roussel, Vogel, CHI 2012), porté de OneEuroFilter.kt :
## lisse fortement un signal lent et peu un signal rapide, donc peu de retard dans le mouvement.

var min_cutoff: float ## Coupure au repos, en Hz : plus bas = plus lisse.
var beta: float ## Gain de vitesse : plus haut = moins de retard quand le signal bouge vite.
var derivative_cutoff: float

var _last_time := NAN
var _last_value := 0.0
var _last_derivative := 0.0


func _init(p_min_cutoff := 1.0, p_beta := 0.05, p_derivative_cutoff := 1.0) -> void:
	assert(p_min_cutoff > 0.0 and p_beta >= 0.0 and p_derivative_cutoff > 0.0)
	min_cutoff = p_min_cutoff
	beta = p_beta
	derivative_cutoff = p_derivative_cutoff


## Valeur filtrée, mesurée à l'instant `time` (secondes, croissant).
func filter(value: float, time: float) -> float:
	if is_nan(_last_time):
		_last_time = time
		_last_value = value
		_last_derivative = 0.0
		return value
	var dt := time - _last_time
	if dt <= 0.0:
		return _last_value
	_last_time = time
	_last_derivative += _alpha(derivative_cutoff, dt) * ((value - _last_value) / dt - _last_derivative)
	_last_value += _alpha(min_cutoff + beta * absf(_last_derivative), dt) * (value - _last_value)
	return _last_value


func reset() -> void:
	_last_time = NAN


static func _alpha(cutoff: float, dt: float) -> float:
	return 1.0 / (1.0 + 1.0 / (TAU * cutoff * dt))
