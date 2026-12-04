extends Control
## The research screen: one column per GameC.research_columns() entry, rows lined up across the
## screen, built from the research data (data/research/*.tres). Lines show what each upgrade needs.
## Click an upgrade to see it in the details panel, then Buy. Reset research refunds everything.

const MARGIN_X: float = 48
const COLUMN_GAP: float = 16
const GRID_TOP: float = 140
const HEADER_HEIGHT: float = 52
const ROW_HEIGHT: float = 128
const NODE_HEIGHT: float = 92
const LANE_GAP: float = 8
const NODE_FONT_SIZE: int = 18 # The pixel font's native size, so small text stays crisp

const GOLD: Color = Color("#f2cf5b")
const TEXT: Color = Color("#f2ead7")
const MUTED: Color = Color("#a9a6ba")
const LOCKED_TEXT: Color = Color("#6d6c80")
const NUMBERS: Color = Color("#8fd46a") # the upgrade's numbers in the details panel
const PANEL_BG: Color = Color("#1b1a26")
const RP_COLOR: Color = Color("#7ec0f8")
const WARN: Color = Color("#e5896a")

## Draws the lines between upgrades, under the buttons.
class Links extends Control:
	var segments: Array = [] # [from: Vector2, to: Vector2, color: Color]

	func _draw() -> void:
		for seg: Array in segments:
			var from: Vector2 = seg[0]
			var to: Vector2 = seg[1]
			var mid_y: float = (from.y + to.y) / 2
			draw_line(from, Vector2(from.x, mid_y), seg[2], 3)
			draw_line(Vector2(from.x, mid_y), Vector2(to.x, mid_y), seg[2], 3)
			draw_line(Vector2(to.x, mid_y), to, seg[2], 3)

var buttons: Dictionary = {} # ResearchNode id -> Button
var column_of: Dictionary = {} # ResearchNode id -> ResearchColumn
var selected: StringName = &""

var links: Links
var rp_label: Label
var detail_title: Label
var detail_meta: Label
var detail_desc: Label
var detail_numbers: Label ## What the upgrade does now and next, with every level's number
var detail_msg: Label
var buy_button: Button
var reset_button: Button

func _ready() -> void:
	_build_header()
	links = Links.new()
	links.mouse_filter = Control.MOUSE_FILTER_IGNORE
	links.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(links)
	_build_columns()
	_build_details()
	refresh()

## ---------------------------------
## ---------- LAYOUT ----------
## ---------------------------------

func _label(text: String, pos: Vector2, size: Vector2, font_size: int, color: Color, align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.position = pos
	label.size = size
	label.horizontal_alignment = align
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(label)
	return label

func _build_header() -> void:
	_label("Research", Vector2(0, 28), Vector2(1920, 90), 72, GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	rp_label = _label("", Vector2(1320, 50), Vector2(552, 50), 36, RP_COLOR, HORIZONTAL_ALIGNMENT_RIGHT)

func column_width() -> float:
	var count: int = GameC.research_columns().size()
	return (1920 - 2 * MARGIN_X - (count - 1) * COLUMN_GAP) / count

func _build_columns() -> void:
	var width: float = column_width()
	for i in GameC.research_columns().size():
		var column: ResearchColumn = GameC.research_columns()[i]
		var x: float = MARGIN_X + i * (width + COLUMN_GAP)
		_label(column.label, Vector2(x, GRID_TOP), Vector2(width, 44), 36, column.color, HORIZONTAL_ALIGNMENT_CENTER)
		var underline: ColorRect = ColorRect.new()
		underline.color = column.color
		underline.position = Vector2(x + 8, GRID_TOP + 46)
		underline.size = Vector2(width - 16, 3)
		add_child(underline)
		for node in column.nodes:
			column_of[node.id] = column
			var lane_width: float = (width - (node.lanes - 1) * LANE_GAP) / node.lanes
			var button: Button = Button.new()
			button.name = "Research_%s" % node.id
			button.position = Vector2(x + node.lane * (lane_width + LANE_GAP), row_top(node.row))
			button.size = Vector2(lane_width, NODE_HEIGHT)
			button.focus_mode = Control.FOCUS_NONE
			button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			button.add_theme_font_size_override("font_size", NODE_FONT_SIZE)
			button.pressed.connect(select.bind(node.id))
			add_child(button)
			buttons[node.id] = button

func row_top(row: int) -> float:
	return GRID_TOP + HEADER_HEIGHT + 24 + (row - 1) * ROW_HEIGHT

func _build_details() -> void:
	var panel: Panel = Panel.new()
	panel.position = Vector2(360, 716)
	panel.size = Vector2(1080, 344) # Clear of the Back and Reset buttons below
	add_child(panel)
	detail_title = _label("", Vector2(392, 730), Vector2(770, 44), 36, GOLD)
	detail_meta = _label("", Vector2(392, 774), Vector2(770, 30), NODE_FONT_SIZE, MUTED)
	detail_desc = _label("", Vector2(392, 806), Vector2(770, 88), 36, TEXT)
	detail_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	detail_desc.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail_numbers = _label("", Vector2(392, 904), Vector2(770, 96), 36, NUMBERS)
	detail_numbers.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	detail_msg = _label("", Vector2(392, 1010), Vector2(770, 30), NODE_FONT_SIZE, WARN)
	buy_button = Button.new()
	buy_button.position = Vector2(1188, 828)
	buy_button.size = Vector2(232, 120)
	buy_button.focus_mode = Control.FOCUS_NONE
	buy_button.pressed.connect(buy_selected)
	add_child(buy_button)

	var back: Button = Button.new()
	back.text = "Back"
	back.position = Vector2(MARGIN_X, 980)
	back.size = Vector2(260, 80)
	back.focus_mode = Control.FOCUS_NONE
	back.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://ui/scenes/menu_command_center.tscn"))
	add_child(back)

	reset_button = Button.new()
	reset_button.position = Vector2(1920 - MARGIN_X - 420, 980)
	reset_button.size = Vector2(420, 80)
	reset_button.focus_mode = Control.FOCUS_NONE
	reset_button.tooltip_text = "Refunds every research point spent, so you can try a different build."
	reset_button.pressed.connect(func() -> void:
		GameState.reset_research()
		detail_msg.text = ""
		refresh())
	add_child(reset_button)

## ---------------------------------
## ---------- STATE ----------
## ---------------------------------

func select(id: StringName) -> void:
	selected = id
	detail_msg.text = ""
	refresh()

func buy_selected() -> void:
	if selected == &"":
		return
	var blocker: String = GameState.research_blocker(selected)
	if blocker != "":
		detail_msg.text = blocker
		return
	GameState.buy_research(selected)
	detail_msg.text = ""
	refresh()

## "owned" (fully bought), "partial" (some levels), "available", or "locked" (needs another
## upgrade first).
func node_state(node: ResearchNode) -> String:
	var lvl: int = GameState.research_level(node.id)
	if lvl >= node.max_level():
		return "owned"
	for need in node.requires:
		if not GameState.owns_research(need):
			return "locked"
	return "partial" if lvl > 0 else "available"

func status_text(node: ResearchNode, state: String) -> String:
	var lvl: int = GameState.research_level(node.id)
	var levels: String = "%d/%d" % [lvl, node.max_level()] if node.max_level() > 1 else ""
	if node.starts_owned():
		return "Start"
	if state == "owned":
		return levels if levels != "" else "Owned"
	var cost: String = "%d RP" % node.cost_at(lvl)
	return "%s  %s" % [levels, cost] if levels != "" else cost

func refresh() -> void:
	rp_label.text = "Research points: %d" % GameState.rp
	var spent: int = GameState.research_spent()
	reset_button.text = "Reset (+%d RP)" % spent if spent > 0 else "Reset research"
	reset_button.disabled = spent == 0
	links.segments.clear()
	for id: StringName in buttons:
		var node: ResearchNode = GameC.research_node(id)
		var column: ResearchColumn = column_of[id]
		var state: String = node_state(node)
		_style(buttons[id], node, column.color, state, id == selected)
		buttons[id].text = "%s\n%s" % [node.label, status_text(node, state)]
		var effect: String = node.effect_text(GameState.research_level(id))
		buttons[id].tooltip_text = node.description + ("\n" + effect if effect != "" else "")
		for need in node.requires:
			# Links only within a column; a need in another column (e.g. Zap needs Fireball) shows
			# as the locked look and the "needs ..." line instead.
			if buttons.has(need) and column_of[need] == column:
				var from: Button = buttons[need]
				var to: Button = buttons[id]
				var owned: bool = GameState.owns_research(need)
				links.segments.append([from.position + Vector2(from.size.x / 2, from.size.y),
					to.position + Vector2(to.size.x / 2, 0), Color(column.color, 0.9 if owned else 0.3)])
	links.queue_redraw()
	_refresh_details()

func _style(button: Button, node: ResearchNode, color: Color, state: String, is_selected: bool) -> void:
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = PANEL_BG
	box.set_border_width_all(3)
	box.set_content_margin_all(6)
	var text_color: Color = TEXT
	match state:
		"owned":
			box.bg_color = PANEL_BG.lerp(color, 0.32)
			box.border_color = color
			text_color = color.lightened(0.35)
		"partial":
			box.bg_color = PANEL_BG.lerp(color, 0.16)
			box.border_color = color
		"available":
			box.border_color = color
		_:
			box.border_color = Color(color, 0.3)
			text_color = LOCKED_TEXT
	if node.capstone and state != "locked":
		box.border_color = GOLD
	if is_selected:
		box.set_border_width_all(5)
		box.border_color = GOLD
	var hover: StyleBoxFlat = box.duplicate()
	hover.bg_color = box.bg_color.lightened(0.08)
	for style_name in ["normal", "pressed", "disabled", "focus"]:
		button.add_theme_stylebox_override(style_name, box)
	button.add_theme_stylebox_override("hover", hover)
	for color_name in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(color_name, text_color)

func _refresh_details() -> void:
	if selected == &"":
		detail_title.text = "Pick an upgrade"
		detail_meta.text = "Earn RP by clearing a wave for the first time (%d RP each) and by winning a level the first time." % GameC.RP_PER_NEW_WAVE
		detail_desc.text = ""
		detail_numbers.text = ""
		buy_button.text = "Buy"
		buy_button.disabled = true
		return
	var node: ResearchNode = GameC.research_node(selected)
	var column: ResearchColumn = column_of[selected]
	var lvl: int = GameState.research_level(selected)
	var parts: PackedStringArray = [column.label]
	if node.lanes > 1 and node.lanes == column.lane_names.size():
		parts.append(column.lane_names[node.lane])
	if node.max_level() > 1:
		parts.append("level %d of %d" % [lvl, node.max_level()])
	if node.requires.size() > 0:
		parts.append("needs " + ", ".join(node.requires.map(func(r: StringName) -> String: return GameC.research_node(r).label)))
	detail_title.text = node.label
	detail_meta.text = "  -  ".join(parts)
	detail_desc.text = node.description
	detail_numbers.text = node.effect_text(lvl)
	var done: bool = lvl >= node.max_level()
	buy_button.text = ("Owned" if not node.starts_owned() else "Start") if done else "Buy\n%d RP" % node.cost_at(lvl)
	buy_button.disabled = done
