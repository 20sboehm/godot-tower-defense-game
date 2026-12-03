class_name Castle
extends Area2D
## The player's base at the end of the path. Slimes that reach it deal damage.
##
## With the Castle arrows research it also shoots the slimes closest to reaching it (furthest
## along the path). Everything about it comes from the Castle research column: health, arrows,
## arrow damage, fire rate, range, arrow count, Burning arrows, Masonry (repair) and Second Wind.

const ARROW_ORIGIN: Vector2 = Vector2(0, -14) # The keep's window, relative to the castle
const BURN_TIME: float = 2.0 # Burning arrows

var max_health: int
var current_health: int
var cooldown_progress: float = 0
var second_wind_used: bool = false
var has_arrows: bool = false ## Castle arrows research

var targeter: Area2D
var range_shape: CircleShape2D

@onready var health_bar: ProgressBar = $HealthBar

func _ready() -> void:
	BarStyle.apply_health(health_bar, BarStyle.CASTLE_FILL)
	has_arrows = GameState.owns_research(&"castle")
	max_health = int(GameC.research_value(&"castle_health"))
	current_health = max_health
	health_bar.max_value = max_health
	health_bar.value = max_health
	health_bar.visible = false

	# Finds slimes in range (slime hitboxes are on physics layer 1).
	targeter = Area2D.new()
	targeter.collision_layer = 0
	targeter.collision_mask = 1
	targeter.monitorable = false
	targeter.position = ARROW_ORIGIN
	range_shape = CircleShape2D.new()
	range_shape.radius = arrow_range()
	var shape: CollisionShape2D = CollisionShape2D.new()
	shape.shape = range_shape
	targeter.add_child(shape)
	add_child(targeter)

func _process(delta: float) -> void:
	if not has_arrows:
		return
	cooldown_progress = minf(cooldown_progress + delta, 1.0 / fire_rate())
	if cooldown_progress < 1.0 / fire_rate():
		return
	var targets: Array[SlimeBase] = pick_targets()
	if targets.is_empty():
		return
	var burning: bool = GameState.owns_research(&"burning_arrows")
	for target in targets:
		var angle: float = targeter.global_position.angle_to_point(target.get_hit_position())
		var arrow: Arrow = Arrow.create(angle, arrow_damage(), 1, arrow_range())
		if burning:
			arrow.burn_dps = GameC.CASTLE_BURN_DPS
			arrow.burn_time = BURN_TIME
		targeter.add_child(arrow)
	cooldown_progress = 0

## Castle stats, from the research upgrades.
func arrow_damage() -> int:
	return int(GameC.research_value(&"castle_damage"))

func fire_rate() -> float:
	return GameC.research_value(&"castle_fire_rate")

func arrow_range() -> float:
	return GameC.research_value(&"castle_range")

func arrow_count() -> int:
	return int(GameC.research_value(&"castle_arrows"))

## The slimes closest to reaching the castle, one per arrow.
func pick_targets() -> Array[SlimeBase]:
	var slimes: Array[SlimeBase] = []
	for area in targeter.get_overlapping_areas():
		if area.is_in_group("slime") and area.get_parent().is_targetable():
			slimes.append(area.get_parent())
	slimes.sort_custom(func(a: SlimeBase, b: SlimeBase) -> bool: return a.progress > b.progress)
	return slimes.slice(0, arrow_count())

func take_damage(dmg: int) -> void:
	if current_health <= 0:
		return
	current_health -= dmg
	if current_health <= 0 and not second_wind_used and GameState.owns_research(&"second_wind"):
		second_wind_used = true
		current_health = 1
	_update_bar()
	if current_health <= 0:
		SignalBus.castle_destroyed.emit()
		queue_free()

## Masonry: regains HP, never above the max.
func repair(amount: int) -> void:
	if current_health <= 0:
		return
	current_health = mini(current_health + amount, max_health)
	_update_bar()

func is_untouched() -> bool:
	return current_health >= max_health and not second_wind_used

func _update_bar() -> void:
	health_bar.value = current_health
	health_bar.visible = current_health < max_health
