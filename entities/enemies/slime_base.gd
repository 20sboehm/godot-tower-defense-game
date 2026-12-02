class_name SlimeBase
extends PathFollow2D
## A slime that walks along the level's path. Basic slimes use this script directly with
## `enemy_type` set in the inspector; slimes with abilities extend it.
##
## Status effects (stun, slow, burn) are timed. Re-applying an effect keeps the strongest: a
## weaker one is ignored, an equal one refreshes the duration, a stronger one replaces it.
## Tower hits go through take_damage(), where shields and armor apply. Burn damage skips both,
## and a burning slime can't be healed. Burning slimes show small pixel flames (PixelFire).

enum Effect {
	STUN, ## Stops moving and pauses abilities. Strength unused.
	SLOW, ## Strength: fraction of speed removed, 0-1.
	BURN, ## Strength: damage per second, dealt every BURN_TICK seconds.
	WEAKENED, ## Strength: extra damage taken from tower hits, e.g. 0.5 = +50%.
}

const FLASH_COLOR: Color = Color(2, 2, 2) # Hit flash; stunned slimes stay this bright
const SLOW_COLOR: Color = Color(0.7, 0.9, 1.6)
const BURN_TICK: float = 0.5

@export var enemy_type: GameC.EnemyType

var is_dead: bool = false
var max_health: int
var health: int
var speed: float
var tower_damage: int
var armor: int ## Taken off every tower hit (down to 1 damage).
var shield_hits: int ## Tower hits absorbed completely before damage gets through.

## Active effects: Effect -> {"time": seconds left, "strength": float}.
var effects: Dictionary = {}
var burn_tick_progress: float = 0
var burn_flames: PixelFire

@onready var hitbox: Area2D = $Hitbox
@onready var animation_player: AnimationPlayer = $AnimationPlayer
@onready var flash_timer: Timer = $FlashTimer
@onready var sprite_2d: Sprite2D = $Sprite2D
@onready var heal_particles: CPUParticles2D = $HealParticles
@onready var heal_time: Timer = $HealTime
@onready var health_bar: ProgressBar = get_node_or_null("HealthBar")

func _init() -> void:
	# Must be set before the slime enters the tree; PathFollow2D rotates its children to face
	# along the path on entering, and turning `rotates` off later doesn't undo that.
	rotates = false
	loop = false

func _ready() -> void:
	hitbox.add_to_group("slime")

	var data: EnemyDef = GameC.enemy(enemy_type)
	max_health = data.hp
	health = max_health
	speed = data.speed
	tower_damage = data.tower_damage
	armor = data.armor
	shield_hits = data.shield_hits

	if health_bar:
		BarStyle.apply_health(health_bar)
		health_bar.max_value = max_health
	update_health_bar()

	# The tint checks whether the flash timer has stopped, so it must not loop (most slime
	# scenes have it looping).
	flash_timer.one_shot = true

	hitbox.area_entered.connect(_on_area_entered)
	heal_time.timeout.connect(_on_heal_time_timeout)
	_add_burn_flames()

func _process(delta: float) -> void:
	if not is_dead:
		_tick_effects(delta)
	burn_flames.emitting = has_effect(Effect.BURN)
	if not is_dead and not is_stunned():
		progress += current_speed() * delta
		if progress_ratio >= 1.0:
			queue_free()
	_update_tint()

## Where towers aim and measure distance to.
func get_hit_position() -> Vector2:
	return hitbox.global_position

func is_targetable() -> bool:
	return not is_dead

## Pixels per second right now, after slows.
func current_speed() -> float:
	return speed * (1.0 - effect_strength(Effect.SLOW))

## ---------------------------------
## ---------- DAMAGE ----------
## ---------------------------------

## A hit from a tower. A shield absorbs the whole hit. Otherwise WEAKENED (and Scorch, on burning
## slimes) add their bonus, then armor (minus the hit's armor_pierce) is taken off, down to 1.
func take_damage(damage: int, armor_pierce: int = 0) -> void:
	if is_dead:
		return
	flash_timer.start()
	if shield_hits > 0:
		shield_hits -= 1
		return
	var bonus: float = effect_strength(Effect.WEAKENED)
	if has_effect(Effect.BURN) and GameState.owns_research(&"scorch"):
		bonus += GameC.SCORCH_BONUS
	var boosted: int = roundi(damage * (1.0 + bonus))
	lose_health(maxi(boosted - maxi(armor - armor_pierce, 0), 1))

## Takes health off directly, skipping shields and armor (e.g. burning).
func lose_health(amount: int) -> void:
	if is_dead:
		return
	health -= amount
	update_health_bar()
	if health <= 0:
		start_dying()

func heal(amount: int) -> void:
	if is_dead or has_effect(Effect.BURN):
		return
	heal_particles.emitting = true
	heal_time.start()
	health = mini(health + amount, max_health)
	update_health_bar()

func start_dying() -> void:
	is_dead = true
	effects.clear()
	animation_player.play("die")

## Called by the "die" animation when it finishes.
func die() -> void:
	SignalBus.enemy_killed.emit(enemy_type)
	queue_free()

func update_health_bar() -> void:
	if not health_bar:
		return
	health_bar.value = health
	health_bar.visible = health < max_health

## -----------------------------------------
## ---------- STATUS EFFECTS ----------
## -----------------------------------------

## Applies an effect for `duration` seconds (see the stacking rule at the top).
func apply_effect(effect: Effect, duration: float, strength: float = 0) -> void:
	if is_dead or duration <= 0:
		return
	if not effects.has(effect) or strength > effects[effect]["strength"]:
		effects[effect] = {"time": duration, "strength": strength}
	elif is_equal_approx(strength, effects[effect]["strength"]):
		effects[effect]["time"] = maxf(effects[effect]["time"], duration)

func has_effect(effect: Effect) -> bool:
	return effects.has(effect)

## The effect's strength, or 0 when it isn't active.
func effect_strength(effect: Effect) -> float:
	return effects[effect]["strength"] if effects.has(effect) else 0.0

## Stunned slimes don't move, and abilities (healing, ice shards) wait.
func is_stunned() -> bool:
	return has_effect(Effect.STUN)

func _tick_effects(delta: float) -> void:
	if has_effect(Effect.BURN):
		burn_tick_progress += delta
		if burn_tick_progress >= BURN_TICK:
			burn_tick_progress -= BURN_TICK
			lose_health(maxi(roundi(effect_strength(Effect.BURN) * BURN_TICK), 1))
			if is_dead:
				return
	else:
		burn_tick_progress = 0

	for effect: Effect in effects.keys():
		effects[effect]["time"] -= delta
		if effects[effect]["time"] <= 0:
			effects.erase(effect)

## Hit flash first, then the slow tint. Burning shows as flames instead (see _add_burn_flames).
func _update_tint() -> void:
	if not flash_timer.is_stopped() or is_stunned():
		modulate = FLASH_COLOR
	elif has_effect(Effect.SLOW):
		modulate = SLOW_COLOR
	else:
		modulate = Color.WHITE

## A few pixel flames rising off the slime's body while it burns. Kept sparse so the slime is
## still easy to see. Sized from the sprite, so big slimes get more flames.
func _add_burn_flames() -> void:
	var size: Vector2 = sprite_2d.get_rect().size * sprite_2d.scale # One frame of the sheet
	var center: Vector2 = sprite_2d.position + sprite_2d.offset * sprite_2d.scale
	burn_flames = PixelFire.new()
	burn_flames.box = Rect2(center.x - size.x * 0.3, center.y - size.y * 0.25, size.x * 0.6, size.y * 0.45)
	burn_flames.rate = 4 + size.x * 0.35
	burn_flames.lifetime = 0.4
	burn_flames.rise_speed = 16
	burn_flames.opacity = 0.9
	burn_flames.emitting = false
	add_child(burn_flames)

## ---------------------------------
## ---------- HELPERS ----------
## ---------------------------------

## Shared by abilities that target towers (e.g. the ice slime).
func get_closest(from: Vector2, nodes: Array[Node2D]) -> Node2D:
	var closest: Node2D = null
	var min_distance: float = INF
	for node in nodes:
		var distance: float = from.distance_to(node.global_position)
		if distance < min_distance:
			min_distance = distance
			closest = node
	return closest

func _on_area_entered(area: Area2D) -> void:
	if area is Castle and not is_dead:
		area.take_damage(tower_damage)
		queue_free()

func _on_heal_time_timeout() -> void:
	heal_particles.emitting = false
