class_name Tower
extends StaticBody2D
## Shared tower behavior: stats per level, attack cooldown, targeting, and the ice/warm effects.
##
## Subclasses set `tower_type` in _init() and override try_attack(). Stats come from the
## tower's TowerDef in data/towers/, so balance changes go there.

const COOLDOWN_COLOR_NORMAL: Color = Color("#f2cf5b") # gold charge
const COOLDOWN_COLOR_ICED: Color = Color("#8ed0e6")
const COOLDOWN_COLOR_WARM: Color = Color("#ff7a3d")
const ICED_TINT: Color = Color(1, 2.3, 2.3)
const ICED_SPEED: float = 0.5
const WARM_SPEED: float = 1.5

## Which slime in range a tower attacks. Picked per tower in the tower panel.
enum TargetMode {
	FIRST, ## Furthest along the path
	LAST, ## Least far along the path
	STRONGEST, ## Most health left (ties: furthest along)
	CLOSEST, ## Closest to the tower
}
const TARGET_MODE_NAMES: Dictionary = {
	TargetMode.FIRST: "First",
	TargetMode.LAST: "Last",
	TargetMode.STRONGEST: "Strongest",
	TargetMode.CLOSEST: "Closest",
}
const DEFAULT_TARGET_MODE: TargetMode = TargetMode.CLOSEST

var tower_type: GameC.TowerType
var target_mode: TargetMode = DEFAULT_TARGET_MODE
## False for towers that don't attack slimes (the oven), which hides the targeting control.
var uses_targeting: bool = true
var lvl: int = 1
var tower_range: float
var atk_cooldown: float
var atk_cooldown_progress: float = 0
var is_iced: bool = false
var is_warm: bool = false
var ice_immune: bool = false
var warm_immune: bool = false

@onready var targeter: Area2D = $Targeter
@onready var ice_timer: Timer = $IceTimer
@onready var warm_timer: Timer = $WarmTimer
@onready var collision_shape: CollisionShape2D = $Targeter/CollisionShape2D
@onready var sprite: Sprite2D = $Sprite2D
@onready var cooldown_indicator: TextureProgressBar = $TextureProgressBar

static func create(t_type: GameC.TowerType, pos: Vector2) -> Tower:
	var tower: Tower = GameC.tower(t_type).scene.instantiate()
	tower.position = pos
	return tower

func _ready() -> void:
	add_to_group("tower")
	input_pickable = true
	BarStyle.apply_cooldown(cooldown_indicator)
	cooldown_indicator.tint_progress = COOLDOWN_COLOR_NORMAL
	ice_timer.timeout.connect(_clear_status_effect)
	warm_timer.timeout.connect(_clear_status_effect)
	set_tower_level(lvl)

func _process(delta: float) -> void:
	if tick_cooldown(delta) and try_attack():
		atk_cooldown_progress = 0

## Advances the attack cooldown. Returns true when the tower is ready to attack.
func tick_cooldown(delta: float) -> bool:
	if atk_cooldown_progress < atk_cooldown:
		var speed: float = ICED_SPEED if is_iced else WARM_SPEED if is_warm else 1.0
		atk_cooldown_progress = minf(atk_cooldown_progress + speed * delta, atk_cooldown)
	cooldown_indicator.value = atk_cooldown_progress / atk_cooldown
	return atk_cooldown_progress >= atk_cooldown

## Called when the attack is ready. Return true if the tower attacked (starts the cooldown).
func try_attack() -> bool:
	return false

func _input_event(_viewport: Viewport, event: InputEvent, _shape_idx: int) -> void:
	if event.is_action_pressed("left_mouse"):
		SignalBus.click_tower.emit(self)

## A stat for the tower's current level, e.g. stat("damage").
func stat(stat_name: String) -> Variant:
	return GameC.tower(tower_type).stats(lvl)[stat_name]

func set_tower_level(new_lvl: int) -> void:
	lvl = new_lvl
	tower_range = stat("atk_range")
	atk_cooldown = stat("atk_cooldown")
	collision_shape.shape.radius = tower_range
	sprite.frame = lvl - 1

## Brightness for a tower's glow light: grows a little per level, scaled by the level's lighting.
func glow_energy() -> float:
	return (0.25 + 0.15 * lvl) * LevelState.light_scale

func is_max_level() -> bool:
	return lvl >= GameC.tower(tower_type).max_level()

func get_upgrade_cost() -> int:
	return GameC.tower(tower_type).upgrade_cost(lvl + 1)

func get_sell_value() -> int:
	return GameC.tower_sell_value(tower_type, lvl)

## ---------------------------------
## ---------- TARGETING ----------
## ---------------------------------

## Live slimes inside this tower's range.
func get_enemies_in_range() -> Array[SlimeBase]:
	var enemies: Array[SlimeBase] = []
	for area in targeter.get_overlapping_areas():
		if area.is_in_group("slime"):
			var slime: SlimeBase = area.get_parent()
			if slime.is_targetable():
				enemies.append(slime)
	return enemies

static func get_closest_enemy(from: Vector2, enemies: Array[SlimeBase]) -> SlimeBase:
	var closest: SlimeBase = null
	var min_distance: float = INF
	for enemy in enemies:
		var distance: float = from.distance_to(enemy.get_hit_position())
		if distance < min_distance:
			min_distance = distance
			closest = enemy
	return closest

## The slime this tower should attack now, by its target mode, or null.
func get_target() -> SlimeBase:
	return pick_target(get_enemies_in_range())

func pick_target(enemies: Array[SlimeBase]) -> SlimeBase:
	if target_mode == TargetMode.CLOSEST:
		return get_closest_enemy(targeter.global_position, enemies)
	var best: SlimeBase = null
	for enemy in enemies:
		if best == null or _ranks_above(enemy, best):
			best = enemy
	return best

func _ranks_above(a: SlimeBase, b: SlimeBase) -> bool:
	match target_mode:
		TargetMode.LAST:
			return a.progress < b.progress
		TargetMode.STRONGEST:
			return a.health > b.health or (a.health == b.health and a.progress > b.progress)
		_: # FIRST
			return a.progress > b.progress

## Steps through the target modes; `step` is 1 for the next one, -1 for the previous one.
func cycle_target_mode(step: int = 1) -> void:
	var count: int = TargetMode.size()
	target_mode = (((target_mode + step) % count + count) % count) as TargetMode

func angle_to(enemy: SlimeBase) -> float:
	return targeter.global_position.angle_to_point(enemy.get_hit_position())

## -------------------------------------
## ---------- STATUS EFFECTS ----------
## -------------------------------------

func can_be_iced() -> bool:
	return not is_iced and not ice_immune

func set_iced() -> void:
	if is_iced or is_warm or ice_immune:
		return
	is_iced = true
	modulate = ICED_TINT
	cooldown_indicator.tint_progress = COOLDOWN_COLOR_ICED
	ice_timer.start()

## Speeds the tower up for `duration` seconds and removes ice.
func set_warm(duration: float) -> void:
	if warm_immune:
		return
	is_iced = false
	ice_timer.stop()
	is_warm = true
	modulate = Color.WHITE
	cooldown_indicator.tint_progress = COOLDOWN_COLOR_WARM
	warm_timer.start(duration)

func _clear_status_effect() -> void:
	is_iced = false
	is_warm = false
	modulate = Color.WHITE
	cooldown_indicator.tint_progress = COOLDOWN_COLOR_NORMAL
