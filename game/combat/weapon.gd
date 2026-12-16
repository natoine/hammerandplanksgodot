class_name Weapon
extends RefCounted
## Armes, d'après UpdateWeaponSettings.cs et Settings.cs. Distances en unités de l'ancien jeu, temps en secondes.

## L'ancien terrain mesurait 32 unités sur 28, le nôtre environ 15 sur 15 : portées réduites de moitié, ainsi que la
## vitesse des boulets ennemis, pour laisser le temps de les esquiver avec le corps.
const ARENA_SCALE := 0.5

## Portée ramenée à celle des ennemis (20 à l'origine) : sinon tout coule dès le haut de l'écran.
static var player_cannon := Weapon.new(20, 1.0 / 0.8, 12.0, 14.0 * ARENA_SCALE)
static var enemy_cannon := Weapon.new(10, 1.0 / 0.6, 15.0 * ARENA_SCALE, 14.0 * ARENA_SCALE, 3.0)
## Portée réglée pour menacer le joueur dès que le sous-marin surgit devant lui (40 à l'origine, tout le terrain).
static var flamethrower := Weapon.new(1, 1.0 / 15.0, 5.0, 5.0, 6.0, true)

var damage: int
var reload: float
var speed: float
var reach: float
var spread: float ## Écart type du tir, en degrés.
var flame: bool


func _init(p_damage: int, p_reload: float, p_speed: float, p_reach: float, p_spread := 0.0, p_flame := false) -> void:
	damage = p_damage
	reload = p_reload
	speed = p_speed
	reach = p_reach
	spread = p_spread
	flame = p_flame
