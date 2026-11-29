extends Node
## State of the level currently being played. Reset by start_level().

var paused: bool = false
var level: int = 1
var wave: int = 1
var wave_active: bool = false
var level_won: bool = false
var level_lost: bool = false

var tower_selection: Tower = null
var is_building: bool = false

var light_scale: float = 1.0 # Brightness of glows on this map (GameC.level_data "light_scale")

var gold: int = 0
var earned_rp: int = 0 # Research points earned this run, banked when the level ends.

func is_level_over() -> bool:
	return level_won or level_lost

func start_level(_level: int) -> void:
	Engine.time_scale = 1
	paused = false
	level = _level
	wave = 1
	wave_active = false
	level_won = false
	level_lost = false
	tower_selection = null
	is_building = false
	gold = GameC.upgrade_value(GameC.Upgrade.START_GOLD)
	earned_rp = 0
	light_scale = GameC.level_data[_level].get("light_scale", 1.0)
	get_tree().change_scene_to_file(GameC.level_data[_level]["scene"])

## Leaves the level (win, loss or quit), banking earned RP exactly once.
func exit_to_command_center() -> void:
	if earned_rp > 0 and not is_level_over():
		GameState.add_rp(earned_rp) # Quitting early; a finished level already banked it.
	earned_rp = 0
	Engine.time_scale = 1
	paused = false
	get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn")
