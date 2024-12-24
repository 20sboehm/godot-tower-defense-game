extends Node

var save_path: String = "user://savegame.save"

enum WindowMode {
	WINDOWED,
	FULLSCREEN,
}

enum Resolution {
	FIVE_FOURTY_P,
	TEN_EIGHTY_P,
}

## --------------------------
## ---------- MISC ----------
## --------------------------
@export var window_mode: WindowMode = WindowMode.WINDOWED:
	set(val):
		window_mode = val
		save_game()
@export var resolution: Resolution = Resolution.FIVE_FOURTY_P:
	set(val):
		resolution = val
		save_game()
@export var rp: int = 0: # Research Points: used for upgrades
	set(val):
		rp = val
		save_game()

## ------------------------------
## ---------- UPGRADES ----------
## ------------------------------
@export var start_gold_lvl: int = 1:
	set(val):
		start_gold_lvl = val
		save_game()
@export var wave_clear_award_lvl: int = 1:
	set(val):
		wave_clear_award_lvl = val
		save_game()
@export var enemy_kill_award_mult_lvl: int = 1:
	set(val):
		enemy_kill_award_mult_lvl = val
		save_game()
@export var castle_health_lvl: int = 1:
	set(val):
		castle_health_lvl = val
		save_game()

## -----------------------------
## ---------- UNLOCKS ----------
## -----------------------------
@export var level_2_unlocked: bool = false:
	set(val):
		level_2_unlocked = val
		save_game()
@export var fireball_tower_unlocked: bool = false:
	set(val):
		fireball_tower_unlocked = val
		save_game()
@export var zap_tower_unlocked: bool = false:
	set(val):
		zap_tower_unlocked = val
		save_game()
@export var beam_tower_unlocked: bool = false:
	set(val):
		beam_tower_unlocked = val
		save_game()
@export var oven_tower_unlocked: bool = false:
	set(val):
		oven_tower_unlocked = val
		save_game()

func _ready() -> void:
	#DirAccess.remove_absolute(save_path)
	#print(OS.get_data_dir())
	load_game()
	set_window_and_resolution()

func center_window() -> void:
	var screen_center: Vector2i = DisplayServer.screen_get_position() + DisplayServer.screen_get_size() / 2
	var window_size: Vector2i = get_window().get_size_with_decorations()
	get_window().set_position(screen_center - window_size / 2)

func set_window_and_resolution() -> void:
	if window_mode == WindowMode.FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
	else:
		match (resolution):
			Resolution.FIVE_FOURTY_P:
				get_window().size = Vector2i(960, 540)
			Resolution.TEN_EIGHTY_P:
				get_window().size = Vector2i(1920, 1080)
		center_window()

func save_game() -> void:
	var save_file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	var save_data: Dictionary = {
		"window_mode": window_mode,
		"resolution": resolution,
		"rp": rp,
		
		"start_gold_lvl": start_gold_lvl,
		"wave_clear_award_lvl": wave_clear_award_lvl,
		"enemy_kill_award_mult_lvl": enemy_kill_award_mult_lvl,
		"castle_health_lvl": castle_health_lvl,
		
		"level_2_unlocked": level_2_unlocked,
		"fireball_tower_unlocked": fireball_tower_unlocked,
		"zap_tower_unlocked": zap_tower_unlocked,
		"beam_tower_unlocked": beam_tower_unlocked,
		"oven_tower_unlocked": oven_tower_unlocked,
	}
	var json_string: String = JSON.stringify(save_data)
	save_file.store_line(json_string)

func load_game() -> void:
	if not FileAccess.file_exists(save_path):
		save_game()
		return
	
	var save_file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
	var json_string: String = save_file.get_line()
	var json: JSON = JSON.new()
	json.parse(json_string)
	var save_data: Variant = json.data
	
	if "window_mode" in save_data:
		window_mode = save_data["window_mode"]
	if "resolution" in save_data:
		resolution = save_data["resolution"]
	if "rp" in save_data:
		rp = save_data["rp"]
	
	if "start_gold_lvl" in save_data:
		start_gold_lvl = save_data["start_gold_lvl"]
	if "wave_clear_award_lvl" in save_data:
		wave_clear_award_lvl = save_data["wave_clear_award_lvl"]
	if "enemy_kill_award_mult_lvl" in save_data:
		enemy_kill_award_mult_lvl = save_data["enemy_kill_award_mult_lvl"]
	if "castle_health_lvl" in save_data:
		castle_health_lvl = save_data["castle_health_lvl"]
	
	if "level_2_unlocked" in save_data:
		level_2_unlocked = save_data["level_2_unlocked"]
	if "fireball_tower_unlocked" in save_data:
		fireball_tower_unlocked = save_data["fireball_tower_unlocked"]
	if "zap_tower_unlocked" in save_data:
		zap_tower_unlocked = save_data["zap_tower_unlocked"]
	if "beam_tower_unlocked" in save_data:
		beam_tower_unlocked = save_data["beam_tower_unlocked"]
	if "oven_tower_unlocked" in save_data:
		oven_tower_unlocked = save_data["oven_tower_unlocked"]
	

#func save() -> void:
	#var file: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	#file.store_var(rp)
	#file.store_var(start_gold)
	#file.store_var(start_gold_lvl)
#
#func load_data() -> void:
	#if FileAccess.file_exists(save_path):
		#var file: FileAccess = FileAccess.open(save_path, FileAccess.READ)
		#rp = file.get_var(rp)
		#start_gold = file.get_var(start_gold)
		#start_gold_lvl = file.get_var(start_gold_lvl)
