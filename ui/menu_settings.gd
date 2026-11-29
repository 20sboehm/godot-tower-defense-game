extends Control

@onready var resolution_option: OptionButton = %ResolutionOption
@onready var window_mode_option: OptionButton = %WindowModeOption
@onready var back: Button = %Back

func _ready() -> void:
	resolution_option.selected = GameState.resolution
	window_mode_option.selected = GameState.window_mode
	resolution_option.disabled = GameState.window_mode == GameState.WindowMode.FULLSCREEN
	
	back.button_down.connect(func() -> void: get_tree().change_scene_to_file("res://ui/scenes/menu_main.tscn"))
	resolution_option.item_selected.connect(func(index: int) -> void:
		GameState.set_resolution(index as GameState.Resolution))
	window_mode_option.item_selected.connect(func(index: int) -> void:
		GameState.set_window_mode(index as GameState.WindowMode)
		resolution_option.disabled = GameState.window_mode == GameState.WindowMode.FULLSCREEN)
