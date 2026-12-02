extends Control

@onready var research_points: Label = %ResearchPointsLabel
@onready var select_level: Button = %SelectLevel
@onready var research: Button = %Research
@onready var main_menu: Button = %MainMenu

func _ready() -> void:
	select_level.button_down.connect(_on_select_level_button_down)
	research.button_down.connect(_on_research_button_down)
	main_menu.button_down.connect(_on_main_menu_button_down)

func _process(_delta: float) -> void:
	research_points.text = "RP: " + str(GameState.rp)

func _on_select_level_button_down() -> void:
	get_tree().change_scene_to_file("res://ui/scenes/menu_level_select.tscn")

func _on_research_button_down() -> void:
	get_tree().change_scene_to_file("res://ui/scenes/menu_research.tscn")

func _on_main_menu_button_down() -> void:
	get_tree().change_scene_to_file("res://ui/scenes/menu_main.tscn")
