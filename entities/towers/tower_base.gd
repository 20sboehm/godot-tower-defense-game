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
const FORGE_RANGE: float = 1.1 # Range while warmed by an Oven, with the Forge research

## Which slime in range a tower attacks. Picked per tower in the tower panel.
enum TargetMode {
	FIRST, ## Furthest along the path
	WEAKEST, ## Least health left (ties: furthest along). Replaced "Last", keeping its number.
	STRONGEST, ## Most health left (ties: furthest along)
	CLOSEST, ## Closest to the tower
}
const TARGET_MODE_NAMES: Dictionary = {
	TargetMode.FIRST: "First",
	TargetMode.WEAKEST: "Weakest",
	TargetMode.STRONGEST: "Strongest",
	TargetMode.CLOSEST: "Closest",
}
const DEFAULT_TARGET_MODE: TargetMode = TargetMode.CLOSEST

var tower_type: GameC.TowerType
var target_mode: TargetMode = DEFAULT_TARGET_MODE
## False for towers that don't attack slimes (the oven), which hides the targeting control.
var uses_targeting: bool = true
var lvl: int = 1
## Index of the chosen upgrade path in TowerDef.paths, or -1 before one is chosen.
var path: int = -1
var tower_range: float ## Current range, including Forge while warm
## Stats at the current level and path, with research applied (see GameC.research_stats).
var stats: Dictionary = {}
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

func data() -> TowerDef:
	return GameC.tower(tower_type)

## A stat for the tower's current level, with research applied, e.g. stat("damage"). Stats only
## some levels have (e.g. "arrows") need a `default` for the levels without them.
func stat(stat_name: String, default: Variant = null) -> Variant:
	if stats.has(stat_name):
		return stats[stat_name]
	if default == null:
		push_error("%s level %d has no stat '%s'" % [data().label, lvl, stat_name])
	return default

## Sets the level, and the path for levels past the shared ones (see TowerDef).
func set_tower_level(new_lvl: int, new_path: int = path) -> void:
	lvl = new_lvl
	path = new_path if new_lvl > data().levels.size() else -1
	stats = GameC.research_stats(tower_type, lvl, path)
	atk_cooldown = stat("atk_cooldown")
	_apply_range()
	sprite.frame = data().sprite_frame(lvl, path)

## Range from stats, plus Forge while warm.
func _apply_range() -> void:
	tower_range = stat("atk_range")
	if is_warm and GameState.owns_research(&"forge"):
		tower_range *= FORGE_RANGE
	collision_shape.shape.radius = tower_range

## Buys the next level. At the branch point `chosen_path` picks the path, which may also switch
## the target mode. The caller handles the gold.
func upgrade(chosen_path: int = -1) -> void:
	if is_max_level() or (needs_path_choice() and chosen_path < 0):
		return
	if needs_path_choice():
		var picked: TowerPath = data().paths[chosen_path]
		if picked.sets_target_mode:
			target_mode = picked.target_mode
		set_tower_level(lvl + 1, chosen_path)
	else:
		set_tower_level(lvl + 1)

## Brightness for a tower's glow light: grows a little per level, scaled by the level's lighting.
func glow_energy() -> float:
	return (0.25 + 0.15 * lvl) * LevelState.light_scale

func is_max_level() -> bool:
	return lvl >= data().max_level()

## True when the next upgrade picks one of the tower's two paths.
func needs_path_choice() -> bool:
	return data().is_branch_point(lvl)

func get_upgrade_cost() -> int:
	return data().upgrade_cost(lvl + 1, path)

func get_sell_value() -> int:
	return GameC.tower_sell_value(tower_type, lvl, path)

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
	var best: SlimeBase = null
	for enemy in enemies:
		if best == null or _ranks_above(enemy, best):
			best = enemy
	return best

## Up to `count` different slimes, best first by the target mode.
func pick_targets(enemies: Array[SlimeBase], count: int) -> Array[SlimeBase]:
	var sorted: Array[SlimeBase] = enemies.duplicate()
	sorted.sort_custom(_ranks_above)
	return sorted.slice(0, count)

func _ranks_above(a: SlimeBase, b: SlimeBase) -> bool:
	match target_mode:
		TargetMode.CLOSEST:
			var from: Vector2 = targeter.global_position
			return from.distance_squared_to(a.get_hit_position()) < from.distance_squared_to(b.get_hit_position())
		TargetMode.WEAKEST:
			return a.health < b.health or (a.health == b.health and a.progress > b.progress)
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
	_apply_range()

func _clear_status_effect() -> void:
	is_iced = false
	is_warm = false
	modulate = Color.WHITE
	cooldown_indicator.tint_progress = COOLDOWN_COLOR_NORMAL
	_apply_range()
