extends Control
## One panel per tower that costs RP to unlock, laid out in a two-column grid.

const COLUMNS: int = 2
const PANEL_SPACING: Vector2 = Vector2(672, 320)

var unlock_buttons: Dictionary = {} # GameC.TowerType -> Button

@onready var research_points: Label = %ResearchPointsLabel
@onready var tower_panel_template: Panel = %TowerPanelTemplate
@onready var back_button: Button = $BackButton

func _ready() -> void:
	back_button.button_down.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn"))
	create_tower_panels()

func create_tower_panels() -> void:
	var index: int = 0
	for t_type in GameC.tower_types():
		if GameC.t_data[t_type]["unlock_rp_cost"] == 0:
			continue # Available from the start.
		var panel: Panel = tower_panel_template.duplicate()
		panel.unique_name_in_owner = false
		panel.position += Vector2(index % COLUMNS, floori(float(index) / COLUMNS)) * PANEL_SPACING
		panel.get_node("Title").text = GameC.t_data[t_type]["label"]
		panel.get_node("Description").text = GameC.t_data[t_type]["description"]
		var button: Button = panel.get_node("UnlockButton")
		button.button_down.connect(func() -> void: GameState.buy_tower_unlock(t_type))
		unlock_buttons[t_type] = button
		add_child(panel)
		index += 1
	tower_panel_template.queue_free()

func _process(_delta: float) -> void:
	research_points.text = "RP: %d" % GameState.rp
	for t_type: GameC.TowerType in unlock_buttons:
		var button: Button = unlock_buttons[t_type]
		var cost: int = GameC.t_data[t_type]["unlock_rp_cost"]
		if GameState.is_tower_unlocked(t_type):
			button.text = "UNLOCKED"
			button.disabled = true
		else:
			button.text = "Unlock\n%d RP" % cost
			button.disabled = GameState.rp < cost
