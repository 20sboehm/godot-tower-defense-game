extends Node
## State of the level currently being played. Reset by start_level().
##
## Waves: the player starts each wave, and may start the next one as soon as the current one has
## finished spawning (no bonus for it). Once every started wave is cleared, the next one starts on
## its own after GameC.WAVE_BREAK_TIME. The game manager runs this flow.

const BASE_PHYSICS_TICKS: int = 60
const BASE_MAX_PHYSICS_STEPS: int = 8

var paused: bool = false
var level: int = 1
var waves_started: int = 0
var waves_cleared: int = 0
var spawning: bool = false ## The latest wave is still spawning
var wave_active: bool = false ## A wave is spawning or its slimes are still on the map
var break_left: float = -1 ## Seconds until the next wave starts by itself; -1 when not counting
var level_won: bool = false
var level_lost: bool = false

var tower_selection: Tower = null
var is_building: bool = false
## Range the selected tower would have after the upgrade being hovered (Upgrade, or a path in
## the path pop-up), drawn as a ring on the map; -1 when nothing is hovered. Set by the HUD.
var range_preview: float = -1

var light_scale: float = 1.0 # Brightness of glows on this map (LevelDef.light_scale)

var gold: int = 0
## Research points earned this run, banked when the level ends: rp_from_waves (1 per wave never
## cleared before) plus rp_from_win (the level's first win).
var earned_rp: int = 0
var rp_from_waves: int = 0
var rp_from_win: int = 0
var run_best_wave: int = 0 ## Highest wave cleared this run
## Progress before this run, for explaining RP: best wave cleared, and whether it was won.
var best_before: int = 0
var won_before: bool = false
var banked: bool = false

## Sets how fast game time runs: 1 normal, 2-3 fast-forward, 0 paused. Physics ticks scale with
## it, so each tick still covers 1/60 s of game time. Without that, fast projectiles move further
## between collision checks at higher speeds and skip past slimes (and short explosion damage
## windows can fall between checks). Always change game speed through here.
func set_time_scale(scale: float) -> void:
	Engine.time_scale = scale
	var multiplier: int = maxi(ceili(scale), 1)
	Engine.physics_ticks_per_second = BASE_PHYSICS_TICKS * multiplier
	Engine.max_physics_steps_per_frame = BASE_MAX_PHYSICS_STEPS * multiplier

func is_level_over() -> bool:
	return level_won or level_lost

func wave_count() -> int:
	return GameC.level(level).wave_count()

## The wave the player would start next.
func next_wave() -> int:
	return waves_started + 1

func can_start_wave() -> bool:
	return not is_level_over() and not paused and not spawning and waves_started < wave_count()

func start_level(_level: int) -> void:
	set_time_scale(1)
	paused = false
	level = _level
	waves_started = 0
	waves_cleared = 0
	spawning = false
	wave_active = false
	break_left = -1
	level_won = false
	level_lost = false
	tower_selection = null
	is_building = false
	range_preview = -1
	gold = GameC.START_GOLD + int(GameC.research_value(&"head_start"))
	earned_rp = 0
	rp_from_waves = 0
	rp_from_win = 0
	run_best_wave = 0
	best_before = GameState.best_wave(_level)
	won_before = GameState.has_won_level(_level)
	banked = false
	light_scale = GameC.level(_level).light_scale
	get_tree().change_scene_to_file(GameC.level(_level).scene)

## Saves this run's progress and its RP, exactly once.
func bank_progress() -> void:
	if banked:
		return
	banked = true
	GameState.record_level_run(level, run_best_wave, earned_rp)

## Leaves the level (win, loss or quit). Quitting early still keeps the waves cleared so far.
func exit_to_command_center() -> void:
	bank_progress()
	set_time_scale(1)
	paused = false
	get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn")
