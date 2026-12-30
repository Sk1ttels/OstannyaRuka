extends Control
## Шпаргалка: усі комбінації від сильнішої до слабшої, з картами. Свою руку підсвічує, лише коли її видно
const H = preload("res://scripts/holdem.gd")
const AMBER := Color("ffc060")
const PAPER := Color("e9dfc6")
# [карти прикладу, скільки перших складають комбінацію, пояснення]
const SHOW := [
	["Ah Kh Qh Jh Th", 5, "від десятки до туза, одна масть"],
	["9s 8s 7s 6s 5s", 5, "п'ять поспіль, одна масть"],
	["Qh Qd Qc Qs 4d", 4, "чотири однакові"],
	["Kh Kd Kc 7s 7h", 5, "трійка й пара"],
	["Ad Jd 8d 6d 2d", 5, "п'ять однієї масті"],
	["9h 8c 7d 6s 5h", 5, "п'ять поспіль, масті різні"],
	["Jh Jd Jc 8s 3d", 3, "три однакові"],
	["Ts Td 4c 4h Kd", 4, "дві пари б'ють будь-яку одну"],
	["As Ad 9c 6h 3d", 2, "дві однакові; рівні пари розсудить решта карт"],
	["Ah Jc 8d 5s 2c", 1, "коли нічого не склалося"],
]
var r: Node
var font: Font
func _ready() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
static func code(t: String) -> int: return "23456789TJQKA".find(t[0]) * 4 + "hdcs".find(t[1])
func _process(_dt: float) -> void: if visible: queue_redraw()
func _draw() -> void:
	var o := Vector2(size.x / 2 - 440, 48)
	draw_rect(Rect2(o, Vector2(880, 636)), Color(.05, .025, .015, .96))
	draw_rect(Rect2(o, Vector2(880, 636)), Color("7a5a34"), false, 3)
	draw_string(font, o + Vector2(24, 42), "Що сильніше: згори донизу", HORIZONTAL_ALIGNMENT_LEFT, -1, 36, AMBER)
	var mine := -1
	var v: Dictionary = r.view
	if not v.is_empty() and r.open_hand() and v.ps[v.me].cards.size() == 2 and not v.ps[v.me].folded: mine = H.kind(H.eval(v.ps[v.me].cards + v.board))
	var tex: Texture2D = r.cards_tex
	var c := tex.get_size() / Vector2(13, 5)
	for i in SHOW.size():
		var p := o + Vector2(24, 60 + i * 56)
		var k := 9 - i
		if k == mine: draw_rect(Rect2(p - Vector2(12, 1), Vector2(856, 55)), Color(.45, .2, .06))
		var a: PackedStringArray = SHOW[i][0].split(" ")
		for j in 5:
			var x := code(a[j])
			draw_texture_rect_region(tex, Rect2(p + Vector2(j * 40, 1), Vector2(36, 52)), Rect2(Vector2(x / 4, x % 4) * c, c), Color.WHITE if j < SHOW[i][1] else Color(.4, .38, .36))
		draw_string(font, p + Vector2(222, 37), H.NAMES[k], HORIZONTAL_ALIGNMENT_LEFT, -1, 32, AMBER if k == mine else PAPER)
		draw_string(font, p + Vector2(420, 36), "у тебе зараз" if k == mine else SHOW[i][2], HORIZONTAL_ALIGNMENT_LEFT, -1, 25, AMBER if k == mine else Color(PAPER, .65))
