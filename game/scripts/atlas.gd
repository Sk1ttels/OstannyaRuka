extends Control
## Малює всі карти столу одним аркушем: 13 рангів x 4 масті, п'ятий рядок — сорочка
const CAST = preload("res://scripts/cast.gd")
const SUITC := [Color("c01822"), Color("c01822"), Color("16141c"), Color("16141c")]
## фігури: валет, дама, король для чирви, бубни, трефи, піки
const COURT := {11: ["Лис", "Клоун", "Щур", "Ворона"], 12: ["Лялька", "Сова", "Кіт", "Черниця"], 13: ["Олень", "Свин", "Ведмідь", "Диявол"]}
const CELL := Vector2(116, 168)
var font: Font
var serif: Font = load("res://fonts/LiberationSerif-Bold.ttf")
var held := []      # портрети мають жити, поки малюється кадр
func _draw() -> void:
	for r in 13: for m in 4: face(Rect2(Vector2(r, m) * CELL, CELL), r + 2, m)
	back(Rect2(Vector2(0, 4) * CELL, CELL))
func back(b: Rect2) -> void:
	draw_rect(b, Color("e9dfc6"))
	draw_rect(b.grow(-6), Color("5a1210"))
	draw_rect(b.grow(-9), Color("c89a48"), false, 1.2)
	var c := b.get_center()
	for y in range(-6, 7): for x in range(-4, 5):
		var o := c + Vector2(x * 11.5 + (5.75 if y % 2 else 0.0), y * 11.2)
		if b.grow(-14).has_point(o): draw_colored_polygon(PackedVector2Array([o + Vector2(0, -4.6), o + Vector2(4.6, 0), o + Vector2(0, 4.6), o + Vector2(-4.6, 0)]), Color("8c2a1e"))
	draw_circle(c, 29, Color("5a1210"))
	draw_circle(c, 27, Color("c89a48"))
	draw_circle(c, 25, Color("20080a"))
	var eye := PackedVector2Array()
	for i in 33:
		var a := TAU * i / 32.0
		eye.append(c + Vector2(cos(a) * 20, sin(a) * 11 * absf(sin(a)) ** .35))
	draw_colored_polygon(eye, Color("e8b050"))
	draw_circle(c, 8, Color("7a1c12"))
	draw_circle(c, 4, Color("120406"))
func face(r: Rect2, n: int, s: int) -> void: # великий ранг у кутку: карту має бути видно з іншого краю столу
	var col: Color = SUITC[s]
	draw_rect(r, Color("f4eddc"))
	draw_rect(r.grow(-4.5), Color("c4b084"), false, 1.0)
	if n == 14: pip(r.position + Vector2(66, 112), s, 40, col)
	elif COURT.has(n):
		var who: Texture2D = load("res://chars/ico/%s.png" % CAST.ALL[COURT[n][s]].id)
		held.append(who)
		draw_rect(Rect2(r.position + Vector2(9, 86), Vector2(98, 73)), Color(col, .16))
		draw_texture_rect_region(who, Rect2(r.position + Vector2(9, 86), Vector2(98, 73)), Rect2(30, 72, 196, 146))
		draw_rect(Rect2(r.position + Vector2(9, 86), Vector2(98, 73)), Color(col, .7), false, 1.4)
		pip(r.position + Vector2(86, 40), s, 21, col)
	else: pip(r.position + Vector2(66, 118), s, 34, col)
	var t: String = str(n) if n < 11 else {11: "В", 12: "Д", 13: "К", 14: "Т"}[n]
	var k := Vector2(.8, 1) if n == 10 else Vector2.ONE # десятка вужча, щоб вміститись
	draw_set_transform(r.position + Vector2(9, 72 if n < 11 or n == 14 else 66), 0, k)
	draw_string(serif, Vector2.ZERO, t, HORIZONTAL_ALIGNMENT_LEFT, -1, 88 if n < 11 else 80 if n == 14 else 74, col)
	draw_set_transform(Vector2.ZERO)
func lobes(o: Vector2, k: float, f: float) -> PackedVector2Array: # серце, f = -1 догори дриґом
	var p := PackedVector2Array()
	for i in 48:
		var a := TAU * i / 48.0
		p.append(o + Vector2(16 * sin(a) ** 3, -f * (13 * cos(a) - 5 * cos(2 * a) - 2 * cos(3 * a) - cos(4 * a))) * k / 16.5)
	return p
func stem(o: Vector2, k: float, col: Color) -> void:
	var p := PackedVector2Array()
	for i in 9: p.append(o + Vector2(lerpf(.05, .42, (i / 8.0) ** 2.2), lerpf(.1, 1.0, i / 8.0)) * k)
	for i in range(8, -1, -1): p.append(o + Vector2(-lerpf(.05, .42, (i / 8.0) ** 2.2), lerpf(.1, 1.0, i / 8.0)) * k)
	draw_colored_polygon(p, col)
func pip(o: Vector2, m: int, k: float, col: Color) -> void:
	match m:
		0: draw_colored_polygon(lobes(o, k, 1), col)
		1:
			var p := PackedVector2Array()
			for q in 4: for i in 8: # ромб з увігнутими боками
				var a: Vector2 = [Vector2(0, -1), Vector2(.76, 0), Vector2(0, 1), Vector2(-.76, 0)][q]
				var b: Vector2 = [Vector2(.76, 0), Vector2(0, 1), Vector2(-.76, 0), Vector2(0, -1)][q]
				var t := i / 8.0
				p.append(o + a.lerp(b, t) * (1 - .22 * t * (1 - t) * 2) * k)
			draw_colored_polygon(p, col)
		2:
			for q in [Vector2(0, -.52), Vector2(-.5, .16), Vector2(.5, .16)]: draw_circle(o + q * k, k * .45, col)
			draw_circle(o, k * .25, col)
			stem(o, k, col)
		3:
			draw_colored_polygon(lobes(o + Vector2(0, -.1 * k), k * .98, -1), col)
			stem(o, k, col)
