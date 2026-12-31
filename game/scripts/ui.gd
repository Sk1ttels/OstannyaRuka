extends CanvasLayer
## Спільні шматки інтерфейсу: панелі, кнопки, написи, повідомлення

const AMBER := Color("ffc060")
const PAPER := Color("e9dfc6")
signal changed        # гравець змінив налаштування
var font: Font
var root: Control
var hud: Control
var msg: Label
var msg_t := 0.0
var panel: Control      # відкрите меню
var opts := {"vol": .8, "full": false, "pixel": false, "name": "", "face": "Лис", "foes": [], "talk": true, "fast": true, "odds": true, "room": "Червона", "peek": true, "mic": "key", "mic_dev": "Default", "mic_gain": 1.5, "mic_mask": false, "voice": 1.0, "mic_mood": true, "mic_bots": false}

func style(bg: String, border := "7a5a34", w := 3, pad := 18) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color(bg)
	s.border_color = Color(border)
	s.set_border_width_all(w)
	s.set_content_margin_all(pad)
	s.anti_aliasing = false
	return s
func lab(p: Node, s: String, size: int, c := PAPER, al := HORIZONTAL_ALIGNMENT_LEFT) -> Label:
	var l := Label.new()
	l.text = s
	l.add_theme_font_size_override("font_size", int(size * 1.22))
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, .8))
	l.add_theme_constant_override("shadow_offset_x", 2)
	l.add_theme_constant_override("shadow_offset_y", 2)
	l.horizontal_alignment = al
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	p.add_child(l)
	return l
func build() -> void:
	root = Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var th := Theme.new()
	th.default_font = font
	th.default_font_size = 36
	for q in [["normal", "20100bee", "7a5a34"], ["hover", "54240fee", "ffc060"], ["pressed", "7a3412ee", "ffc060"], ["focus", "00000000", "ffc060"], ["disabled", "140c0aee", "3a2a1a"]]: th.set_stylebox(q[0], "Button", style(q[1], q[2], 3, 14))
	th.set_color("font_color", "Button", PAPER)
	th.set_color("font_hover_color", "Button", AMBER)
	root.theme = th
	add_child(root)
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(hud)
	msg = lab(hud, "", 52, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	msg.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	msg.offset_top = 738
func say(s: String, t := 2.2, c := AMBER) -> void:
	msg.text = s
	msg.add_theme_color_override("font_color", c)
	msg_t = t
func _process(dt: float) -> void:
	msg_t -= dt
	msg.modulate.a = clampf(msg_t * 2, 0, 1)
func close() -> void:
	if panel: panel.queue_free()
	panel = null
func open(shade: float) -> VBoxContainer:
	close()
	var c := ColorRect.new()
	c.color = Color(.02, .01, .01, shade)
	c.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(c)
	panel = c
	var m := MarginContainer.new()
	m.set_anchors_preset(Control.PRESET_FULL_RECT)
	for k in ["left", "right"]: m.add_theme_constant_override("margin_" + k, 110)
	c.add_child(m)
	var v := VBoxContainer.new()
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	v.add_theme_constant_override("separation", 14)
	m.add_child(v)
	return v
func btn(p: Node, s: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = s
	b.pressed.connect(f)
	b.custom_minimum_size = Vector2(430, 0)
	b.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	p.add_child(b)
	return b
func slider(p: Node, s: String, k: String, a: float, b: float) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	p.add_child(h)
	lab(h, s, 28).custom_minimum_size.x = 230
	var l := HSlider.new()
	l.min_value = a
	l.max_value = b
	l.step = .05
	l.value = opts[k]
	l.custom_minimum_size = Vector2(300, 40)
	l.value_changed.connect(func(x):
		opts[k] = x
		changed.emit())
	h.add_child(l)
