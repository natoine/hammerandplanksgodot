class_name Steering
## Axe horizontal du clavier et de la manette, dans [-1, 1]. Porté de KeyboardSteering.kt et GamepadSteering.kt.

## Zone morte de l'ancien jeu (ProjectSettings/InputManager.asset).
const DEAD_ZONE := 0.15


## Les deux flèches enfoncées s'annulent.
static func keyboard(left: bool, right: bool) -> float:
	return float(right) - float(left)


## Le vecteur du stick est borné à une longueur de 1, comme dans l'ancien jeu.
static func gamepad(stick: Vector2) -> float:
	return Vector2(dead_zone(stick.x), dead_zone(stick.y)).limit_length(1.0).x


## Sous la zone morte : 0. Au-delà, remise à l'échelle pour repartir de 0 sans saut.
static func dead_zone(value: float, zone := DEAD_ZONE) -> float:
	if not is_finite(value):
		return 0.0
	var size := minf(absf(value), 1.0)
	return 0.0 if size < zone else signf(value) * (size - zone) / (1.0 - zone)
