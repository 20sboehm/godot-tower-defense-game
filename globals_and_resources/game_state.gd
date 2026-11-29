extends Node
## Persistent player progress and settings. Saved to disk whenever it changes.

const SAVE_PATH: String = "user://savegame.save"

enum WindowMode {
	WINDOWED,
	FULLSCREEN,
}

enum Resolution {
	FIVE_FOURTY_P,
	TEN_EIGHTY_P,
}

const RESOLUTION_SIZES: Dictionary = {
	Resolution.FIVE_FOURTY_P: Vector2i(960, 540),
	Resolution.TEN_EIGHTY_P: Vector2i(1920, 1080),
}

## Set to false (e.g. in tests) to keep the real save file untouched.
var save_enabled: bool = true

var window_mode: WindowMode = WindowMode.WINDOWED
var resolution: Resolution = Resolution.FIVE_FOURTY_P
var rp: int = 0 # Research points: spent on upgrades and tower unlocks.

## Upgrade name (GameC.Upgrade key) -> level. Missing means level 1.
var upgrade_levels: Dictionary = {}
## Tower names (GameC.TowerType keys) bought with RP. Towers with unlock_rp_cost 0 are always unlocked.
var unlocked_towers: Array[String] = []
## Highest level number won. Level N is playable once level N - 1 is cleared.
var highest_level_cleared: int = 0

func _ready() -> void:
	load_game()
	apply_window_settings()

## ---------------------------------
## ---------- PROGRESSION ----------
## ---------------------------------

func add_rp(amount: int) -> void:
	rp += amount
	save_game()

## Spends RP if there is enough. Returns whether it was spent.
func spend_rp(amount: int) -> bool:
	if rp < amount:
		return false
	rp -= amount
	save_game()
	return true

func get_upgrade_level(upgrade: GameC.Upgrade) -> int:
	return upgrade_levels.get(GameC.Upgrade.find_key(upgrade), 1)

## Buys the next level of an upgrade. Returns whether it was bought.
func buy_upgrade(upgrade: GameC.Upgrade) -> bool:
	var lvl: int = get_upgrade_level(upgrade)
	if lvl >= GameC.upgrade_max_level(upgrade):
		return false
	if not spend_rp(GameC.upgrade_data[upgrade]["lvl_data"][lvl + 1]["upgrade_cost"]):
		return false
	upgrade_levels[GameC.Upgrade.find_key(upgrade)] = lvl + 1
	save_game()
	return true

func is_tower_unlocked(t_type: GameC.TowerType) -> bool:
	return GameC.t_data[t_type]["unlock_rp_cost"] == 0 \
		or GameC.TowerType.find_key(t_type) in unlocked_towers

## Unlocks a tower with RP. Returns whether it was unlocked.
func buy_tower_unlock(t_type: GameC.TowerType) -> bool:
	if is_tower_unlocked(t_type):
		return false
	if not spend_rp(GameC.t_data[t_type]["unlock_rp_cost"]):
		return false
	unlocked_towers.append(GameC.TowerType.find_key(t_type))
	save_game()
	return true

func is_level_unlocked(level: int) -> bool:
	return level <= highest_level_cleared + 1

func mark_level_cleared(level: int) -> void:
	if level > highest_level_cleared:
		highest_level_cleared = level
		save_game()

## ------------------------------
## ---------- SETTINGS ----------
## ------------------------------

func set_window_mode(mode: WindowMode) -> void:
	window_mode = mode
	save_game()
	apply_window_settings()

func set_resolution(res: Resolution) -> void:
	resolution = res
	save_game()
	apply_window_settings()

func apply_window_settings() -> void:
	if DisplayServer.get_name() == "headless":
		return
	if window_mode == WindowMode.FULLSCREEN:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	get_window().size = RESOLUTION_SIZES[resolution]
	center_window()

func center_window() -> void:
	var screen_center: Vector2i = DisplayServer.screen_get_position() + DisplayServer.screen_get_size() / 2
	var window_size: Vector2i = get_window().get_size_with_decorations()
	get_window().set_position(screen_center - window_size / 2)

## ---------------------------------
## ---------- SAVE / LOAD ----------
## ---------------------------------

func to_save_data() -> Dictionary:
	return {
		"version": 2,
		"window_mode": window_mode,
		"resolution": resolution,
		"rp": rp,
		"upgrade_levels": upgrade_levels,
		"unlocked_towers": unlocked_towers,
		"highest_level_cleared": highest_level_cleared,
	}

func save_game() -> void:
	if not save_enabled:
		return
	var save_file: FileAccess = FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if save_file == null:
		push_error("Could not write save file: %s" % error_string(FileAccess.get_open_error()))
		return
	save_file.store_line(JSON.stringify(to_save_data()))

func load_game() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return

	var json_string: String = FileAccess.get_file_as_string(SAVE_PATH)
	var json: JSON = JSON.new()
	if json.parse(json_string) != OK or not json.data is Dictionary:
		# Keep the broken file for inspection rather than overwriting it, and start fresh.
		push_warning("Save file is unreadable; moved it to %s.bak" % SAVE_PATH)
		DirAccess.rename_absolute(SAVE_PATH, SAVE_PATH + ".bak")
		return

	apply_save_data(json.data)

## Reads both the current format and the original (version 1) format.
func apply_save_data(data: Dictionary) -> void:
	window_mode = int(data.get("window_mode", window_mode)) as WindowMode
	resolution = int(data.get("resolution", resolution)) as Resolution
	rp = int(data.get("rp", rp))

	if data.get("version", 1) >= 2:
		upgrade_levels = {}
		for key: String in data.get("upgrade_levels", {}):
			upgrade_levels[key] = int(data["upgrade_levels"][key])
		unlocked_towers.assign(data.get("unlocked_towers", []))
		highest_level_cleared = int(data.get("highest_level_cleared", 0))
		return

	# Version 1 had one key per upgrade and per unlock.
	var old_upgrade_keys: Dictionary = {
		"start_gold_lvl": "START_GOLD",
		"wave_clear_award_lvl": "WAVE_CLEAR_AWARD",
		"enemy_kill_award_mult_lvl": "ENEMY_KILL_AWARD_MULTIPLIER",
		"castle_health_lvl": "CASTLE_HEALTH",
	}
	for old_key: String in old_upgrade_keys:
		if old_key in data:
			upgrade_levels[old_upgrade_keys[old_key]] = int(data[old_key])

	var old_tower_keys: Dictionary = {
		"fireball_tower_unlocked": "FIREBALL",
		"zap_tower_unlocked": "ZAP",
		"beam_tower_unlocked": "BEAM",
		"oven_tower_unlocked": "OVEN",
	}
	for old_key: String in old_tower_keys:
		if data.get(old_key, false):
			unlocked_towers.append(old_tower_keys[old_key])

	if data.get("level_2_unlocked", false):
		highest_level_cleared = 1
