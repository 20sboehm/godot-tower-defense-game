extends CanvasLayer
## A small version label in the bottom-right corner of every screen, so it's easy to tell
## whether the running game has the latest changes. The version lives in Project Settings →
## Application → Config → Version (`application/config/version` in project.godot).

const MARGIN: float = 8

func _ready() -> void:
	layer = 100 # Above the HUD and menus.
	var label: Label = Label.new()
	label.theme = preload("res://assets/styles/main_theme.tres") # This layer sits outside the menus/HUD
	label.text = "v" + str(ProjectSettings.get_setting("application/config/version", "?"))
	label.add_theme_font_size_override("font_size", 18) # The pixel font's native size
	label.add_theme_color_override("font_color", Color(0.949, 0.918, 0.843, 0.7))
	label.add_theme_color_override("font_shadow_color", Color(0.078, 0.075, 0.106, 0.8))
	label.add_theme_constant_override("shadow_offset_x", 1)
	label.add_theme_constant_override("shadow_offset_y", 1)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	label.grow_vertical = Control.GROW_DIRECTION_BEGIN
	label.offset_right = -MARGIN
	label.offset_bottom = -MARGIN / 2
	add_child(label)
	# Size it now that the text is known, so it hugs the corner.
	var size: Vector2 = label.get_combined_minimum_size()
	label.offset_left = label.offset_right - size.x
	label.offset_top = label.offset_bottom - size.y
