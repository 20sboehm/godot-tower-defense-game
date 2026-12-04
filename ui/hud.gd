extends Control
## In-level UI: gold, tower build buttons, game speed, wave info, the selected tower's
## upgrades (with the path pop-up, PathChoice), and the pause/win/loss panels.

const TOWER_BUTTON_SPACING: float = 96
const SPEED_KEYS: Dictionary = {
	KEY_1: 1, KEY_KP_1: 1,
	KEY_2: 2, KEY_KP_2: 2,
	KEY_3: 3, KEY_KP_3: 3,
}
const STAT_UP_COLOR: Color = Color("#8fd46a") # a stat the previewed upgrade improves
const STAT_DOWN_COLOR: Color = Color("#e5896a") # a stat it makes worse (paths trade some stats away)
const MUTED_COLOR: Color = Color("#a9a6ba") # stat names, next-upgrade line
const TOWER_ICON_SCALE: int = 2 # build buttons
const PANEL_ICON_SCALE: int = 3 # tower info panel: same pixel size as the map
const PANEL_BOTTOM_MARGIN: float = 14 # below the tower panel's last row of buttons
const TARGET_MODE_HELP: Dictionary = {
	Tower.TargetMode.FIRST: "the slime furthest along the path",
	Tower.TargetMode.WEAKEST: "the slime with the least health left",
	Tower.TargetMode.STRONGEST: "the slime with the most health left",
	Tower.TargetMode.CLOSEST: "the slime closest to the tower",
}

## Stats shown in the tower panel, in order: key in TowerLevel.stats and label. Towers only
## show the stats their current level has; format_stat() turns values into text.
const STAT_DISPLAY: Array = [
	["damage", "Damage"],
	["atk_range", "Range"],
	["atk_cooldown", "Attack speed"],
	["arrows", "Arrows"],
	["pierce", "Pierce"],
	["armor_pierce", "Armor pierce"],
	["crit_every", "Power shot"],
	["blast_radius", "Blast size"],
	["burn_dps", "Burn"],
	["fire_patch_time", "Fire patch"],
	["slow_time", "Slow (50%)"],
	["zap_count", "Chain"],
	["chain_range", "Chain reach"],
	["stun_time", "Stun"],
	["stun_bonus", "Stun weakness"],
	["beams", "Beams"],
	["ramp_per_sec", "Heat up"],
	["ramp_max", "Heat max"],
	["boost_length", "Boost"],
]

var game_speed: int = 1 # Remembered while paused (time scale is 0 then).
var tower_buttons: Dictionary = {} # GameC.TowerType -> Button
var shown_tower: Array = [] # [tower instance id, level, path] the info panel was last built for
var stat_rows: Array[Dictionary] = [] # {key, label, now} per stat row in the tower panel
## What the stat rows are previewing: -2 nothing, -1 the Upgrade button.
var previewing: int = -2
## Opens when Upgrade is pressed at a tower's branch point.
var path_choice: PathChoice

## Left side
@onready var gold_label: Label = %GoldLabel
@onready var earned_rp: Label = %EarnedRP
@onready var tower_button_template: Button = %TowerButtonTemplate
@onready var game_speed_one_button: Button = %GameSpeedOneButton
@onready var game_speed_two_button: Button = %GameSpeedTwoButton
@onready var game_speed_three_button: Button = %GameSpeedThreeButton

## Center
@onready var pause_panel: Panel = $PausePanel
@onready var unpause_button: Button = %UnpauseButton
@onready var quit_level_button: Button = %QuitLevelButton
@onready var win_panel: Panel = $WinPanel
@onready var win_research_points_earned: Label = %WinRPEarned
@onready var win_back_to_command_center: Button = %WinBack
@onready var loss_panel: Panel = $LossPanel
@onready var loss_research_points_earned: Label = %LossRPEarned
@onready var loss_back_to_command_center: Button = %LossBack

## Right side
@onready var start_wave_button: Button = %StartWaveButton
@onready var wave_label: Label = %WaveLabel
@onready var wave_info_header: Label = %WaveInfoHeader
@onready var wave_enemies: Label = %WaveEnemies
@onready var tower_info_panel: Panel = %TowerInfoPanel
@onready var tower_type_label: Label = %TowerType
@onready var tower_level_label: Label = %TowerLevel
@onready var upgrade_button: Button = %UpgradeButton
@onready var sell_button: Button = %SellButton
@onready var tower_icon: TextureRect = %TowerIcon
@onready var level_pips: HBoxContainer = %LevelPips
@onready var stats_box: VBoxContainer = %Stats
@onready var next_upgrade_label: Label = %NextUpgrade
@onready var target_row: HBoxContainer = %TargetRow
@onready var target_button: Button = %TargetButton
@onready var panel_content: VBoxContainer = %Content

@onready var fps_label: Label = %FPSLabel

func _ready() -> void:
	create_tower_buttons()
	UiIcons.add_to_label(gold_label, UiIcons.COIN)
	UiIcons.add_to_label(earned_rp, UiIcons.RESEARCH)
	gold_label.tooltip_text = "Gold: spend it on towers and upgrades"
	earned_rp.tooltip_text = "Research points (RP) earned this run.\n" + rp_rule_text()
	fps_label.visible = false # F3 shows it

	# Hotkeys live in keycap badges, separate from the button text.
	for i in speed_buttons().size():
		UiIcons.set_key_badge(speed_buttons()[i], str(i + 1))
	UiIcons.set_key_badge(start_wave_button, "Enter")
	UiIcons.set_key_badge(upgrade_button, "U")
	UiIcons.set_key_badge(target_button, "T")
	UiIcons.set_key_badge(unpause_button, "Esc")
	upgrade_button.mouse_entered.connect(set_previewing.bind(-1))
	upgrade_button.mouse_exited.connect(set_previewing.bind(-2))
	path_choice = PathChoice.new(self)
	path_choice.name = "PathChoice"
	add_child(path_choice)

	win_panel.visible = false
	loss_panel.visible = false

	start_wave_button.button_down.connect(func() -> void: SignalBus.wave_start.emit())
	upgrade_button.button_down.connect(upgrade_selected_tower)
	sell_button.button_down.connect(func() -> void: SignalBus.sell_tower.emit())
	target_button.button_down.connect(cycle_target_mode.bind(1))
	game_speed_one_button.button_down.connect(set_game_speed.bind(1))
	game_speed_two_button.button_down.connect(set_game_speed.bind(2))
	game_speed_three_button.button_down.connect(set_game_speed.bind(3))
	win_back_to_command_center.button_down.connect(LevelState.exit_to_command_center)
	loss_back_to_command_center.button_down.connect(LevelState.exit_to_command_center)
	unpause_button.button_down.connect(set_paused.bind(false))
	quit_level_button.button_down.connect(LevelState.exit_to_command_center)

## One build button per tower in data/towers/, stacked under the template's position.
func create_tower_buttons() -> void:
	var index: int = 0
	for t_type in GameC.tower_types():
		var button: Button = tower_button_template.duplicate()
		button.unique_name_in_owner = false
		button.name = "%sButton" % GameC.TowerType.find_key(t_type).capitalize().replace(" ", "")
		button.position.y += index * TOWER_BUTTON_SPACING
		button.tooltip_text = GameC.tower(t_type).description
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.button_down.connect(func() -> void: SignalBus.update_building_selection.emit(t_type))
		tower_button_template.get_parent().add_child(button)
		tower_buttons[t_type] = button
		index += 1
	tower_button_template.queue_free()

func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("escape"): # HUD receives this before the game manager
		if path_choice.visible:
			path_choice.close()
			get_viewport().set_input_as_handled()
			return
		if LevelState.tower_selection == null and not LevelState.is_building:
			set_paused(not LevelState.paused)
			get_viewport().set_input_as_handled()
		return

	if not (event is InputEventKey and event.pressed and not event.echo):
		return
	var keycode: Key = event.keycode

	for t_type: GameC.TowerType in tower_buttons:
		if keycode == GameC.tower(t_type).hotkey:
			SignalBus.update_building_selection.emit(t_type)
			return

	if keycode == KEY_F3:
		fps_label.visible = not fps_label.visible
	elif keycode == KEY_U:
		upgrade_selected_tower()
	elif keycode == KEY_T:
		cycle_target_mode(-1 if event.shift_pressed else 1)
	elif keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		SignalBus.wave_start.emit()
	elif keycode in SPEED_KEYS:
		set_game_speed(SPEED_KEYS[keycode])

func speed_buttons() -> Array[Button]:
	return [game_speed_one_button, game_speed_two_button, game_speed_three_button]

func set_game_speed(speed: int) -> void:
	game_speed = speed
	if not LevelState.paused:
		LevelState.set_time_scale(speed)

func set_paused(paused: bool) -> void:
	if LevelState.is_level_over():
		return
	LevelState.paused = paused
	LevelState.set_time_scale(0 if paused else game_speed)

func _process(_delta: float) -> void:
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	if LevelState.break_left >= 0:
		wave_label.text = "Next wave in %ds" % ceili(LevelState.break_left)
	else:
		wave_label.text = "Wave %d/%d" % [maxi(LevelState.waves_started, 1), LevelState.wave_count()]
	gold_label.text = str(LevelState.gold)
	earned_rp.text = "%d RP" % LevelState.earned_rp
	quit_level_button.text = "Quit Level\n(+%d RP)" % LevelState.earned_rp
	for i in speed_buttons().size():
		speed_buttons()[i].set_pressed_no_signal(game_speed == i + 1) # current speed stays pressed in
	pause_panel.visible = LevelState.paused

	# The next wave can start as soon as the current one has finished spawning.
	start_wave_button.disabled = not LevelState.can_start_wave()
	if LevelState.is_level_over():
		start_wave_button.text = "Level over!"
	elif LevelState.spawning:
		start_wave_button.text = "Wave %d In Progress" % LevelState.waves_started
	elif LevelState.waves_started >= LevelState.wave_count():
		start_wave_button.text = "Final wave"
	else:
		start_wave_button.text = "Start Wave %d" % LevelState.next_wave()
	start_wave_button.get_node("KeyBadge").visible = not start_wave_button.disabled

	update_tower_buttons()
	update_upgrade_panel()
	update_wave_info()
	update_range_preview()

	if LevelState.level_won and not win_panel.visible:
		win_research_points_earned.text = win_rp_text()
		win_panel.visible = true
	if LevelState.level_lost and not loss_panel.visible:
		loss_research_points_earned.text = loss_rp_text()
		loss_panel.visible = true

## ---------------------------------
## ---------- RP MESSAGES ----------
## ---------------------------------

## How this level pays RP, given the progress made before this run.
func rp_rule_text() -> String:
	if LevelState.won_before:
		return "You've won this level before: playing it again earns no RP."
	var text: String = "+%d RP for each wave you clear for the first time" % GameC.RP_PER_NEW_WAVE
	if LevelState.best_before > 0:
		text += " (wave %d on)" % (LevelState.best_before + 1)
	return text + ", +%d RP for winning." % GameC.level(LevelState.level).win_rp

func plural(count: int, word: String) -> String:
	return "%d %s%s" % [count, word, "" if count == 1 else "s"]

func win_rp_text() -> String:
	if LevelState.won_before:
		return "No RP: you've won this level before."
	var lines: PackedStringArray = []
	if LevelState.rp_from_waves > 0:
		lines.append("%s cleared: +%d RP" % [plural(LevelState.run_best_wave - LevelState.best_before, "new wave"), LevelState.rp_from_waves])
	lines.append("First win: +%d RP" % LevelState.rp_from_win)
	lines.append("Total: +%d RP" % LevelState.earned_rp)
	return "\n".join(lines)

func loss_rp_text() -> String:
	if LevelState.won_before:
		return "No RP: you've won this level before."
	if LevelState.rp_from_waves > 0:
		return "%s cleared: +%d RP\nYour best here is now wave %d of %d." % [
			plural(LevelState.run_best_wave - LevelState.best_before, "new wave"), LevelState.rp_from_waves,
			LevelState.run_best_wave, LevelState.wave_count()]
	if LevelState.best_before == 0:
		return "No waves cleared, so no RP.\nEach wave you clear for the first time pays %d RP." % GameC.RP_PER_NEW_WAVE
	return "No RP: you'd already cleared up to wave %d.\nClear wave %d to earn RP." % [
		LevelState.best_before, LevelState.best_before + 1]

func update_tower_buttons() -> void:
	for t_type: GameC.TowerType in tower_buttons:
		var button: Button = tower_buttons[t_type]
		var data: TowerDef = GameC.tower(t_type)
		if GameState.is_tower_unlocked(t_type):
			var short_name: String = data.label.trim_suffix(" Tower")
			button.text = "%s\n%dg" % [short_name, data.cost]
			button.icon = UiIcons.sprite_frame(data.sprite, 0, TOWER_ICON_SCALE)
			button.disabled = LevelState.gold < data.cost
			UiIcons.set_key_badge(button, OS.get_keycode_string(data.hotkey)).visible = true
		else:
			button.text = "Locked"
			button.icon = UiIcons.LOCK
			button.disabled = true
			UiIcons.set_key_badge(button, "").visible = false

## The wave panel lists the wave that's spawning, or the next one to start. With the Scout
## research it also previews the two waves after that.
func update_wave_info() -> void:
	if LevelState.is_level_over():
		wave_info_header.text = "Level over!"
		wave_enemies.text = ""
		return

	var shown: int = LevelState.waves_started if LevelState.spawning else mini(LevelState.next_wave(), LevelState.wave_count())
	wave_info_header.text = "Wave %d" % shown

	var lines: PackedStringArray = []
	var enemy_counts: Dictionary = wave_enemy_counts(shown)
	for enemy: GameC.EnemyType in enemy_counts:
		var count: int = enemy_counts[enemy]
		lines.append("%d %s%s" % [count, GameC.enemy(enemy).label, "" if count == 1 else "s"])
	if GameState.owns_research(&"scout"):
		for wave in range(shown + 1, mini(shown + 2, LevelState.wave_count()) + 1):
			var names: PackedStringArray = []
			for enemy: GameC.EnemyType in wave_enemy_counts(wave):
				names.append(GameC.enemy(enemy).label.trim_suffix(" Slime"))
			lines.append("Wave %d: %s" % [wave, ", ".join(names)])
	wave_enemies.text = "\n".join(lines)

func wave_enemy_counts(wave: int) -> Dictionary:
	var counts: Dictionary = {}
	for phase: SpawnPhase in GameC.level(LevelState.level).wave_phases(wave):
		counts[phase.enemy_type] = counts.get(phase.enemy_type, 0) + phase.count
	return counts

func update_upgrade_panel() -> void:
	var tower: Tower = LevelState.tower_selection
	tower_info_panel.visible = tower != null
	if tower == null:
		return

	# The sprite, level and stats only change when another tower is picked or this one levels up.
	var key: Array = [tower.get_instance_id(), tower.lvl, tower.path]
	if shown_tower != key:
		shown_tower = key
		build_tower_details(tower)

	upgrade_button.get_node("KeyBadge").visible = not tower.is_max_level()
	if tower.is_max_level():
		upgrade_button.disabled = true
		upgrade_button.text = "Max\nLevel"
	else:
		upgrade_button.disabled = LevelState.gold < tower.get_upgrade_cost()
		upgrade_button.text = "Upgrade\n%dg" % tower.get_upgrade_cost()

	sell_button.text = "Sell\n%dg" % tower.get_sell_value()

	target_row.visible = tower.uses_targeting
	if tower.uses_targeting:
		target_button.text = Tower.TARGET_MODE_NAMES[tower.target_mode]
		target_button.tooltip_text = "Attacks %s.\nClick or press T to change (Shift+T goes back)." \
			% TARGET_MODE_HELP[tower.target_mode]

	# The panel grows and shrinks with its rows (stats, target).
	tower_info_panel.offset_bottom = tower_info_panel.offset_top + panel_content.offset_top \
		+ panel_content.get_combined_minimum_size().y + PANEL_BOTTOM_MARGIN

## Upgrades the selected tower. At its branch point this opens the path pop-up instead.
func upgrade_selected_tower() -> void:
	var tower: Tower = LevelState.tower_selection
	if tower == null or path_choice.visible or tower.is_max_level():
		return
	if tower.needs_path_choice():
		if LevelState.gold >= tower.get_upgrade_cost() and not LevelState.is_level_over():
			path_choice.open(tower)
		return
	SignalBus.upgrade_tower.emit(-1)

## Changes the selected tower's target mode; `step` is 1 for the next mode, -1 for the previous.
func cycle_target_mode(step: int) -> void:
	var tower: Tower = LevelState.tower_selection
	if tower != null and tower.uses_targeting and not LevelState.is_level_over():
		tower.cycle_target_mode(step)

## Fills the tower panel: sprite at its current level, "Level x / max" with pips, each stat the
## tower has, and what the next upgrade does. Hovering Upgrade previews new values.
func build_tower_details(tower: Tower) -> void:
	var data: TowerDef = tower.data()
	var max_lvl: int = data.max_level()
	tower_icon.texture = UiIcons.sprite_frame(data.sprite, data.sprite_frame(tower.lvl, tower.path), PANEL_ICON_SCALE)
	tower_type_label.text = data.display_name(tower.path)
	tower_level_label.text = "Level %d / %d" % [tower.lvl, max_lvl]

	for pip in level_pips.get_children():
		level_pips.remove_child(pip)
		pip.queue_free()
	for i in max_lvl:
		var pip: TextureRect = TextureRect.new()
		pip.texture = UiIcons.PIP_FULL if i < tower.lvl else UiIcons.PIP_EMPTY
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		level_pips.add_child(pip)

	for row in stats_box.get_children():
		stats_box.remove_child(row)
		row.queue_free()
	stat_rows.clear()
	var now: Dictionary = tower.stats # With research applied
	for stat: Array in STAT_DISPLAY:
		if stat[0] in now:
			stats_box.add_child(stat_row(stat[0], stat[1], now[stat[0]]))

	if tower.is_max_level():
		next_upgrade_label.text = "Fully upgraded"
	elif tower.needs_path_choice():
		next_upgrade_label.text = "Next: choose %s or %s" % [data.paths[0].name, data.paths[1].name]
	else:
		next_upgrade_label.text = "Next: " + data.level_data(tower.lvl + 1, tower.path).upgrade_desc
	next_upgrade_label.add_theme_color_override("font_color", MUTED_COLOR)
	refresh_preview()

## A stat value as players read it. Delays are shown as attacks per second, so bigger is better.
## `units` is off for the "before" half of a preview ("0.71 -> 1.43/s") to keep it short.
static func format_stat(key: String, value: float, units: bool = true) -> String:
	match key:
		"atk_cooldown":
			var per_second: String = "%.2f" % (1.0 / value)
			per_second = per_second.rstrip("0").trim_suffix(".")
			return per_second + ("/s" if units else "")
		"boost_length", "fire_patch_time", "stun_time", "slow_time":
			return ("%.1fs" if units else "%.1f") % value
		"burn_dps", "ramp_per_sec":
			return ("%d/s" if units else "%d") % int(value)
		"stun_bonus":
			return "+%d%%" % roundi(value * 100)
		"ramp_max":
			return "+%d" % int(value)
		"crit_every":
			return "1 in %d" % int(value)
		_:
			return str(int(value))

func stat_row(key: String, stat_name: String, now_value: float) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = stat_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", MUTED_COLOR)
	var value_label: Label = Label.new()
	value_label.text = format_stat(key, now_value)
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_label)
	row.add_child(value_label)
	stat_rows.append({"key": key, "label": value_label, "now": now_value})
	return row

## `what`: -2 stop previewing, -1 the Upgrade button.
func set_previewing(what: int) -> void:
	previewing = what
	refresh_preview()

## Kept for the screenshot test: previews the next upgrade as if Upgrade were hovered.
func show_upgrade_preview(on: bool) -> void:
	set_previewing(-1 if on else -2)

## While Upgrade is hovered, stats that upgrade changes show "now -> after",
## green if better and orange if worse. Otherwise the panel only shows what the tower has now.
func refresh_preview() -> void:
	var next: Dictionary = preview_stats()
	for row: Dictionary in stat_rows:
		var label: Label = row["label"]
		var key: String = row["key"]
		var changes: bool = key in next and next[key] != row["now"]
		if changes:
			label.text = "%s -> %s" % [format_stat(key, row["now"], false), format_stat(key, next[key])]
			# A lower attack delay is better; for every other stat, higher is better.
			var better: bool = (next[key] < row["now"]) if key == "atk_cooldown" else (next[key] > row["now"])
			label.add_theme_color_override("font_color", STAT_UP_COLOR if better else STAT_DOWN_COLOR)
		else:
			label.text = format_stat(key, row["now"])
			label.remove_theme_color_override("font_color")

## Tells the map what range to preview (a ring around the selected tower): the next level's while
## Upgrade is hovered, or a path's while its button in the path pop-up is hovered.
func update_range_preview() -> void:
	var next: Dictionary = preview_stats()
	var picker: Tower = path_choice.tower
	if path_choice.visible and path_choice.hovered_path >= 0 and is_instance_valid(picker):
		next = GameC.research_stats(picker.tower_type, picker.lvl + 1, path_choice.hovered_path)
	LevelState.range_preview = float(next.get("atk_range", -1))

## Stats after the previewed upgrade, or {} when nothing is previewed.
func preview_stats() -> Dictionary:
	var tower: Tower = LevelState.tower_selection
	# At the branch point the path isn't known yet; the path pop-up shows each path's stats.
	if previewing == -2 or tower == null or tower.is_max_level() or tower.needs_path_choice():
		return {}
	return GameC.research_stats(tower.tower_type, tower.lvl + 1, tower.path)
