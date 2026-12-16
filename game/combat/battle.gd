class_name Battle
extends RefCounted
## Règles du combat, sans affichage. Repère : bateau du joueur sur la ligne y = 0, centre du couloir en x = 0,
## distances en unités de l'ancien jeu (bateau de 2,5 unités), y vers le bas.

signal fired(shell: Shell)
signal shell_hit(shell: Shell)
signal shell_missed(at: Vector2)
signal enemy_sunk(enemy: Enemy)
signal rammed(enemy: Enemy) ## Abordage : l'ennemi coule sans butin.
signal pickup_taken(pickup: Pickup)
signal defeated

const MAX_LIFE := 100
const HALF_LENGTH := 0.8
const RADIUS := 0.4
const GUN_OFFSET := 0.4
const SPAWN_MARGIN := 1.3 ## Les ennemis arrivent de derrière le bord haut.
const SPAWN_SPACING := 2.0

## Bords du terrain, à régler selon l'écran.
var top := -11.0
var bottom := 4.0
var half_width := 6.0

var player := Vector2.ZERO
var player_heading := 0.0
var player_velocity := Vector2.ZERO
var life := MAX_LIFE
var score := 0
var elapsed := 0.0 ## Secondes de combat, figées à la défaite.
var over := false
var invincible := false ## Pour les mesures de performance.
var enemies: Array[Enemy] = []
var shells: Array[Shell] = []
var pickups: Array[Pickup] = []
var waves := Waves.new()

var _random: RandomNumberGenerator
var _reload := {-1: 0.0, 1: 0.0} ## Par bord.
var _last_spawn_x := INF


func _init(random := RandomNumberGenerator.new()) -> void:
	_random = random


## Tonneaux du début, en file irrégulière.
func spawn_barrels() -> void:
	var at := Vector2(_random.randf_range(-0.5, 0.5) * half_width, top - SPAWN_MARGIN + 6.0)
	for i in Waves.BARRELS:
		at.x = clampf(at.x + _random.randfn(0.0, 1.5), -half_width, half_width)
		pickups.append(Pickup.new(Pickup.BARREL, at, _random))
		at.y -= _random.randf_range(0.8, 1.8)


func spawn(kind: String) -> Enemy:
	var x := _random.randf_range(-half_width, half_width)
	for attempt in 10:
		if absf(x - _last_spawn_x) >= SPAWN_SPACING:
			break
		x = _random.randf_range(-half_width, half_width)
	_last_spawn_x = x
	var enemy := Enemy.new(kind, Vector2(x, top - SPAWN_MARGIN))
	enemies.append(enemy)
	return enemy


func update(delta: float, at: Vector2, heading: float, sea_speed: float) -> void:
	if delta > 0.0:
		player_velocity = (at - player) / delta
	player = at
	player_heading = heading
	if not over:
		elapsed += delta
		var kind := waves.update(delta, enemies.size())
		if kind != "":
			spawn(kind)
	for enemy in enemies:
		enemy.update(delta, player, half_width, _random)
	if not over:
		_fire_player(delta)
		_fire_enemies(delta)
	_move_shells(delta)
	if not over:
		_collide()
	_update_pickups(delta, sea_speed)
	enemies = enemies.filter(func(e: Enemy) -> bool: return e.life > 0 and e.position.y < bottom + SPAWN_MARGIN)


## Cible d'un bord (-1 bâbord, 1 tribord) : la plus proche du travers, comme dans AutoAim.cs.
func target_on(side: int) -> Enemy:
	var best: Enemy = null
	var best_angle := INF
	for enemy in enemies:
		if enemy.life <= 0 or not enemy.surfaced() or enemy.position.y < top \
				or player.distance_to(enemy.position) > Weapon.player_cannon.reach \
				or Hull.side_of(player, player_heading, enemy.position) != side:
			continue
		var angle := absf(player.direction_to(enemy.position).dot(Hull.forward(player_heading)))
		if angle < best_angle:
			best = enemy
			best_angle = angle
	return best


func hurt(damage: int) -> void:
	if over or invincible:
		return
	life = maxi(life - damage, 0)
	if life == 0:
		over = true
		defeated.emit()


func _fire_player(delta: float) -> void:
	for side: int in _reload:
		_reload[side] = maxf(_reload[side] - delta, 0.0)
		if _reload[side] > 0.0:
			continue
		var target := target_on(side)
		if target == null:
			continue
		var weapon := Weapon.player_cannon
		var muzzle := player + Hull.starboard(player_heading) * side * GUN_OFFSET
		_shoot(weapon, muzzle, Hull.lead(muzzle, target.position, target.velocity, weapon.speed), true)
		_reload[side] = weapon.reload


func _fire_enemies(delta: float) -> void:
	for enemy in enemies:
		enemy.cooldown = maxf(enemy.cooldown - delta, 0.0)
		if enemy.weapon == null or enemy.cooldown > 0.0 or enemy.life <= 0 or not enemy.surfaced():
			continue
		# Une fois le joueur dépassé, il ne tire plus : le danger vient toujours de devant.
		if enemy.position.y < top or enemy.position.y > player.y \
				or enemy.position.distance_to(player) > enemy.weapon.reach:
			continue
		# Ils anticipent plus ou moins le mouvement : ni rester immobile ni osciller sans regarder ne suffit.
		var aim := Hull.lead(enemy.position, player, player_velocity * _random.randf(), enemy.weapon.speed)
		_shoot(enemy.weapon, enemy.position + aim * float(enemy.stats.half_length),
				aim.rotated(deg_to_rad(_random.randfn(0.0, enemy.weapon.spread))), false)
		enemy.cooldown = enemy.weapon.reload


func _shoot(weapon: Weapon, from: Vector2, direction: Vector2, by_player: bool) -> void:
	var shell := Shell.new(weapon, from, direction, by_player)
	shells.append(shell)
	fired.emit(shell)


func _move_shells(delta: float) -> void:
	var flying: Array[Shell] = []
	for shell in shells:
		var path: PackedVector2Array = [shell.advance(delta), shell.position]
		if _strike(shell, path):
			shell_hit.emit(shell)
		elif shell.left > 0.0:
			flying.append(shell)
		elif not shell.weapon.flame:
			shell_missed.emit(shell.position)
	shells = flying


func _strike(shell: Shell, path: PackedVector2Array) -> bool:
	if not shell.from_player:
		if over or Hull.gap(path, _player_ends()) > RADIUS + Shell.RADIUS:
			return false
		hurt(shell.weapon.damage)
		return true
	for enemy in enemies:
		if enemy.life > 0 and enemy.surfaced() and Hull.gap(path, enemy.ends()) <= enemy.stats.radius + Shell.RADIUS:
			enemy.life = maxi(enemy.life - shell.weapon.damage, 0)
			if enemy.life == 0:
				_sink(enemy)
			return true
	return false


func _sink(enemy: Enemy) -> void:
	enemy_sunk.emit(enemy)
	if over: # un dernier boulet, après la défaite, ne change plus le score
		return
	score += int(enemy.stats.score)
	for i in int(enemy.stats.planks):
		_drop(Pickup.PLANKS, enemy.position)
	for i in int(enemy.stats.bonuses):
		_drop(Pickup.random_kind(_random), enemy.position)


func _drop(kind: String, at: Vector2) -> void:
	var offset := Vector2.from_angle(_random.randf() * TAU) * _random.randf_range(0.3, 1.2)
	at += offset
	at.x = clampf(at.x, -half_width, half_width)
	pickups.append(Pickup.new(kind, at, _random))


func _collide() -> void:
	for enemy in enemies:
		if over:
			return
		if enemy.life > 0 and enemy.surfaced() \
				and Hull.gap(enemy.ends(), _player_ends()) <= enemy.stats.radius + RADIUS:
			enemy.life = 0
			rammed.emit(enemy)
			hurt(enemy.stats.ram)


func _update_pickups(delta: float, sea_speed: float) -> void:
	var floating: Array[Pickup] = []
	for pickup in pickups:
		pickup.update(delta, player, not over, sea_speed)
		if not over and pickup.taken_by(player):
			score += Pickup.SCORE
			if pickup.kind == Pickup.PLANKS:
				life = mini(life + Pickup.HEAL, MAX_LIFE)
			pickup_taken.emit(pickup)
		elif pickup.position.y < bottom + 1.0:
			floating.append(pickup)
	pickups = floating


func _player_ends() -> PackedVector2Array:
	return Hull.ends(player, player_heading, HALF_LENGTH)
