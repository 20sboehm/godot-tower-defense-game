class_name PathChoice
extends Panel
## The pop-up that opens when a tower at its branch point is upgraded: one card per path, each
## with the path's look, description and the stats that change, and a button that buys it.
## Built in code; the HUD creates one and opens it with open().

const CARD_WIDTH: float = 400
const SPRITE_SCALE: int = 4
const GOLD: Color = Color("#f2cf5b")
const CARD_BG: Color = Color("#1b1a26")
const CARD_BORDER: Color = Color("#4a4760")

## The tower being upgraded, or null while closed.
var tower: Tower = null
var choose_buttons: Array[Button] = []
## The path whose Choose button is hovered (its range shows on the map), or -1.
var hovered_path: int = -1

var hud: Control # For its stat list and formatting
var title: Label
var cards: HBoxContainer
var cancel_button: Button

func _init(owner_hud: Control) -> void:
	hud = owner_hud
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_CENTER)

	var box: VBoxContainer = VBoxContainer.new()
	box.name = "Content"
	box.position = Vector2(28, 20)
	box.add_theme_constant_override("separation", 16)
	add_child(box)

	title = Label.new()
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", GOLD)
	box.add_child(title)

	cards = HBoxContainer.new()
	cards.add_theme_constant_override("separation", 20)
	box.add_child(cards)

	cancel_button = Button.new()
	cancel_button.text = "Cancel"
	cancel_button.focus_mode = Control.FOCUS_NONE
	cancel_button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	cancel_button.custom_minimum_size = Vector2(200, 56)
	cancel_button.pressed.connect(close)
	box.add_child(cancel_button)

func _ready() -> void:
	UiIcons.set_key_badge(cancel_button, "Esc")

func _process(_delta: float) -> void:
	if tower == null:
		return
	# Close if the tower was deselected, sold or upgraded some other way.
	if not is_instance_valid(tower) or LevelState.tower_selection != tower or not tower.needs_path_choice():
		close()
		return
	var cost: int = tower.get_upgrade_cost()
	for button in choose_buttons:
		button.disabled = LevelState.gold < cost or LevelState.is_level_over()

## Shows the two paths of `for_tower`, which must be at its branch point.
func open(for_tower: Tower) -> void:
	tower = for_tower
	hovered_path = -1
	var data: TowerDef = tower.data()
	title.text = "Choose a path for your %s" % data.label
	for card in cards.get_children():
		cards.remove_child(card)
		card.queue_free()
	choose_buttons.clear()
	for i in data.paths.size():
		cards.add_child(_card(i))
	var content: Control = get_node("Content")
	var needed: Vector2 = content.get_combined_minimum_size()
	size = needed + Vector2(56, 40)
	position = (get_parent_area_size() - size) / 2
	visible = true

func close() -> void:
	tower = null
	hovered_path = -1
	visible = false

## Buys path `index` for the tower.
func choose(index: int) -> void:
	if tower == null or LevelState.gold < tower.get_upgrade_cost():
		return
	LevelState.tower_selection = tower
	SignalBus.upgrade_tower.emit(index)
	close()

func _card(index: int) -> PanelContainer:
	var data: TowerDef = tower.data()
	var path: TowerPath = data.paths[index]
	var next_lvl: int = tower.lvl + 1

	var card: PanelContainer = PanelContainer.new()
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = CARD_BG
	style.border_color = CARD_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", style)

	var box: VBoxContainer = VBoxContainer.new()
	box.custom_minimum_size.x = CARD_WIDTH
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)

	var name_label: Label = Label.new()
	name_label.text = path.name
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.add_theme_color_override("font_color", GOLD)
	box.add_child(name_label)

	var sprite: TextureRect = TextureRect.new()
	sprite.texture = UiIcons.sprite_frame(data.sprite, data.sprite_frame(next_lvl, index), SPRITE_SCALE)
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	sprite.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	box.add_child(sprite)

	var desc: Label = Label.new()
	desc.text = path.description
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	desc.custom_minimum_size.x = CARD_WIDTH
	box.add_child(desc)

	# Every stat the path has, with "before -> after" where it changes.
	var now: Dictionary = tower.stats
	var after: Dictionary = GameC.research_stats(tower.tower_type, next_lvl, index)
	var stats: VBoxContainer = VBoxContainer.new()
	stats.add_theme_constant_override("separation", 0)
	box.add_child(stats)
	for stat: Array in hud.STAT_DISPLAY:
		var key: String = stat[0]
		if key not in after:
			continue
		var row: HBoxContainer = HBoxContainer.new()
		var stat_name: Label = Label.new()
		stat_name.text = stat[1]
		stat_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stat_name.add_theme_color_override("font_color", hud.MUTED_COLOR)
		var value: Label = Label.new()
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		if key in now and now[key] != after[key]:
			value.text = "%s -> %s" % [hud.format_stat(key, now[key], false), hud.format_stat(key, after[key])]
			var better: bool = (after[key] < now[key]) if key == "atk_cooldown" else (after[key] > now[key])
			value.add_theme_color_override("font_color", hud.STAT_UP_COLOR if better else hud.STAT_DOWN_COLOR)
		elif key not in now:
			value.text = "new: " + hud.format_stat(key, after[key])
			value.add_theme_color_override("font_color", hud.STAT_UP_COLOR)
		else:
			value.text = hud.format_stat(key, after[key])
		row.add_child(stat_name)
		row.add_child(value)
		stats.add_child(row)

	var spacer: Control = Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(spacer)

	var button: Button = Button.new()
	button.text = "Choose %s\n%dg" % [path.name, tower.get_upgrade_cost()]
	button.focus_mode = Control.FOCUS_NONE
	button.custom_minimum_size.y = 96
	button.pressed.connect(choose.bind(index))
	button.mouse_entered.connect(func() -> void: hovered_path = index)
	button.mouse_exited.connect(func() -> void: if hovered_path == index: hovered_path = -1)
	box.add_child(button)
	choose_buttons.append(button)
	return card
