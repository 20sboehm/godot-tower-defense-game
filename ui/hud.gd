extends Control
## In-level UI: gold, tower build buttons, game speed, wave info, the selected tower's
## upgrades, and the pause/win/loss panels.

const TOWER_BUTTON_SPACING: float = 96
const SPEED_KEYS: Dictionary = {
	KEY_1: 1, KEY_KP_1: 1,
	KEY_2: 2, KEY_KP_2: 2,
	KEY_3: 3, KEY_KP_3: 3,
}
const STAT_UP_COLOR: Color = Color("#8fd46a") # a stat the next upgrade improves
const MUTED_COLOR: Color = Color("#a9a6ba") # stat names, next-upgrade line
const TOWER_ICON_SCALE: int = 2 # build buttons
const PANEL_ICON_SCALE: int = 3 # tower info panel: same pixel size as the map
const TARGET_ROW_SPACE: float = 68 # height the Target row takes; towers without it close the gap
const TARGET_MODE_HELP: Dictionary = {
	Tower.TargetMode.FIRST: "the slime furthest along the path",
	Tower.TargetMode.LAST: "the slime least far along the path",
	Tower.TargetMode.STRONGEST: "the slime with the most health left",
	Tower.TargetMode.CLOSEST: "the slime closest to the tower",
}

## Stats shown in the tower panel, in order: key in TowerLevel.stats, label, number format.
## Towers only show the stats they have.
const STAT_DISPLAY: Array = [
	["damage", "Damage", "%d"],
	["atk_range", "Range", "%d"],
	["atk_cooldown", "Attack speed", ""], # stored as a delay; shown as attacks per second
	["pierce", "Pierce", "%d"],
	["zap_count", "Chain", "%d"],
	["boost_length", "Boost", "%.1fs"],
]

var game_speed: int = 1 # Remembered while paused (time_scale is 0 then).
var tower_buttons: Dictionary = {} # GameC.TowerType -> Button
var shown_tower: Array = [] # [tower instance id, level] the info panel was last built for
var stat_rows: Array[Dictionary] = [] # {label, now, preview, improves} per stat in the tower panel
var previewing_upgrade: bool = false # mouse is over the Upgrade button
var panel_layout: Dictionary = {} # Control -> offset_top/offset_bottom as laid out in the scene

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
@onready var target_label: Label = %TargetLabel
@onready var target_button: Button = %TargetButton

@onready var fps_label: Label = %FPSLabel

func _ready() -> void:
	create_tower_buttons()
	UiIcons.add_to_label(gold_label, UiIcons.COIN)
	UiIcons.add_to_label(earned_rp, UiIcons.RESEARCH)
	gold_label.tooltip_text = "Gold: spend it on towers and upgrades"
	earned_rp.tooltip_text = "Research points earned this level"
	fps_label.visible = false # F3 shows it

	# Hotkeys live in keycap badges, separate from the button text.
	for i in speed_buttons().size():
		UiIcons.set_key_badge(speed_buttons()[i], str(i + 1))
	UiIcons.set_key_badge(start_wave_button, "Enter")
	UiIcons.set_key_badge(upgrade_button, "U")
	UiIcons.set_key_badge(target_button, "T")
	for control: Control in [tower_info_panel, upgrade_button, sell_button]:
		panel_layout[control] = Vector2(control.offset_top, control.offset_bottom)
	UiIcons.set_key_badge(unpause_button, "Esc")
	upgrade_button.mouse_entered.connect(show_upgrade_preview.bind(true))
	upgrade_button.mouse_exited.connect(show_upgrade_preview.bind(false))

	win_panel.visible = false
	loss_panel.visible = false

	start_wave_button.button_down.connect(func() -> void: SignalBus.wave_start.emit())
	upgrade_button.button_down.connect(func() -> void: SignalBus.upgrade_tower.emit())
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
		SignalBus.upgrade_tower.emit()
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
		Engine.time_scale = speed

func set_paused(paused: bool) -> void:
	if LevelState.is_level_over():
		return
	LevelState.paused = paused
	Engine.time_scale = 0 if paused else game_speed

func _process(_delta: float) -> void:
	fps_label.text = "%d FPS" % Engine.get_frames_per_second()
	wave_label.text = "Wave %d/%d" % [LevelState.wave, GameC.level(LevelState.level).wave_count()]
	gold_label.text = str(LevelState.gold)
	earned_rp.text = "%d RP" % LevelState.earned_rp
	quit_level_button.text = "Quit Level\n(+%d RP)" % LevelState.earned_rp
	for i in speed_buttons().size():
		speed_buttons()[i].set_pressed_no_signal(game_speed == i + 1) # current speed stays pressed in
	pause_panel.visible = LevelState.paused

	if LevelState.is_level_over():
		start_wave_button.disabled = true
		start_wave_button.text = "Level over!"
	elif LevelState.wave_active:
		start_wave_button.disabled = true
		start_wave_button.text = "Wave %d In Progress" % LevelState.wave
	else:
		start_wave_button.disabled = false
		start_wave_button.text = "Start Wave %d" % LevelState.wave
	start_wave_button.get_node("KeyBadge").visible = not start_wave_button.disabled

	update_tower_buttons()
	update_upgrade_panel()
	update_wave_info()

	if LevelState.level_won and not win_panel.visible:
		win_research_points_earned.text = "You earned %d research points" % LevelState.earned_rp
		win_panel.visible = true
	if LevelState.level_lost and not loss_panel.visible:
		loss_research_points_earned.text = "You earned %d research points" % LevelState.earned_rp
		loss_panel.visible = true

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

func update_wave_info() -> void:
	if LevelState.is_level_over():
		wave_info_header.text = "Level over!"
		wave_enemies.text = ""
		return

	wave_info_header.text = "Wave %d" % LevelState.wave

	var enemy_counts: Dictionary = {}
	for phase: SpawnPhase in GameC.level(LevelState.level).wave_phases(LevelState.wave):
		enemy_counts[phase.enemy_type] = enemy_counts.get(phase.enemy_type, 0) + phase.count

	var lines: PackedStringArray = []
	for enemy: GameC.EnemyType in enemy_counts:
		var count: int = enemy_counts[enemy]
		lines.append("%d %s%s" % [count, GameC.enemy(enemy).label, "" if count == 1 else "s"])
	wave_enemies.text = "\n".join(lines)

func update_upgrade_panel() -> void:
	var tower: Tower = LevelState.tower_selection
	tower_info_panel.visible = tower != null
	if tower == null:
		return

	# The sprite, level and stats only change when another tower is picked or this one levels up.
	if shown_tower != [tower.get_instance_id(), tower.lvl]:
		shown_tower = [tower.get_instance_id(), tower.lvl]
		build_tower_details(tower)

	upgrade_button.get_node("KeyBadge").visible = not tower.is_max_level()
	if tower.is_max_level():
		upgrade_button.disabled = true
		upgrade_button.text = "Max\nLevel"
	else:
		upgrade_button.disabled = LevelState.gold < tower.get_upgrade_cost()
		upgrade_button.text = "Upgrade\n%dg" % tower.get_upgrade_cost()

	sell_button.text = "Sell\n%dg" % tower.get_sell_value()

	if tower.uses_targeting:
		target_button.text = Tower.TARGET_MODE_NAMES[tower.target_mode]
		target_button.tooltip_text = "Attacks %s.\nClick or press T to change (Shift+T goes back)." \
			% TARGET_MODE_HELP[tower.target_mode]

## Changes the selected tower's target mode; `step` is 1 for the next mode, -1 for the previous.
func cycle_target_mode(step: int) -> void:
	var tower: Tower = LevelState.tower_selection
	if tower != null and tower.uses_targeting and not LevelState.is_level_over():
		tower.cycle_target_mode(step)

## Shows the Target row only for towers that attack slimes, closing the gap when it's hidden.
func layout_target_row(tower: Tower) -> void:
	target_label.visible = tower.uses_targeting
	target_button.visible = tower.uses_targeting
	var shift: float = 0.0 if tower.uses_targeting else -TARGET_ROW_SPACE
	for control: Control in [upgrade_button, sell_button]:
		control.offset_top = panel_layout[control].x + shift
		control.offset_bottom = panel_layout[control].y + shift
	tower_info_panel.offset_bottom = panel_layout[tower_info_panel].y + shift

## Fills the tower panel: sprite at its current level, "Level x / max" with pips, each stat the
## tower has, and what the next upgrade does. Hovering Upgrade previews the new stat values.
func build_tower_details(tower: Tower) -> void:
	var data: TowerDef = GameC.tower(tower.tower_type)
	var max_lvl: int = data.max_level()
	tower_icon.texture = UiIcons.sprite_frame(data.sprite, tower.lvl - 1, PANEL_ICON_SCALE)
	tower_type_label.text = data.label
	tower_level_label.text = "Level %d / %d" % [tower.lvl, max_lvl]
	layout_target_row(tower)

	for pip in level_pips.get_children():
		pip.queue_free()
	for i in max_lvl:
		var pip: TextureRect = TextureRect.new()
		pip.texture = UiIcons.PIP_FULL if i < tower.lvl else UiIcons.PIP_EMPTY
		pip.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		level_pips.add_child(pip)

	for row in stats_box.get_children():
		row.queue_free()
	stat_rows.clear()
	var now: Dictionary = data.stats(tower.lvl)
	var next: Dictionary = {} if tower.is_max_level() else data.stats(tower.lvl + 1)
	for stat: Array in STAT_DISPLAY:
		var key: String = stat[0]
		if key not in now:
			continue
		var now_text: String = format_stat(key, now[key])
		var improves: bool = key in next and next[key] != now[key]
		var preview_text: String = now_text
		if improves:
			preview_text = "%s -> %s" % [format_stat(key, now[key], false), format_stat(key, next[key])]
		stats_box.add_child(stat_row(stat[1], now_text, preview_text, improves))

	if tower.is_max_level():
		next_upgrade_label.text = "Fully upgraded"
	else:
		next_upgrade_label.text = "Next: " + data.levels[tower.lvl].upgrade_desc
	next_upgrade_label.add_theme_color_override("font_color", MUTED_COLOR)
	show_upgrade_preview(previewing_upgrade)

## A stat value as players read it. Delays are shown as attacks per second, so bigger is better.
## `units` is off for the "before" half of a preview ("0.71 -> 1.43/s") to keep it short.
static func format_stat(key: String, value: float, units: bool = true) -> String:
	match key:
		"atk_cooldown":
			var per_second: String = "%.2f" % (1.0 / value)
			per_second = per_second.rstrip("0").trim_suffix(".")
			return per_second + ("/s" if units else "")
		"boost_length":
			return ("%.1fs" if units else "%.1f") % value
		_:
			return str(int(value))

func stat_row(stat_name: String, now_text: String, preview_text: String, improves: bool) -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	var name_label: Label = Label.new()
	name_label.text = stat_name
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.add_theme_color_override("font_color", MUTED_COLOR)
	var value_label: Label = Label.new()
	value_label.text = now_text
	value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(name_label)
	row.add_child(value_label)
	stat_rows.append({"label": value_label, "now": now_text, "preview": preview_text, "improves": improves})
	return row

## While the Upgrade button is hovered, stats the upgrade changes show "now -> after" in green.
## Otherwise the panel only shows what the tower has right now.
func show_upgrade_preview(on: bool) -> void:
	previewing_upgrade = on
	for row: Dictionary in stat_rows:
		var label: Label = row["label"]
		var preview: bool = on and row["improves"]
		label.text = row["preview"] if preview else row["now"]
		if preview:
			label.add_theme_color_override("font_color", STAT_UP_COLOR)
		else:
			label.remove_theme_color_override("font_color")
