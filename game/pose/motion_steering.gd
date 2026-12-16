class_name MotionSteering
extends RefCounted
## L'inclinaison du corps donne l'axe horizontal. Porté de MotionSteering.kt : posture neutre mesurée sur les
## premières images, filtre One Euro, zone morte, puis proportion jusqu'à `max_deg`.

var source: BodyTilt.Source
var dead_zone_deg := 3.0
var max_deg := 20.0 ## Inclinaison qui donne l'axe à fond.
var calibration_frames := 10
## Au-delà, la pose est trop ancienne (caméra figée) : le bateau n'est plus piloté.
var stale_after := 0.5
var neutral_deg := NAN ## NAN pendant la calibration.
var tilt_deg := 0.0 ## Dernière inclinaison filtrée, par rapport à la posture neutre.

var _filter := OneEuroFilter.new(1.5, 0.02)
var _sum := 0.0
var _count := 0
var _sequence := -1
var _axis := 0.0


func _init(p_source := BodyTilt.Source.SHOULDERS) -> void:
	source = p_source


## `pose` vient de PoseTracker.get_pose() (vide si aucune) ; `now` est l'heure en secondes.
func update(pose: Dictionary, now: float) -> float:
	if pose.is_empty() or pose.age > stale_after:
		_axis = 0.0
		return _axis
	if pose.sequence == _sequence:
		return _axis
	_sequence = pose.sequence
	var raw := BodyTilt.lateral_deg(pose.joints_3d, source)
	if is_nan(raw):
		return _axis
	if is_nan(neutral_deg):
		_sum += raw
		_count += 1
		if _count >= calibration_frames:
			neutral_deg = _sum / _count
		return _axis
	tilt_deg = _filter.filter(raw - neutral_deg, now - pose.age)
	_axis = axis_for(tilt_deg)
	return _axis


func axis_for(deg: float) -> float:
	return signf(deg) * clampf((absf(deg) - dead_zone_deg) / (max_deg - dead_zone_deg), 0.0, 1.0)


func is_calibrated() -> bool:
	return not is_nan(neutral_deg)


func recalibrate() -> void:
	neutral_deg = NAN
	tilt_deg = 0.0
	_filter.reset()
	_sum = 0.0
	_count = 0
	_sequence = -1
	_axis = 0.0
