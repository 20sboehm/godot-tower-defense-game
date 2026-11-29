extends Control
## One button per level in GameC.level_data. Level N unlocks when level N - 1 is cleared.

const BUTTON_SPACING: float = 416

@onready var level_button_template: Button = %LevelButtonTemplate
@onready var back: Button = %Back

func _ready() -> void:
	back.button_down.connect(func() -> void:
		get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn"))
	create_level_buttons()

## Lays the buttons out in a row centered where the template's pair of buttons used to be.
func create_level_buttons() -> void:
	var levels: Array = GameC.level_data.keys()
	levels.sort()
	var row_width: float = levels.size() * BUTTON_SPACING - (BUTTON_SPACING - level_button_template.size.x)
	var row_center: float = level_button_template.position.x + BUTTON_SPACING / 2 + level_button_template.size.x / 2
	var start_x: float = row_center - row_width / 2
	
	for i in levels.size():
		var level: int = levels[i]
		var button: Button = level_button_template.duplicate()
		button.unique_name_in_owner = false
		button.name = "Level%dButton" % level
		button.position.x = start_x + i * BUTTON_SPACING
		button.icon = load(GameC.level_data[level]["icon"])
		if GameState.is_level_unlocked(level):
			button.text = "Start Level %d" % level
			button.button_down.connect(LevelState.start_level.bind(level))
		else:
			button.text = "LOCKED"
			button.disabled = true
		level_button_template.get_parent().add_child(button)
	level_button_template.queue_free()
