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
var resolution: Resolution = Resolution.TEN_EIGHTY_P
var rp: int = 0 # Research points, spent in the research screen.

## Research upgrade id -> level bought. Missing means not bought (upgrades owned from the start
## count as level 1 without being stored).
var research_levels: Dictionary = {}
## Highest level number won. Level N is playable once level N - 1 is cleared.
var highest_level_cleared: int = 0
## Level number (as a string, for JSON) -> best wave cleared there. RP is paid the first time
## each wave is cleared, and for each level's first win.
var best_waves: Dictionary = {}

func _ready() -> void:
	load_game()
	apply_window_settings()

## ---------------------------------
## ---------- PROGRESSION ----------
## ---------------------------------

## ------------------------------
## ---------- RESEARCH ----------
## ------------------------------

func research_level(id: StringName) -> int:
	var node: ResearchNode = GameC.research_node(id)
	if node != null and node.starts_owned():
		return 1
	return research_levels.get(String(id), 0)

func owns_research(id: StringName) -> bool:
	return research_level(id) > 0

## Whether the next level of an upgrade can be bought now, or why not (empty means yes).
func research_blocker(id: StringName) -> String:
	var node: ResearchNode = GameC.research_node(id)
	var lvl: int = research_level(id)
	if lvl >= node.max_level():
		return "Fully researched."
	for need in node.requires:
		if not owns_research(need):
			return "Needs %s first." % GameC.research_node(need).label
	if rp < node.cost_at(lvl):
		return "Needs %d RP. You have %d." % [node.cost_at(lvl), rp]
	return ""

## Buys the next level of a research upgrade. Returns whether it was bought.
func buy_research(id: StringName) -> bool:
	if research_blocker(id) != "":
		return false
	var lvl: int = research_level(id)
	rp -= GameC.research_node(id).cost_at(lvl)
	research_levels[String(id)] = lvl + 1
	save_game()
	return true

## RP spent on research so far.
func research_spent() -> int:
	var total: int = 0
	for id: String in research_levels:
		var node: ResearchNode = GameC.research_node(id)
		if node == null:
			continue
		for lvl in research_levels[id]:
			total += node.cost_at(lvl)
	return total

## Free respec: refunds every upgrade bought.
func reset_research() -> void:
	rp += research_spent()
	research_levels = {}
	save_game()

## A tower is unlocked unless a research upgrade with its name (e.g. "fireball") is unbought.
func is_tower_unlocked(t_type: GameC.TowerType) -> bool:
	var id: StringName = StringName(String(GameC.TowerType.find_key(t_type)).to_lower())
	return not GameC.has_research(id) or owns_research(id)

## ---------------------------------
## ---------- LEVELS ----------
## ---------------------------------

func best_wave(level: int) -> int:
	return best_waves.get(str(level), 0)

## Records a run's progress and banks the RP it earned.
func record_level_run(level: int, waves_cleared: int, earned_rp: int) -> void:
	best_waves[str(level)] = maxi(best_wave(level), waves_cleared)
	rp += earned_rp
	save_game()

func is_level_unlocked(level: int) -> bool:
	return level <= highest_level_cleared + 1

## Levels unlock in order, so every level up to the highest one cleared has been won.
func has_won_level(level: int) -> bool:
	return level <= highest_level_cleared

## All the RP the progress so far has paid: 1 per wave ever cleared, plus each first win.
func rp_for_progress() -> int:
	var total: int = 0
	for level in range(1, GameC.level_count() + 1):
		total += best_wave(level) * GameC.RP_PER_NEW_WAVE
		if has_won_level(level):
			total += GameC.level(level).win_rp
	return total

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
		"version": 4,
		"window_mode": window_mode,
		"resolution": resolution,
		"rp": rp,
		"research_levels": research_levels,
		"highest_level_cleared": highest_level_cleared,
		"best_waves": best_waves,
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

## Reads the current format (version 4) and converts older ones.
##
## Older saves earned RP at other rates and prices: their research is refunded and their RP is
## worked out again from their progress (rp_for_progress()).
##   - Version 3 had stars; they're dropped (wins pay RP instead).
##   - Versions 1-2 come from before research: their upgrades and tower unlocks are dropped, and
##     every wave of each cleared level counts as cleared.
func apply_save_data(data: Dictionary) -> void:
	window_mode = int(data.get("window_mode", window_mode)) as WindowMode
	resolution = int(data.get("resolution", resolution)) as Resolution
	research_levels = {}
	best_waves = {}

	var version: int = int(data.get("version", 1))
	if version >= 3:
		rp = int(data.get("rp", 0))
		highest_level_cleared = int(data.get("highest_level_cleared", 0))
		for id: String in data.get("research_levels", {}):
			research_levels[id] = int(data["research_levels"][id])
		# Archer range became Quick draw (attack speed) in v0.2.30; same costs, so keep its level.
		if research_levels.has("archer_range"):
			research_levels["quick_draw"] = research_levels["archer_range"]
			research_levels.erase("archer_range")
		# Castle arrows cost 4 RP in v0.2.28-v0.2.32; they're free from the start now, so refund it.
		if research_levels.has("castle") and version >= 4:
			research_levels.erase("castle")
			rp += 4
		for key: String in data.get("best_waves", {}):
			best_waves[key] = int(data["best_waves"][key])
			# A level can lose waves in an update; never count more waves than it has.
			if key.is_valid_int() and int(key) >= 1 and int(key) <= GameC.level_count():
				best_waves[key] = mini(best_waves[key], GameC.level(int(key)).wave_count())
		if version >= 4:
			return
	elif version == 2:
		highest_level_cleared = int(data.get("highest_level_cleared", 0))
	elif data.get("level_2_unlocked", false):
		highest_level_cleared = 1
	if version <= 2:
		for level in range(1, mini(highest_level_cleared, GameC.level_count()) + 1):
			best_waves[str(level)] = GameC.level(level).wave_count()
	research_levels = {}
	rp = rp_for_progress()
