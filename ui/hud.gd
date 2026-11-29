extends Control
## In-level UI: gold, tower build buttons, game speed, wave info, the selected tower's
## upgrades, and the pause/win/loss panels.

const TOWER_BUTTON_SPACING: float = 96
const SPEED_KEYS: Dictionary = {
	KEY_1: 1, KEY_KP_1: 1,
	KEY_2: 2, KEY_KP_2: 2,
	KEY_3: 3, KEY_KP_3: 3,
}
const UPGRADE_DONE_COLOR: Color = Color("#8fd46a") # bought
const UPGRADE_NEXT_COLOR: Color = Color("#a9a6ba") # next to buy
const TOWER_ICON_SCALE: int = 2

var game_speed: int = 1 # Remembered while paused (time_scale is 0 then).
var tower_buttons: Dictionary = {} # GameC.TowerType -> Button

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
@onready var upgrade_descriptions: Array[Label] = [
	%UpgradeDescription1, %UpgradeDescription2, %UpgradeDescription3, %UpgradeDescription4]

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
	UiIcons.set_key_badge(unpause_button, "Esc")

	win_panel.visible = false
	loss_panel.visible = false

	start_wave_button.button_down.connect(func() -> void: SignalBus.wave_start.emit())
	upgrade_button.button_down.connect(func() -> void: SignalBus.upgrade_tower.emit())
	sell_button.button_down.connect(func() -> void: SignalBus.sell_tower.emit())
	game_speed_one_button.button_down.connect(set_game_speed.bind(1))
	game_speed_two_button.button_down.connect(set_game_speed.bind(2))
	game_speed_three_button.button_down.connect(set_game_speed.bind(3))
	win_back_to_command_center.button_down.connect(LevelState.exit_to_command_center)
	loss_back_to_command_center.button_down.connect(LevelState.exit_to_command_center)
	unpause_button.button_down.connect(set_paused.bind(false))
	quit_level_button.button_down.connect(LevelState.exit_to_command_center)

## One build button per tower in GameC.t_data, stacked under the template's position.
func create_tower_buttons() -> void:
	var index: int = 0
	for t_type in GameC.tower_types():
		var button: Button = tower_button_template.duplicate()
		button.unique_name_in_owner = false
		button.name = "%sButton" % GameC.TowerType.find_key(t_type).capitalize().replace(" ", "")
		button.position.y += index * TOWER_BUTTON_SPACING
		button.tooltip_text = GameC.t_data[t_type]["description"]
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
		if keycode == GameC.t_data[t_type]["hotkey"]:
			SignalBus.update_building_selection.emit(t_type)
			return

	if keycode == KEY_F3:
		fps_label.visible = not fps_label.visible
	elif keycode == KEY_U:
		SignalBus.upgrade_tower.emit()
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
	wave_label.text = "Wave %d/%d" % [LevelState.wave, GameC.level_wave_count(LevelState.level)]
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
		var data: Dictionary = GameC.t_data[t_type]
		if GameState.is_tower_unlocked(t_type):
			var short_name: String = data["label"].trim_suffix(" Tower")
			button.text = "%s\n%dg" % [short_name, data["cost"]]
			button.icon = UiIcons.sprite_frame(data["sprite"], 0, TOWER_ICON_SCALE)
			button.disabled = LevelState.gold < data["cost"]
			UiIcons.set_key_badge(button, OS.get_keycode_string(data["hotkey"])).visible = true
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
	for phase: Dictionary in GameC.level_wave_data[LevelState.level][LevelState.wave]:
		enemy_counts[phase["enemy_type"]] = enemy_counts.get(phase["enemy_type"], 0) + phase["count"]

	var lines: PackedStringArray = []
	for enemy: GameC.EnemyType in enemy_counts:
		var count: int = enemy_counts[enemy]
		lines.append("%d %s%s" % [count, GameC.e_data[enemy]["label"], "" if count == 1 else "s"])
	wave_enemies.text = "\n".join(lines)

func update_upgrade_panel() -> void:
	var tower: Tower = LevelState.tower_selection
	tower_info_panel.visible = tower != null
	if tower == null:
		return

	var levels: Dictionary = GameC.t_data[tower.tower_type]["lvl_data"]
	tower_type_label.text = GameC.t_data[tower.tower_type]["label"]
	tower_level_label.text = "Level %d" % tower.lvl

	# Show bought upgrades in green and the next one in grey.
	for i in upgrade_descriptions.size():
		var desc: Label = upgrade_descriptions[i]
		var desc_lvl: int = i + 1
		desc.visible = desc_lvl <= tower.lvl + 1 and desc_lvl in levels
		if desc.visible:
			desc.text = "%d: %s" % [desc_lvl, levels[desc_lvl]["upgrade_desc"]]
			var color: Color = UPGRADE_NEXT_COLOR if desc_lvl == tower.lvl + 1 else UPGRADE_DONE_COLOR
			desc.add_theme_color_override("font_color", color)

	upgrade_button.get_node("KeyBadge").visible = not tower.is_max_level()
	if tower.is_max_level():
		upgrade_button.disabled = true
		upgrade_button.text = "Max\nLevel"
	else:
		upgrade_button.disabled = LevelState.gold < tower.get_upgrade_cost()
		upgrade_button.text = "Upgrade\n%dg" % tower.get_upgrade_cost()

	sell_button.text = "Sell\n%dg" % tower.get_sell_value()
