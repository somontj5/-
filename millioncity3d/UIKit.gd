extends RefCounted
# Общий набор элементов интерфейса: кнопки со значками, карточки и окна.

const FONT = preload("res://fonts/RussoOne-Regular.ttf")

const INK = Color("#33254a")
const CREAM = Color("#fff6e4")
const SAND = Color("#f3e3c1")
const WHITE = Color("#ffffff")
const BLUE = Color("#3d8bff")
const GREEN = Color("#22b866")
const ORANGE = Color("#ff9418")
const RED = Color("#f54d62")
const PURPLE = Color("#8d5cf0")
const GOLD = Color("#ffc928")
const GREY = Color("#a39db0")

const TOKENS = ["car", "cat", "rocket", "crown"]
const TOKEN_NAMES = ["Машинка", "Котёнок", "Ракета", "Корона"]

static var _icons := {}

static func icon(name: String) -> Texture2D:
	if not _icons.has(name):
		_icons[name] = load("res://icons/" + name + ".svg")
	return _icons[name]

static func box(color: Color, radius := 18, border := 3, depth := 0, pad := 12) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(border)
	s.border_color = INK
	if depth > 0:
		s.border_width_bottom = border + depth
	s.set_content_margin_all(pad)
	return s

static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = FONT
	t.default_font_size = 22
	t.set_color("font_color", "Label", INK)
	t.set_stylebox("panel", "PanelContainer", box(CREAM, 24, 4, 4, 14))
	t.set_stylebox("normal", "LineEdit", box(WHITE, 16))
	t.set_stylebox("focus", "LineEdit", box(Color(0, 0, 0, 0), 16, 4))
	t.set_color("font_color", "LineEdit", INK)
	t.set_color("font_placeholder_color", "LineEdit", GREY)
	t.set_color("caret_color", "LineEdit", INK)
	var track := box(SAND, 10, 3, 0, 0)
	track.content_margin_top = 9
	track.content_margin_bottom = 9
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", box(BLUE, 10, 3, 0, 0))
	t.set_stylebox("grabber_area_highlight", "HSlider", box(BLUE, 10, 3, 0, 0))
	t.set_icon("grabber", "HSlider", icon("knob"))
	t.set_icon("grabber_highlight", "HSlider", icon("knob"))
	t.set_constant("separation", "HBoxContainer", 10)
	t.set_constant("separation", "VBoxContainer", 10)
	return t

static func hbox(parent: Node, gap := 10) -> HBoxContainer:
	var r := HBoxContainer.new()
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.add_theme_constant_override("separation", gap)
	parent.add_child(r)
	return r

static func vbox(parent: Node, gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", gap)
	parent.add_child(v)
	return v

static func label(parent: Node, value: String, size := 22, color := INK, centered := false) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	if centered:
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

static func picture(parent: Node, name: String, size := 32, color := INK) -> TextureRect:
	var r := TextureRect.new()
	r.texture = icon(name)
	r.modulate = color
	r.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	r.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	r.custom_minimum_size = Vector2(size, size)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r

# Цвета кнопки во всех состояниях.
static func paint(b: Button, color: Color, radius := 20, pad := 10) -> void:
	var down := box(color.darkened(0.18), radius, 3, 1, pad)
	b.add_theme_stylebox_override("normal", box(color, radius, 3, 5, pad))
	b.add_theme_stylebox_override("hover", box(color, radius, 3, 5, pad))
	b.add_theme_stylebox_override("pressed", down)
	b.add_theme_stylebox_override("hover_pressed", down)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", box(Color("#aca5b8"), radius, 3, 5, pad))
	var light := color.get_luminance() > 0.72
	var ink := INK if light else WHITE
	for key in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(key, ink)
	for key in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color"]:
		b.add_theme_color_override(key, ink)
	b.add_theme_color_override("font_disabled_color", Color("#eeeaf4"))
	b.add_theme_color_override("icon_disabled_color", Color("#eeeaf4"))
	b.add_theme_color_override("font_outline_color", INK)
	b.add_theme_constant_override("outline_size", 0 if light else 4)

# Широкая кнопка: значок слева, подпись справа.
static func button(parent: Node, glyph: String, title: String, color: Color, callback: Callable, width := 0, height := 76, font_size := 23) -> Button:
	var b := Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(width, height)
	b.mouse_filter = Control.MOUSE_FILTER_PASS if _scrolls(parent) else Control.MOUSE_FILTER_STOP
	b.add_theme_font_size_override("font_size", font_size)
	if glyph != "":
		b.icon = icon(glyph)
		b.add_theme_constant_override("icon_max_width", int(height * 0.42))
		b.add_theme_constant_override("h_separation", 12)
	paint(b, color)
	if callback.is_valid():
		b.pressed.connect(callback)
	parent.add_child(b)
	return b

# Квадратная кнопка: крупный значок, под ним короткая подпись.
static func tile(parent: Node, glyph: String, title: String, color: Color, callback: Callable, width := 96, height := 92, font_size := 17) -> Button:
	var b := button(parent, "", title, color, callback, width, height, font_size)
	b.icon = icon(glyph)
	b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.vertical_icon_alignment = VERTICAL_ALIGNMENT_TOP
	b.add_theme_constant_override("icon_max_width", int(height * (0.46 if title != "" else 0.6)))
	b.add_theme_constant_override("h_separation", 2)
	paint(b, color, 20, 7)
	return b

static func _scrolls(node: Node) -> bool:
	while node != null:
		if node is ScrollContainer:
			return true
		node = node.get_parent()
	return false

static func clear(parent: Node) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

static func card(parent: Node, color := WHITE, radius := 18, pad := 10, border := 3) -> PanelContainer:
	var p := PanelContainer.new()
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_theme_stylebox_override("panel", box(color, radius, border, 0, pad))
	parent.add_child(p)
	return p

# Плашка «значок + число».
static func chip(parent: Node, glyph: String, value: String, color := WHITE, tint := INK, size := 22) -> Label:
	var p := card(parent, color, 16, 8)
	var r := hbox(p, 8)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	picture(r, glyph, int(size * 1.25), tint)
	return label(r, value, size, INK if color.get_luminance() > 0.5 else WHITE)

# Карточка-показатель: значок, крупное значение и короткая подпись.
static func stat(parent: Node, glyph: String, value: String, caption: String, tint := INK, width := 150) -> void:
	var p := card(parent, WHITE, 18, 8)
	p.custom_minimum_size.x = width
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v := vbox(p, 0)
	var r := hbox(v, 8)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	picture(r, glyph, 30, tint)
	var big := label(r, value, 30)
	if value.length() > 8:
		big.add_theme_font_size_override("font_size", 22)
	label(v, caption, 16, Color("#7a7089"), true)

# Окно по центру с цветной шапкой и крестиком. Затемняет фон и ловит касания.
static func window(parent: Node, glyph: String, title: String, color: Color, width: int, on_close := Callable()) -> Dictionary:
	var shade := ColorRect.new()
	shade.color = Color(0.08, 0.06, 0.18, 0.55)
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	parent.add_child(shade)
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.add_child(center)
	var frame := PanelContainer.new()
	frame.custom_minimum_size.x = width
	frame.add_theme_stylebox_override("panel", box(CREAM, 28, 4, 5, 0))
	center.add_child(frame)
	var whole := vbox(frame, 0)
	var head := PanelContainer.new()
	var head_style := box(color, 24, 4, 0, 10)
	head_style.corner_radius_bottom_left = 0
	head_style.corner_radius_bottom_right = 0
	head_style.content_margin_left = 22
	head.add_theme_stylebox_override("panel", head_style)
	whole.add_child(head)
	var line := hbox(head, 14)
	var symbol := picture(line, glyph, 40, WHITE)
	var caption := label(line, title, 30, WHITE)
	caption.add_theme_color_override("font_outline_color", INK)
	caption.add_theme_constant_override("outline_size", 6)
	caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	caption.clip_text = true
	var tools := hbox(line, 10)
	if on_close.is_valid():
		tile(line, "close", "", RED, on_close, 66, 60)
	var margin := MarginContainer.new()
	for side in ["left", "right", "top"]:
		margin.add_theme_constant_override("margin_" + side, 18)
	margin.add_theme_constant_override("margin_bottom", 22)
	whole.add_child(margin)
	var body := vbox(margin, 12)
	shade.hide()
	return {"root": shade, "body": body, "title": caption, "icon": symbol, "head": head_style, "tools": tools}

# Полноэкранный слой с отступами под вырез камеры и скруглённые углы.
static func screen(layer: Node) -> Control:
	var c := Control.new()
	c.theme = theme()
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	layer.add_child(c)
	return c

static func fit_screen(c: Control) -> void:
	var viewport := c.get_viewport()
	var view := viewport.get_visible_rect().size
	var left := 14.0
	var right := 14.0
	if OS.has_feature("mobile"):
		var window_size := Vector2(DisplayServer.window_get_size())
		var safe := Rect2(DisplayServer.get_display_safe_area())
		if window_size.x > 0 and safe.size.x > 0:
			var k := view.x / window_size.x
			left = maxf(left, safe.position.x * k + 6.0)
			right = maxf(right, (window_size.x - safe.end.x) * k + 6.0)
	c.offset_left = left
	c.offset_right = -right
	c.offset_top = 10.0
	c.offset_bottom = -10.0

# Закрепляет элемент у края или угла родителя и растит его внутрь экрана.
static func pin(c: Control, x: float, y: float, dx := 0.0, dy := 0.0) -> void:
	c.anchor_left = x
	c.anchor_right = x
	c.anchor_top = y
	c.anchor_bottom = y
	c.offset_left = dx
	c.offset_right = dx
	c.offset_top = dy
	c.offset_bottom = dy
	c.grow_horizontal = Control.GROW_DIRECTION_END if x == 0.0 else (Control.GROW_DIRECTION_BEGIN if x == 1.0 else Control.GROW_DIRECTION_BOTH)
	c.grow_vertical = Control.GROW_DIRECTION_END if y == 0.0 else (Control.GROW_DIRECTION_BEGIN if y == 1.0 else Control.GROW_DIRECTION_BOTH)
