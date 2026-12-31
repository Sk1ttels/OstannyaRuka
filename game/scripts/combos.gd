extends Control
## Брошурка: усі комбінації від сильнішої до слабшої. Паперовий буклет, що лежить праворуч. Свою руку обводить, лише коли її видно
const H = preload("res://scripts/holdem.gd")
const INK := Color("2a1710")
const RED := Color("8e1a16")
# [карти прикладу, «--» = будь-яка карта; пояснення]
const SHOW := [
	["Ah Kh Qh Jh Th", "найстарший стрейт-флеш"],
	["9s 8s 7s 6s 5s", "п'ять поспіль однієї масті"],
	["Qh Qd Qc Qs --", "чотири однакові карти"],
	["Kh Kd Kc 7s 7h", "три однакові й пара"],
	["Ad Jd 8d 6d 2d", "п'ять карт однієї масті"],
	["6s 5h 4c 3d 2s", "п'ять поспіль; туз буває й за 1"],
	["Jh Jd Jc -- --", "три однакові карти"],
	["Ts Td 4c 4h --", "двічі по дві однакові"],
	["As Ad -- -- --", "дві однакові карти"],
	["Ah -- -- -- --", "коли нічого не склалося"],
]
const W := 600.0
const ROW := 65.0
const CARD := Vector2(42, 60)
var r: Node
var font: Font
var slide := 0.0
var spots := []            # плями й згини, завжди ті самі
func _ready() -> void:
	visible = false
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	visibility_changed.connect(func():
		slide = 0.0
		if visible: r.m.sfx("card", .7))
	var g := RandomNumberGenerator.new()
	g.seed = 8
	for i in 26: spots.append([Vector2(g.randf() * W, g.randf() * 770), g.randf_range(3, 34), g.randf_range(.02, .07)])
static func code(t: String) -> int: return "23456789TJQKA".find(t[0]) * 4 + "hdcs".find(t[1])
func _process(dt: float) -> void:
	if not visible: return
	slide = minf(1, slide + dt * 5)
	queue_redraw()
func word(p: Vector2, s: String, n: int, c: Color) -> void: draw_string(font, p, s, HORIZONTAL_ALIGNMENT_LEFT, -1, n, c)
func _draw() -> void:
	var k := 1 - pow(1 - slide, 3)
	draw_set_transform(Vector2(size.x - 22 - W * k + (1 - k) * 60, 14), .012 + (1 - k) * .12)
	draw_rect(Rect2(8, 10, W, 768), Color(0, 0, 0, .45)) # тінь
	draw_rect(Rect2(0, 0, W, 768), Color("cdb78c"))
	for q in spots: draw_circle(Vector2(clampf(q[0].x, q[1], W - q[1]), clampf(q[0].y, q[1], 768 - q[1])), q[1], Color(.35, .2, .08, q[2]))
	for y in [256, 512]: # згини
		draw_line(Vector2(0, y), Vector2(W, y), Color(.3, .18, .08, .28), 2)
		draw_line(Vector2(0, y + 2), Vector2(W, y + 2), Color(1, .95, .8, .3), 2)
	draw_rect(Rect2(8, 8, W - 16, 752), Color(INK, .7), false, 2)
	draw_rect(Rect2(13, 13, W - 26, 742), Color(INK, .35), false, 1)
	word(Vector2(66, 56), "КОМБІНАЦІЇ", 46, RED)
	word(Vector2(300, 53), "пам'ятка гравцеві", 25, Color(INK, .75))
	# стрілка сили
	draw_line(Vector2(38, 738), Vector2(38, 96), RED, 5)
	draw_colored_polygon(PackedVector2Array([Vector2(38, 72), Vector2(25, 104), Vector2(51, 104)]), RED)
	draw_rect(Rect2(26, 382, 24, 74), Color("cdb78c"))
	var base := Transform2D(.012 + (1 - k) * .12, Vector2(size.x - 22 - W * k + (1 - k) * 60, 14))
	draw_set_transform_matrix(base * Transform2D(-PI / 2, Vector2(46, 448)))
	word(Vector2.ZERO, "СИЛА", 27, RED)
	draw_set_transform_matrix(base)
	var mine := -1
	var v: Dictionary = r.view
	if not v.is_empty() and r.open_hand() and v.ps[v.me].cards.size() == 2 and not v.ps[v.me].folded: mine = H.kind(H.eval(v.ps[v.me].cards + v.board))
	var tex: Texture2D = r.cards_tex
	var c := tex.get_size() / Vector2(13, 5)
	for i in SHOW.size():
		var p := Vector2(66, 74 + i * ROW)
		var on := 9 - i == mine
		if on: draw_rect(Rect2(p - Vector2(6, 1), Vector2(524, ROW - 1)), Color(.75, .3, .08, .32))
		var a: PackedStringArray = SHOW[i][0].split(" ")
		for j in 5:
			var b := Rect2(p + Vector2(j * 46, 2), CARD)
			if a[j] == "--":
				draw_rect(b, Color(1, .95, .8, .22))
				draw_rect(b, Color(INK, .35), false, 1.5)
				continue
			var x := code(a[j])
			draw_texture_rect_region(tex, b, Rect2(Vector2(x / 4, x % 4) * c, c))
			draw_rect(b, Color(INK, .6), false, 1.5)
		word(p + Vector2(242, 30), H.NAMES[9 - i], 33, RED if on else INK)
		word(p + Vector2(242, 53), "це в тебе зараз" if on else SHOW[i][1], 21, RED if on else Color(INK, .8))
		if on: draw_rect(Rect2(p - Vector2(6, 1), Vector2(524, ROW - 1)), RED, false, 3)
	draw_set_transform_matrix(Transform2D.IDENTITY)
