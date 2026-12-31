extends Control
## Імена, фішки, ставки й банк поверх столу
const D = preload("res://scripts/data.gd")
const H = preload("res://scripts/holdem.gd")
const AMBER := Color("ffc060")
const PAPER := Color("e9dfc6")
var r: Node
var font: Font
func _process(_dt: float) -> void: queue_redraw()
func at(p: Vector3) -> Vector2: return r.m.cam.unproject_position(p) * r.m.box.size / Vector2(r.m.view.size)
func line(p: Vector2, s: String, size: int, c: Color) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	draw_string(font, p + Vector2(-w / 2 + 2, 2), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, Color(0, 0, 0, .9))
	draw_string(font, p + Vector2(-w / 2, 0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, size, c)
func tag(p: Vector2, s: String) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	draw_rect(Rect2(p + Vector2(-w / 2 - 8, -25), Vector2(w + 16, 33)), Color(.05, .03, .02, .8))
	line(p, s, 30, AMBER)
func bubble(p: Vector2, s: String, a: float) -> void:
	var w := font.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 28
	p.x = clampf(p.x, w / 2 + 10, size.x - w / 2 - 10)
	draw_rect(Rect2(p.x - w / 2, p.y - 27, w, 40), Color(PAPER, .94 * a))
	draw_rect(Rect2(p.x - w / 2, p.y - 27, w, 40), Color(.35, .2, .1, a), false, 3)
	draw_string(font, p + Vector2(14 - w / 2, 3), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, Color(.14, .06, .04, a))
func draw_mic(p: Vector2, loud: float, c: Color) -> void:
	if loud > 0: draw_circle(p, 13 + loud * 11, Color(AMBER, .28))
	draw_line(p + Vector2(0, -7), p + Vector2(0, 1), c, 8)
	draw_arc(p + Vector2(0, 0), 8, 0, PI, 10, c, 2)
	draw_line(p + Vector2(0, 8), p + Vector2(0, 13), c, 2)
	draw_line(p + Vector2(-5, 13), p + Vector2(5, 13), c, 2)
func _draw() -> void:
	var v: Dictionary = r.view
	if v.is_empty() or r.tab.seats.size() != v.ps.size(): return
	var n: int = v.ps.size()
	var hint := []
	for i in n:
		var p: Dictionary = v.ps[i]
		if p.out: continue
		var on: bool = v.turn == i
		if i != v.me:
			var a := at(r.tab.head_pos(i))
			a.y = maxf(a.y, 78)
			a.x = clampf(a.x, 101, size.x - 101)
			var c := AMBER if on else Color(PAPER, .45) if p.folded else PAPER
			var w := 190.0
			draw_rect(Rect2(a.x - w / 2, a.y - 66, w, 70), Color(.05, .03, .02, .72))
			var last: String = p.last
			if p.cards.size() and p.cards[0] >= 0 and not p.folded and v.board.size() >= 3: last = H.full(p.cards + v.board)
			var fs := 30 if font.get_string_size(last, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x < w else 24
			var lw := maxf(w, font.get_string_size(last, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 14)
			var lx := clampf(a.x, lw / 2 + 6, size.x - lw / 2 - 6)
			if last != "": draw_rect(Rect2(lx - lw / 2, a.y + 4, lw, 33), Color(.05, .03, .02, .72))
			if on: draw_rect(Rect2(a.x - w / 2, a.y - 66, w, 70), AMBER, false, 3)
			line(a + Vector2(0, -36), p.name, 32, c)
			line(a + Vector2(0, -5), D.num(p.chips), 32, Color("8fe0a0") if not p.folded else Color(PAPER, .4))
			if last != "": line(Vector2(lx, a.y + 28), last, fs, Color("ff7a5a") if last in ["рейз", "олл-ін", "ставка"] else c)
			if r.chance.has(i): # усі карти відкрито
				var y := 37 if last != "" else 4
				draw_rect(Rect2(a.x - w / 2, a.y + y, w, 36), Color(.05, .03, .02, .85))
				draw_rect(Rect2(a.x - w / 2, a.y + y + 30, w * r.chance[i], 6), AMBER)
				line(a + Vector2(0, y + 24), "%d%%" % roundi(r.chance[i] * 100), 30, AMBER)
			if p.mask in r.m.stats.notes and Rect2(a.x - w / 2, a.y - 66, w, 103).has_point(r.m.mpos): hint = [a + Vector2(0, 66), "Коли блефує, " + r.L.TIC[r.L.TELL[p.mask]]]
			if on and r.limit > 0: draw_rect(Rect2(a.x - w / 2, a.y + 4, w * clampf(r.clock / r.limit, 0, 1), 5), AMBER)
		if p.bet > 0: tag(at(r.tab.to_global(r.tab.on_table(i, n, .66 if i != v.me else .72, .22 if i != v.me else -.48))) + Vector2(0, 44), D.num(p.bet))
	if v.bank > 0: tag(at(r.tab.to_global(Vector3(-.03, .78, .17))) + Vector2(-110, 8), "Банк %s" % D.num(v.bank))
	if r.toast.size(): # досягнення показуємо по одному
		var q: Array = r.toast[0]
		var now := Time.get_ticks_msec() / 1000.0
		if q[2] == 0.0: q[2] = now + 4.0
		if now > q[2]: r.toast.pop_front()
		var a := clampf((q[2] - now) * 3, 0, 1) * clampf((now - q[2] + 4) * 4, 0, 1)
		var w := maxf(font.get_string_size(q[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 28).x, font.get_string_size(q[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 38).x) + 40
		var b := Rect2(size.x / 2 - w / 2, 158, w, 92)
		draw_rect(b, Color(.2, .09, .04, .95 * a))
		draw_rect(b, Color(AMBER, a), false, 3)
		draw_string(font, b.position + Vector2(0, 40), q[0], HORIZONTAL_ALIGNMENT_CENTER, w, 38, Color(AMBER, a))
		draw_string(font, b.position + Vector2(0, 76), q[1], HORIZONTAL_ALIGNMENT_CENTER, w, 28, Color(PAPER, a))
	for i in r.said: # репліки
		if v.ps[i].out and i == v.me: continue
		var s: Array = r.said[i]
		var left: float = s[1] - Time.get_ticks_msec() / 1000.0
		if left > 0: bubble(Vector2(300, size.y - (290 if r.online or r.voice.alone() else 205)) if i == v.me else at(r.tab.head_pos(i)).max(Vector2(0, 78)) + Vector2(0, 66), s[0], clampf(left * 3, 0, 1))
	for i in n: if i != v.me and r.voice.feels(i) != "" and (not r.said.has(i) or r.said[i][1] < Time.get_ticks_msec() / 1000.0): line(at(r.tab.head_pos(i)).max(Vector2(110, 78)).min(Vector2(size.x - 110, size.y)) + Vector2(0, 66), r.voice.Mood.NAMES[r.voice.feels(i)], 28, AMBER)
	if r.online or r.voice.alone(): # мікрофон: мій стан і хто зараз говорить
		var vo: Node = r.voice
		var mode: String = r.m.ui.opts.mic
		var s: String = "Мікрофон вимкнено" if mode == "off" else "Немає доступу до мікрофона" if vo.broken else ("Ти: " + vo.Mood.NAMES[vo.feels(v.me)] if vo.feels(v.me) != "" else "Тебе чути") if vo.sending else "Тримай B, щоб говорити" if mode == "key" else "Мікрофон увімкнено"
		draw_mic(Vector2(178, size.y - 246), vo.level if vo.sending else 0.0, AMBER if vo.sending else Color(PAPER, .5))
		draw_string(font, Vector2(200, size.y - 238), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 26, AMBER if vo.sending else Color(PAPER, .6))
		for i in n: if i != v.me and vo.talks(i) > 0:
			var p := at(r.tab.head_pos(i))
			draw_mic(Vector2(clampf(p.x, 101, size.x - 101) - 78, maxf(p.y, 78) - 40), vo.talks(i), AMBER)
	if r.why != "": # чому виграв саме він
		var w := font.get_string_size(r.why, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x + 36
		var x := maxf(size.x / 2, 450 + w / 2) # ліворуч підпис своєї руки
		draw_rect(Rect2(x - w / 2, size.y - 78, w, 46), Color(.08, .04, .02, .92))
		draw_rect(Rect2(x - w / 2, size.y - 78, w, 46), AMBER, false, 2)
		line(Vector2(x, size.y - 46), r.why, 30, PAPER)
	if hint.size(): bubble(hint[0], hint[1], 1)
	var q: Dictionary = v.ps[v.me]
	draw_texture_rect(r.icon(q.mask), Rect2(36, size.y - 268, 112, 112), false, Color(1, 1, 1, .4 if q.folded or q.out else 1.0))
	line(Vector2(210, size.y - 122), "Роздача %d · блайнди %d/%d" % [v.hand, v.sb, v.bb], 30, Color(PAPER, .75))
	if q.out: line(Vector2(size.x / 2, size.y - 40), "Ти за бортом. Дивись, хто лишиться", 38, Color("ff7a5a"))
	else:
		line(Vector2(130, size.y - 70), "У тебе %s" % D.num(q.chips), 44, Color("8fe0a0"))
		if q.cards.size() and not q.folded and not r.open_hand():
			line(Vector2(130, size.y - 28), "Карти закрито", 34, Color(PAPER, .6))
			if not r.looked: tag(at(r.tab.own_spot()) + Vector2(0, 118), "Тримай праву кнопку або V, щоб глянути")
		elif q.cards.size():
			var me_s: String = "Пас" if q.folded else H.full(q.cards + v.board) + r.odds_text()
			line(Vector2(maxf(130, 24 + font.get_string_size(me_s, HORIZONTAL_ALIGNMENT_LEFT, -1, 34).x / 2), size.y - 28), me_s, 34, AMBER)
		if v.turn == v.me and r.limit > 0: draw_rect(Rect2(size.x / 2 - 300, size.y - 8, 600 * clampf(r.clock / r.limit, 0, 1), 6), AMBER)
