extends Control
## One panel per permanent upgrade in GameC.upgrade_data, laid out in a two-column grid.

const COLUMNS: int = 2
const PANEL_SPACING: Vector2 = Vector2(416, 288)

var panels: Dictionary = {} # GameC.Upgrade -> Panel

@onready var research_points: Label = %ResearchPointsLabel
@onready var upgrade_panel_template: Panel = %UpgradePanelTemplate
@onready var back: Button = %Back

func _ready() -> void:
	back.button_down.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn"))
	
	var index: int = 0
	for upgrade: GameC.Upgrade in GameC.upgrade_data:
		var panel: Panel = upgrade_panel_template.duplicate()
		panel.unique_name_in_owner = false
		panel.position += Vector2(index % COLUMNS, floori(float(index) / COLUMNS)) * PANEL_SPACING
		panel.get_node("UpgradeButton").button_down.connect(func() -> void: GameState.buy_upgrade(upgrade))
		upgrade_panel_template.get_parent().add_child(panel)
		panels[upgrade] = panel
		index += 1
	upgrade_panel_template.queue_free()

func _process(_delta: float) -> void:
	research_points.text = "RP: %d" % GameState.rp
	for upgrade: GameC.Upgrade in panels:
		update_panel(upgrade, panels[upgrade])

func update_panel(upgrade: GameC.Upgrade, panel: Panel) -> void:
	var data: Dictionary = GameC.upgrade_data[upgrade]
	var lvl: int = GameState.get_upgrade_level(upgrade)
	var max_lvl: int = GameC.upgrade_max_level(upgrade)
	var button: Button = panel.get_node("UpgradeButton")
	
	panel.get_node("Title").text = "%s (%d/%d)" % [data["label"], lvl, max_lvl]
	panel.get_node("Current").text = "Current: %s%s" % [data["lvl_data"][lvl]["value"], data["unit"]]
	
	if lvl >= max_lvl:
		panel.get_node("Next").text = "Next: NA"
		button.text = "Max Level"
		button.disabled = true
		return
	
	var next: Dictionary = data["lvl_data"][lvl + 1]
	panel.get_node("Next").text = "Next: %s%s" % [next["value"], data["unit"]]
	button.text = "Upgrade\n%d RP" % next["upgrade_cost"]
	button.disabled = GameState.rp < next["upgrade_cost"]
