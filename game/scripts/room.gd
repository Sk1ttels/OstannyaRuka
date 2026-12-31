extends Node
## Покер за столом: меню, мережа, хід гри. Господар столу веде гру, решті шле лише те, що їм можна бачити.

const H = preload("res://scripts/holdem.gd")
const L = preload("res://scripts/lines.gd")
const F = preload("res://scripts/feats.gd")
const CAST = preload("res://scripts/cast.gd")
const D = preload("res://scripts/data.gd")
const Studio = preload("res://scripts/studio.gd")
const Table = preload("res://scripts/table.gd")
const PORT := 47777
const FIND := 47778
const VER := "5"
const MAXP := 6
const AMBER := Color("ffc060")
const SKILLS := ["Новачки", "Звичайні", "Хитрі"]
var m: Node
var tab: Node3D
var over: Control
var bar: HBoxContainer
var b_fold: Button
var b_call: Button
var b_raise: Button
var amount: HSlider
var amount_box: VBoxContainer
var amount_t: Label
var g: RefCounted       # рушій: є лише в господаря
var view := {}
var list := []          # хто сидить: [{name, mask, bot, peer}]
var state := "off"      # off, lobby, host, client, play, over
var bots := 3
var skill := 1
var online := false
var pending := []
var limit := 0.0
var clock := 0.0
var gen := 0
var think := 1.0        # тести прискорюють ботів
var finder: PacketPeerUDP
var caster: PacketPeerUDP
var cast_t := 0.0
var found := {}         # адреса -> ім'я
var note := ""
var upnp_th: Thread
var upnp_ip := ""
var info: Label
var idle := false      # за столом сидить декорація меню
var fade: Tween
var cards_tex: Texture2D
var feats := F.new()
var fresh := []        # здобуте за цим столом, для фінального екрана
var toast := []        # [назва, за що, до якої секунди]
const KEEP := "user://table.cfg"
var keep := KEEP       # тести пишуть в окремий файл
var odds := -1
var odds_key := []
var said := {}         # місце -> [репліка, до якої секунди]
var quick: VBoxContainer
var bluffs := []       # чию звичку під час блефу бачили в цій роздачі
var chance := {}       # місце -> шанс, коли карти відкрито до кінця роздачі
var chance_key := []
var heart := false     # олл-ін: чекаємо останніх карт
var heart_t := 0.0
var tense := 0.0       # 0..1, плавно: камера й музика
var looked := false    # чи дивився свої карти в цій роздачі
var grab := false      # лівою кнопкою взято карти
var why := ""          # чому виграла саме ця рука
var combos: Control    # шпаргалка з комбінаціями
var voice: Node
var hush := {}         # місце -> коли знову можна говорити

func setup() -> void:
	m.add_child(self)
	var v := SubViewport.new()
	v.size = Vector2i(116 * 13, 168 * 5) * 3
	v.msaa_2d = Viewport.MSAA_8X
	v.disable_3d = true
	v.render_target_update_mode = SubViewport.UPDATE_ONCE
	add_child(v)
	var a: Control = load("res://scripts/atlas.gd").new()
	a.font = m.font
	a.scale = Vector2(3, 3)
	v.add_child(a)
	if DisplayServer.get_name() != "headless": await RenderingServer.frame_post_draw # перетворити на звичайну текстуру з мипами: дальні карти не рябітимуть
	var im := v.get_texture().get_image() if DisplayServer.get_name() != "headless" else Image.create(64, 64, false, Image.FORMAT_RGBA8)
	im.generate_mipmaps()
	cards_tex = ImageTexture.create_from_image(im)
	feats.st = m.stats
	v.queue_free()
	make_room()
	over = load("res://scripts/overlay.gd").new()
	over.r = self
	over.font = m.font
	over.set_anchors_preset(Control.PRESET_FULL_RECT)
	over.mouse_filter = Control.MOUSE_FILTER_IGNORE
	over.visible = false
	m.ui.root.add_child(over)
	build_bar()
	voice = load("res://scripts/voice.gd").new()
	voice.name = "Voice" # однакове ім'я в усіх, як і в Room
	voice.r = self
	voice.fake = not m.saving
	add_child(voice)
	multiplayer.peer_disconnected.connect(on_left)
	multiplayer.connected_to_server.connect(func(): hello.rpc_id(1, my_name(), VER, my_face()))
	multiplayer.connection_failed.connect(func(): lost("Не вдалося з'єднатися. Перевір адресу й чи відкритий стіл."))
	multiplayer.server_disconnected.connect(func(): lost("Господар закрив стіл."))

func make_room() -> void: ## збудувати обрану кімнату; стара зникає
	if tab: tab.free()
	tab = Table.new()
	tab.font = m.font
	tab.atlas = cards_tex
	if Table.ROOMS.has(m.ui.opts.room): tab.th = Table.ROOMS[m.ui.opts.room]
	m.view.add_child(tab)
	tab.build()
	idle = false
func next_room() -> void:
	var a := Table.ROOMS.keys()
	m.ui.opts.room = a[(a.find(m.ui.opts.room) + 1) % a.size()]
	m.conf(true)
	make_room()
	lobby()
func trophies() -> void:
	var v: VBoxContainer = m.ui.open(.86)
	var s: Dictionary = m.stats
	m.ui.lab(v, "ДОСЯГНЕННЯ  %d / %d" % [s.done.size(), F.ALL.size()], 56, AMBER)
	m.ui.lab(v, "Роздач: %s.  Виграно: %s.  Столів: %d, з них виграно %d.\nНайбільший банк: %s.  Найкраща рука: %s." % [D.num(s.hands), D.num(s.won), s.games, s.wins, D.num(s.pot), H.NAMES[s.best].to_lower() if s.best > 0 else "ще попереду"], 28)
	var gr := GridContainer.new()
	gr.columns = 3
	for k in ["h_separation", "v_separation"]: gr.add_theme_constant_override(k, 9)
	v.add_child(gr)
	for k in F.ALL:
		var on: bool = k in s.done
		var c := PanelContainer.new()
		c.custom_minimum_size = Vector2(440, 86)
		c.add_theme_stylebox_override("panel", m.ui.style("4a2410ee" if on else "140c0aee", "ffc060" if on else "3a2a1a", 3, 7))
		gr.add_child(c)
		var b := VBoxContainer.new()
		b.add_theme_constant_override("separation", -4)
		c.add_child(b)
		m.ui.lab(b, F.ALL[k][0], 28, AMBER if on else Color("8a7a62"))
		var w: Label = m.ui.lab(b, F.ALL[k][1], 20, m.ui.PAPER if on else Color("8a7a62"))
		w.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.ui.btn(v, "Назад", func(): lobby())
func build_bar() -> void:
	bar = HBoxContainer.new()
	bar.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	bar.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	bar.grow_vertical = Control.GROW_DIRECTION_BEGIN
	bar.offset_right = -24
	bar.offset_bottom = -20
	bar.add_theme_constant_override("separation", 12)
	bar.alignment = BoxContainer.ALIGNMENT_END
	bar.visible = false
	over.add_child(bar)
	b_fold = small(bar, "Пас [F]", func(): press("fold"), 150)
	b_call = small(bar, "Чек [C]", func(): press("call"), 210)
	amount_box = VBoxContainer.new()
	amount_box.alignment = BoxContainer.ALIGNMENT_END
	bar.add_child(amount_box)
	var h := HBoxContainer.new()
	amount_box.add_child(h)
	for q in [["Мін", 0.0], ["½ банку", .5], ["Банк", 1.0], ["Усе", 9.0]]: small(h, q[0], func(): preset(q[1]), 88, 27)
	amount = HSlider.new()
	amount.custom_minimum_size = Vector2(390, 30)
	amount.focus_mode = Control.FOCUS_NONE
	amount.step = 5
	amount.value_changed.connect(func(_x): raise_text())
	amount_box.add_child(amount)
	b_raise = small(bar, "Рейз [R]", func(): press("raise"), 250)
	build_quick()
	combos = load("res://scripts/combos.gd").new()
	combos.r = self
	combos.font = m.font
	over.add_child(combos)
	var b := small(over, "Брошурка [Tab]", func(): combos.visible = not combos.visible, 220, 26)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	b.position += Vector2(340, -170)
func build_quick() -> void: # швидкі фрази над портретом
	var b := small(over, "Сказати [T]", func(): quick.visible = not quick.visible, 170, 26)
	b.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	b.position += Vector2(160, -170)
	quick = VBoxContainer.new()
	quick.visible = false
	quick.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	quick.grow_vertical = Control.GROW_DIRECTION_BEGIN
	quick.offset_left = 36
	quick.offset_bottom = -280
	over.add_child(quick)
	for i in L.QUICK.size(): small(quick, "%d  %s" % [i + 1, L.QUICK[i]], func(): speak(i), 290, 26).alignment = HORIZONTAL_ALIGNMENT_LEFT
func speak(k: int) -> void:
	quick.visible = false
	if state != "play" or view.is_empty() or view.ps[view.me].out: return
	if g: quip_from(view.me, k)
	else: quip.rpc_id(1, k)
@rpc("any_peer", "reliable")
func quip(k: int) -> void: # гість шле лише номер фрази
	if g: for i in g.ps.size(): if g.ps[i].peer == multiplayer.get_remote_sender_id(): quip_from(i, k)
func quip_from(i: int, k: int) -> void:
	if k < 0 or k >= L.QUICK.size() or g.ps[i].out or Time.get_ticks_msec() < hush.get(i, 0): return
	hush[i] = Time.get_ticks_msec() + 1500
	tell(i, L.QUICK[k])
	var pals: Array = g.alive().filter(func(j): return g.ps[j].bot)
	if pals.size() and randf() < .5: later(1.3, func(): tell(pals.pick_random(), L.BACK.pick_random()))
func chatter(i: int, kind: int, chance: float) -> void: # 1 рейз, 2 пас, 3 виграш, 4 виліт
	if g.ps[i].bot and randf() < chance: tell(i, L.SAY[g.ps[i].mask][kind])
func tell(i: int, s: String) -> void: # господар розсилає репліку всім
	if g == null: return
	for p in g.ps:
		if p.peer == 1: talk(i, s)
		elif p.peer > 1: talk.rpc_id(p.peer, i, s)
@rpc("authority", "reliable")
func talk(i: int, s: String) -> void:
	if not m.ui.opts.talk or view.is_empty() or i < 0 or i >= view.ps.size(): return
	said[i] = [s.left(40), Time.get_ticks_msec() / 1000.0 + 2.8]
	tab.feel(i, "talk", .9)
	var v: float = L.SAY[view.ps[i].mask][0]
	for k in clampi(s.length() / 4, 2, 6): later(k * .095, func(): m.sfx("talk", v * randf_range(.88, 1.14), -9))
func is_bot(i: int) -> bool: return g.ps[i].bot if g else view.ps[i].get("bot", false)
func answer(k: String) -> void: # бот відповідає на манеру; вирішує господар, щоб усі почули те саме
	if g == null or Time.get_ticks_msec() < hush.get("mood", 0): return
	var pals: Array = g.alive().filter(func(j): return g.ps[j].bot)
	if pals.is_empty() or randf() > .6: return
	hush["mood"] = Time.get_ticks_msec() + 7000
	later(.6, func(): tell(pals.pick_random(), L.HEARD[k].pick_random()))
func small(p: Node, s: String, f: Callable, w: float, size := 34) -> Button:
	var b: Button = m.ui.btn(p, s, f)
	b.custom_minimum_size = Vector2(w, 0)
	b.focus_mode = Control.FOCUS_NONE
	b.size_flags_vertical = Control.SIZE_SHRINK_END
	b.add_theme_font_size_override("font_size", size)
	return b
func my_name() -> String:
	var s: String = str(m.ui.opts.name).strip_edges().left(14)
	return s if s != "" else "Гість"

# ---------- меню ----------
func lobby(msg := "") -> void: ## головне меню
	stop()
	state = "lobby"
	var v: VBoxContainer = m.ui.open(.3)
	m.ui.lab(v, "ОСТАННЯ РУКА", 110, AMBER)
	m.ui.lab(v, msg if msg != "" else "Техаський холдем. Хто лишився без фішок, той падає.", 30, Color("ff7a5a") if msg != "" else m.ui.PAPER)
	if m.stats.games > 0: m.ui.lab(v, "Зіграно столів: %d. Виграно: %d" % [m.stats.games, m.stats.wins], 26, Color("a89878"))
	var h := row(v)
	m.ui.lab(h, "Суперники", 30).custom_minimum_size.x = 150
	var n: Label
	m.ui.btn(h, "−", func():
		bots = maxi(1, bots - 1)
		n.text = str(bots)).custom_minimum_size.x = 60
	n = m.ui.lab(h, str(bots), 36, AMBER, HORIZONTAL_ALIGNMENT_CENTER)
	n.custom_minimum_size.x = 50
	m.ui.btn(h, "+", func():
		bots = mini(MAXP - 1, bots + 1)
		n.text = str(bots)).custom_minimum_size.x = 60
	var sk: Button = m.ui.btn(h, SKILLS[skill], func(): pass)
	sk.pressed.connect(func():
		skill = (skill + 1) % 3
		sk.text = SKILLS[skill])
	sk.custom_minimum_size.x = 200
	h = row(v)
	face_btn(h, func(): lobby())
	m.ui.btn(h, "Кімната: " + m.ui.opts.room, next_room).custom_minimum_size.x = 330
	var old := kept()
	if old.is_empty(): m.ui.btn(v, "Грати з ботами", solo)
	else:
		h = row(v)
		m.ui.btn(h, "Продовжити: роздача %d, %s" % [old.hand + 1, D.num(old.ps[0].chips)], resume)
		m.ui.btn(h, "Новий стіл", solo).custom_minimum_size.x = 220
	m.ui.btn(v, "Грати з друзями", func(): friends())
	h = row(v)
	m.ui.btn(h, "Як грати", rules)
	m.ui.btn(h, "Досягнення: %d з %d" % [m.stats.done.size(), F.ALL.size()], trophies).custom_minimum_size.x = 330
	m.ui.btn(v, "Налаштування", settings)
	m.ui.btn(v, "Вийти", m.quit)
func settings() -> void:
	var v: VBoxContainer = m.ui.open(.6)
	m.ui.lab(v, "НАЛАШТУВАННЯ", 70, AMBER)
	m.ui.slider(v, "Гучність", "vol", 0, 1)
	m.ui.btn(v, "Повний екран: " + ("так" if m.ui.opts.full else "ні"), func():
		m.ui.opts.full = not m.ui.opts.full
		m.conf(true)
		settings())
	m.ui.btn(v, "Графіка: " + ("піксельна" if m.ui.opts.pixel else "чітка"), func():
		m.ui.opts.pixel = not m.ui.opts.pixel
		m.conf(true)
		settings())
	for q in [["Підказка шансів: ", "odds"], ["Після пасу грати швидше: ", "fast"]]: m.ui.btn(v, q[0] + ("так" if m.ui.opts[q[1]] else "ні"), func():
		m.ui.opts[q[1]] = not m.ui.opts[q[1]]
		m.conf(true)
		settings())
	m.ui.btn(v, "Свої карти: " + ("підглядати" if m.ui.opts.peek else "завжди відкриті"), func():
		m.ui.opts.peek = not m.ui.opts.peek
		m.conf(true)
		settings())
	m.ui.btn(v, "Репліки за столом: " + ("так" if m.ui.opts.talk else "ні"), func():
		m.ui.opts.talk = not m.ui.opts.talk
		m.conf(true)
		settings())
	m.ui.btn(v, "Мікрофон", func(): voice.panel(settings))
	m.ui.btn(v, "Назад", func(): lobby())
func friends(msg := "") -> void:
	stop()
	state = "friends"
	var v: VBoxContainer = m.ui.open(.6)
	m.ui.lab(v, "ГРА З ДРУЗЯМИ", 70, AMBER)
	m.ui.lab(v, msg if msg != "" else "Один створює стіл, решта сідають. Вільні місця можна віддати ботам.", 28, Color("ff7a5a") if msg != "" else m.ui.PAPER)
	var h := row(v)
	m.ui.lab(h, "Твоє ім'я", 30).custom_minimum_size.x = 150
	var e := edit(h, m.ui.opts.name, "Гість", 280)
	e.max_length = 14
	e.text_changed.connect(func(x): m.ui.opts.name = x)
	var fr := row(v)
	face_btn(fr, func(): friends(), false)
	m.ui.btn(fr, "Мікрофон", func():
		m.conf(true)
		voice.panel(func(): friends())).custom_minimum_size.x = 260
	m.ui.btn(v, "Створити стіл", host)
	h = row(v)
	var ip := edit(h, "", "Адреса, наприклад 192.168.0.5", 430)
	m.ui.btn(h, "Приєднатися", func(): join(ip.text)).custom_minimum_size.x = 260
	ip.text_submitted.connect(func(x): join(x))
	info = m.ui.lab(v, "", 26)
	row(v).name = "Near"
	m.ui.btn(v, "Назад", func():
		m.conf(true)
		lobby())
	finder = PacketPeerUDP.new()
	if finder.bind(FIND) != OK: finder = null
	info.text = "Шукаю столи поруч…" if finder else "Пошук столів недоступний, введи адресу"
# ---------- вибір персонажів ----------
var icons := {}
func icon(who: String) -> Texture2D: # тримаємо в пам'яті, бо намальоване живе до кінця кадру
	if not icons.has(who): icons[who] = load("res://chars/ico/%s.png" % CAST.ALL[who].id)
	return icons[who]
func my_face() -> String: return m.ui.opts.face if CAST.ALL.has(m.ui.opts.face) else "Лис"
func foes() -> Array: return m.ui.opts.foes.filter(func(k): return CAST.ALL.has(k) and k != my_face())
func face_btn(v: Node, back: Callable, both := true) -> void:
	var b: Button = m.ui.btn(v, ("Персонажі" if both else "Персонаж") + ": " + my_face(), func(): pick(back, both))
	b.icon = icon(my_face())
	b.expand_icon = true
	b.add_theme_constant_override("icon_max_width", 48)
func manner(who: String) -> String: # характер бота словами
	var q: Array = CAST.ALL[who].mood
	var a := "Грає обережно" if q[0] > .65 else "Лізе в кожну роздачу" if q[0] < .3 else "Грає розважливо"
	var b := "часто піднімає" if q[1] > .65 else "рідко піднімає" if q[1] < .42 else "піднімає помірно"
	return "%s, %s, %s." % [a, b, "любить блефувати" if q[2] > .4 else "майже не блефує" if q[2] < .16 else "інколи блефує"] + "\n" + habit(who)
func habit(who: String) -> String: return "Коли блефує, %s." % L.TIC[L.TELL[who]] if who in m.stats.notes else "Звичку ще не розгадано."
func pick(back: Callable, both: bool) -> void: ## екран вибору: ліворуч живий персонаж, праворуч усі
	state = "pick"
	var v: VBoxContainer = m.ui.open(.86)
	var top := row(v)
	m.ui.lab(top, "ПЕРСОНАЖІ", 56, AMBER).custom_minimum_size.x = 420
	var mine := [true] # масив, щоб кнопки нижче бачили зміну
	var tabs := []
	var h := row(v)
	h.add_theme_constant_override("separation", 34)
	var left := VBoxContainer.new()
	h.add_child(left)
	var st: SubViewport = Studio.new()
	st.size = Vector2i(780, 940) if not m.ui.opts.pixel else Vector2i(195, 235)
	left.add_child(st)
	var pic := TextureRect.new()
	pic.texture = st.get_texture()
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.custom_minimum_size = Vector2(390, 470)
	if m.ui.opts.pixel: pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.gui_input.connect(func(e): if e is InputEventMouseMotion and e.button_mask & 1: st.spin += e.relative.x * .012)
	left.add_child(pic)
	var name_l: Label = m.ui.lab(left, "", 44, AMBER)
	var how: Label = m.ui.lab(left, "", 24)
	how.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	how.custom_minimum_size = Vector2(390, 64)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	h.add_child(right)
	var hint: Label = m.ui.lab(right, "", 26)
	var grid := GridContainer.new()
	grid.columns = 7
	for k in ["h_separation", "v_separation"]: grid.add_theme_constant_override(k, 8)
	right.add_child(grid)
	var show_man := func(who: String):
		if name_l.text != who: st.wear(who)
		name_l.text = who
		how.text = manner(who)
	var paint := func():
		hint.text = "За кого граєш ти. Друзі бачитимуть тебе саме так." if mine[0] else "Клацни, хто сяде навпроти, до п'яти. Обрано: %d, решта випадкові." % foes().size()
		for i in tabs.size(): tabs[i].modulate = Color.WHITE if (i == 0) == mine[0] else Color(1, 1, 1, .5)
		for b in grid.get_children():
			var who: String = b.get_meta("who")
			var on: bool = who == my_face() if mine[0] else who in foes()
			b.disabled = not mine[0] and who == my_face()
			b.modulate = Color(1, 1, 1, .3) if b.disabled else Color.WHITE
			b.add_theme_stylebox_override("normal", m.ui.style("6a3414ee" if on else "20100bee", "ffc060" if on else "4a3422", 4 if on else 2, 4))
	for who in CAST.ALL:
		var b: Button = m.ui.btn(grid, "", func():
			if mine[0]: m.ui.opts.face = who
			else:
				var a := foes()
				if who in a: a.erase(who)
				elif a.size() < MAXP - 1: a.append(who)
				m.ui.opts.foes = a
				bots = maxi(bots, a.size())
			m.sfx("press", 1.3)
			show_man.call(who)
			paint.call())
		b.set_meta("who", who)
		b.icon = icon(who)
		b.expand_icon = true
		b.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.custom_minimum_size = Vector2(122, 122)
		b.tooltip_text = who
		for q in ["hover", "pressed", "disabled"]: b.add_theme_stylebox_override(q, m.ui.style("3a1c10ee", "a87c48" if q != "disabled" else "3a2a1a", 3, 4))
	if both:
		tabs.append(m.ui.btn(top, "Я", func():
			mine[0] = true
			paint.call()))
		tabs.append(m.ui.btn(top, "Суперники", func():
			mine[0] = false
			paint.call()))
		tabs[0].custom_minimum_size.x = 160
		tabs[1].custom_minimum_size.x = 260
	m.ui.btn(top, "Готово", func():
		m.conf(true)
		back.call()).custom_minimum_size.x = 200
	show_man.call(my_face())
	paint.call()
func decor() -> void: ## стіл із гравцями за спиною меню
	idle = true
	var ks := CAST.ALL.keys()
	ks.shuffle()
	var a := []
	for i in MAXP: a.append({"mask": ks[i], "chips": randi_range(20, 160) * 10 if i > 0 else 0, "bet": 0, "cards": [-1, -1] if i > 0 else [], "folded": false})
	tab.seat_all(a, 0)
	var d := range(52)
	d.shuffle()
	tab.show_state({"ps": a, "board": d.slice(0, 5), "bank": 460, "button": 2, "turn": -1})
func row(v: Node) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 14)
	v.add_child(h)
	return h
func edit(p: Node, s: String, hint: String, w: float) -> LineEdit:
	var e := LineEdit.new()
	e.text = s
	e.placeholder_text = hint
	e.custom_minimum_size = Vector2(w, 0)
	e.add_theme_stylebox_override("normal", m.ui.style("120806f0", "7a5a34", 3, 12))
	e.add_theme_stylebox_override("focus", m.ui.style("00000000", "ffc060", 3, 12))
	p.add_child(e)
	return e
const RULES := """Кожен отримує дві закриті карти, на стіл поступово виходить п'ять спільних. Твоя рука — найкращі п'ять карт із семи. Свої карти лежать сорочкою догори: щоб глянути, тримай праву кнопку миші, V або самі карти лівою.

Двоє гравців перед роздачею ставлять блайнди. Далі всі по черзі пасують, зрівнюють або піднімають. Торги йдуть чотири рази: до спільних карт, після трьох, після четвертої та після п'ятої.
Банк бере найсильніша рука або той, хто лишився сам, коли решта спасували. Тому можна блефувати. Боти теж блефують, і в кожного є звичка, яка його видає. Придивляйся після ставки: розгадане запишеться, наведи мишку на ім'я, щоб згадати.

Від слабшої до сильнішої: старша карта, пара, дві пари, трійка, стрейт (п'ять поспіль), флеш (п'ять однієї масті), фул-хауз (трійка й пара), каре, стрейт-флеш, роял-флеш.

«Шанс» унизу рахує, як часто твоя рука виграла б проти випадкових карт. Коли всі поставили все, видно шанси кожного. У кожного 1 500 фішок. Блайнди ростуть кожні 8 роздач. Перемагає останній, хто сидить за столом.

F — пас, C або пробіл — чек чи колл, R — рейз, коліщатко міняє суму, T або 1–6 — фраза, B — говорити з друзями, Tab — брошурка з комбінаціями, Esc — меню."""
func rules() -> void:
	var v: VBoxContainer = m.ui.open(.9)
	m.ui.lab(v, "ТЕХАСЬКИЙ ХОЛДЕМ", 56, AMBER)
	m.ui.lab(v, RULES, 28).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	m.ui.btn(v, "Назад", func(): lobby())

func stop() -> void: ## встати з-за столу, закрити мережу
	gen += 1
	state = "off"
	online = false
	g = null
	view = {}
	list = []
	pending = []
	found = {}
	said = {}
	hush = {}
	limit = 0
	calm_down()
	if finder: finder.close()
	if caster: caster.close()
	finder = null
	caster = null
	close_upnp()
	if multiplayer.multiplayer_peer and not multiplayer.multiplayer_peer is OfflineMultiplayerPeer: multiplayer.multiplayer_peer.close()
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	to_menu()
func to_menu() -> void:
	view = {}
	over.visible = false
	m.ui.msg_t = 0
	m.mode = "title"
	if fade: fade.kill()
	m.post.set_shader_parameter("dark", 0.0)
	if not idle: decor() # фон меню не перетасовувати на кожен клац
func lost(msg: String) -> void: if state != "off": friends(msg)

# ---------- посадка ----------
func fill_bots(n: int) -> void:
	var free := CAST.ALL.keys().filter(func(k): return not list.any(func(p): return p.mask == k))
	free.shuffle()
	var first: Array = foes().filter(func(k): return k in free) # спершу ті, кого обрали
	free = first + free.filter(func(k): return not k in first)
	for i in n: list.append({"name": free[i], "mask": free[i], "bot": true, "peer": 0})
func free_mask() -> String:
	for k in CAST.ALL: if not list.any(func(p): return p.mask == k): return k
	return "Мішок"
func solo() -> void:
	stop()
	m.conf(true)
	list = [{"name": my_name(), "mask": my_face(), "bot": false, "peer": 1}]
	fill_bots(bots)
	begin()

func host() -> void:
	var p := ENetMultiplayerPeer.new()
	if p.create_server(PORT, MAXP - 1) != OK:
		friends("Стіл уже відкрито на цьому комп'ютері: порт %d зайнятий." % PORT)
		return
	stop()
	m.conf(true)
	multiplayer.multiplayer_peer = p
	online = true
	state = "host"
	list = [{"name": my_name(), "mask": my_face(), "bot": false, "peer": 1}]
	caster = PacketPeerUDP.new()
	caster.set_broadcast_enabled(true)
	host_panel()
func addresses() -> Array:
	var o := []
	for a in IP.get_local_addresses():
		if a.begins_with("192.168.") or a.begins_with("10.") or (a.begins_with("172.") and int(a.get_slice(".", 1)) in range(16, 32) and not a.begins_with("172.17.")): o.append(a)
	return o
func people(v: Node) -> void:
	for p in list:
		var h := row(v)
		var t := TextureRect.new()
		t.texture = icon(p.mask)
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.custom_minimum_size = Vector2(60, 60)
		h.add_child(t)
		m.ui.lab(h, p.name, 34)
func host_panel() -> void:
	if state != "host": return
	var v: VBoxContainer = m.ui.open(.6)
	m.ui.lab(v, "ТВІЙ СТІЛ", 70, AMBER)
	m.ui.lab(v, "Друзі в тій самій мережі побачать стіл самі або введуть адресу: %s" % ", ".join(addresses()), 28).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if upnp_th != null: m.ui.lab(v, "Домовляюся з роутером…", 28, AMBER)
	elif upnp_ip != "": m.ui.lab(v, note, 28, AMBER).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	else: m.ui.btn(v, "Впустити друзів з інтернету", open_upnp)
	people(v)
	var room_left := MAXP - list.size()
	bots = mini(bots, room_left)
	var h := row(v)
	m.ui.lab(h, "Додати ботів", 30).custom_minimum_size.x = 200
	m.ui.btn(h, "−", func():
		bots = maxi(0, bots - 1)
		host_panel()).custom_minimum_size.x = 60
	m.ui.lab(h, str(bots), 36, AMBER)
	m.ui.btn(h, "+", func():
		bots = mini(MAXP - list.size(), bots + 1)
		host_panel()).custom_minimum_size.x = 60
	m.ui.btn(h, SKILLS[skill], func():
		skill = (skill + 1) % 3
		host_panel()).custom_minimum_size.x = 200
	m.ui.btn(v, "Почати гру", start_online).disabled = list.size() + bots < 2
	m.ui.btn(v, "Закрити стіл", func(): friends())
func start_online() -> void:
	if state != "host" or list.size() + bots < 2: return
	fill_bots(bots)
	begin()

## Роутер: тільки на прохання гравця. Відкритий порт закривається разом зі столом
func open_upnp() -> void:
	var gg := gen
	upnp_th = Thread.new()
	upnp_th.start(func():
		var u := UPNP.new()
		var ip := ""
		if u.discover(2500) == UPNP.UPNP_RESULT_SUCCESS and u.get_gateway() and u.get_gateway().is_valid_gateway():
			if u.add_port_mapping(PORT, PORT, "OstannyaRuka", "UDP", 14400) == UPNP.UPNP_RESULT_SUCCESS: ip = u.query_external_address()
		(func(): upnp_done(ip, gg)).call_deferred())
	host_panel()
func upnp_done(ip: String, gg: int) -> void:
	if upnp_th: upnp_th.wait_to_finish()
	upnp_th = null
	upnp_ip = ip if ip != "" else "-"
	if gg != gen:
		close_upnp()
		return
	var hidden := ip.begins_with("10.") or ip.begins_with("192.168.") or (ip.begins_with("100.") and int(ip.get_slice(".", 1)) in range(64, 128))
	note = "Роутер не дозволив. Хай усі поставлять Tailscale чи Radmin VPN і введуть твою адресу звідти." if ip == "" else "Провайдер ховає твою адресу, з інтернету не зайдуть. Допоможе Tailscale чи Radmin VPN." if hidden else "Адреса для друзів з інтернету: %s" % ip
	host_panel()
func close_upnp() -> void:
	if upnp_th != null or upnp_ip == "": return
	var had := upnp_ip != "-"
	upnp_ip = ""
	if had: WorkerThreadPool.add_task(func():
		var u := UPNP.new()
		if u.discover(1500) == UPNP.UPNP_RESULT_SUCCESS: u.delete_port_mapping(PORT, "UDP"))

func join(ip: String) -> void:
	ip = ip.strip_edges()
	if ip == "": return
	stop()
	m.conf(true)
	var p := ENetMultiplayerPeer.new()
	if p.create_client(ip, PORT) != OK:
		friends("Не схоже на адресу: %s" % ip)
		return
	multiplayer.multiplayer_peer = p
	online = true
	state = "client"
	wait_panel("З'єднуюся…")
func wait_panel(s: String) -> void:
	var v: VBoxContainer = m.ui.open(.6)
	m.ui.lab(v, s, 56, AMBER)
	people(v)
	m.ui.btn(v, "Піти", func(): friends())

@rpc("any_peer", "reliable")
func hello(who: String, ver: String, face := "") -> void:
	if not multiplayer.is_server(): return
	var id := multiplayer.get_remote_sender_id()
	if list.any(func(p): return p.peer == id): return
	var no := ""
	if ver != VER: no = "У вас різні версії гри."
	elif state != "host": no = "Гра за цим столом уже йде."
	elif list.size() >= MAXP: no = "За столом немає місця."
	if no != "":
		refuse.rpc_id(id, no)
		return
	who = who.strip_edges().replace("\n", " ").left(14)
	if who == "": who = "Гість"
	var base := who
	var k := 2
	while list.any(func(p): return p.name == who):
		who = "%s %d" % [base, k]
		k += 1
	list.append({"name": who, "mask": face if CAST.ALL.has(face) else free_mask(), "bot": false, "peer": id})
	m.sfx("coin")
	host_panel()
	tell_list()
func tell_list() -> void:
	for p in list: if p.peer > 1: guests.rpc_id(p.peer, list.map(func(q): return {"name": q.name, "mask": q.mask}))
@rpc("authority", "reliable")
func guests(l: Array) -> void:
	list = l
	if state == "client": wait_panel("Чекаємо, поки господар почне")
@rpc("authority", "reliable")
func refuse(why: String) -> void: lost.call_deferred(why)
func on_left(id: int) -> void:
	if not online or not multiplayer.is_server(): return
	if state == "host":
		list = list.filter(func(p): return p.peer != id)
		host_panel()
		tell_list()
	elif g: for p in g.ps: if p.peer == id: # місце займає бот
		p.bot = true
		p.peer = 0
		say("%s встає з-за столу. Грає бот." % p.name)
		p.name = p.name.left(10) + " (бот)"

# ---------- гра в господаря ----------
func begin() -> void:
	gen += 1
	g = H.new()
	g.setup(list)
	limit = 40.0 if g.ps.filter(func(p): return p.peer > 0).size() > 1 else 0.0
	state = "play"
	loop()
func wait(x: float) -> void: await get_tree().create_timer(x).timeout
func dead(gg: int) -> bool: return gg != gen or g == null
func pace() -> float: # спасував проти ботів: не змушувати чекати
	return .3 if g and not online and m.ui.opts.fast and g.ps[0].folded and g.hand_no > 0 else 1.0
func rest(x: float) -> void: await wait(x * pace())
# ---------- незакінчений стіл ----------
func keep_table() -> void: # стан перед кожною роздачею; записуємо, щойно зіграно хоч одну
	if online or g.hand_no < 1 or not (m.saving or keep != KEEP): return
	var c := ConfigFile.new()
	for q in [["ps", g.ps], ["button", g.button], ["hand", g.hand_no], ["skill", skill]]: c.set_value("t", q[0], q[1])
	c.save(keep)
func kept() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(keep) != OK: return {}
	var o := {}
	for k in ["ps", "button", "hand", "skill"]: 
		if not c.has_section_key("t", k): return {}
		o[k] = c.get_value("t", k)
	if not (o.ps is Array and o.button is int and o.hand is int and o.skill is int) or o.ps.size() < 2 or o.ps.size() > MAXP: return {}
	for p in o.ps: if not p is Dictionary or not p.has_all(["name", "mask", "bot", "peer", "chips", "out"]) or not CAST.ALL.has(p.mask): return {}
	return o if not o.ps[0].out and o.ps[0].chips > 0 and o.button in range(o.ps.size()) and o.skill in range(3) else {}
func forget() -> void: if (m.saving or keep != KEEP) and FileAccess.file_exists(keep): DirAccess.remove_absolute(ProjectSettings.globalize_path(keep))
func resume() -> void:
	var o := kept()
	if o.is_empty(): return
	stop()
	list = o.ps
	skill = o.skill
	gen += 1
	g = H.new()
	g.setup(list)
	for i in list.size(): for k in ["chips", "out"]: g.ps[i][k] = o.ps[i][k]
	g.button = o.button
	g.hand_no = o.hand
	limit = 0.0
	state = "play"
	loop()
# ---------- підказка шансів ----------
func open_hand() -> bool: return tab.peek or tab.shown # чи видно зараз свої карти
func look_cards() -> void: # тримати: права кнопка, V або ліва на самих картах
	grab = grab and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var can: bool = m.mode == "table" and not view.is_empty() and not m.ui.panel and view.ps[view.me].cards.size() > 0 and not view.ps[view.me].folded
	var on: bool = can and (not m.ui.opts.peek or grab or Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) or Input.is_physical_key_pressed(KEY_V))
	if on and not tab.peek and m.ui.opts.peek: m.sfx("hold", 1.2, -4)
	if on: looked = true
	tab.lift(on)
func odds_text() -> String:
	if chance.has(view.me): return " · шанс %d%%" % roundi(chance[view.me] * 100)
	return " · шанс %d%%" % odds if odds >= 0 and m.ui.opts.odds else ""
func count_odds() -> void: # лише зі своїх карт і столу, проти випадкових рук; рахує окремий потік
	var q: Dictionary = view.ps[view.me]
	var foes := 0
	var open := false
	for i in view.ps.size(): if i != view.me and not view.ps[i].out and not view.ps[i].folded:
		foes += 1
		if view.ps[i].cards.size() and view.ps[i].cards[0] >= 0: open = true
	var key := [q.cards, view.board, foes, open, q.folded, gen]
	if key == odds_key: return
	odds_key = key.duplicate(true)
	odds = -1
	if q.cards.size() < 2 or q.folded or open or foes == 0 or not m.ui.opts.odds: return
	var h := H.new()
	h.board = view.board.duplicate()
	var c: Array = q.cards.duplicate()
	var mine: Array = odds_key
	WorkerThreadPool.add_task(func():
		var e: float = h.equity(c, foes, 1200)
		(func(): if odds_key == mine: odds = roundi(e * 100)).call_deferred())
func loop() -> void:
	var gg := gen
	push([["sit"]])
	await rest(1.0)
	while not dead(gg):
		pending = []
		keep_table()
		g.start_hand()
		bluffs = []
		push([["deal"]])
		await rest(1.1)
		if dead(gg): return
		while true:
			while g.turn >= 0:
				var i: int = g.turn
				var a: Array = await decide(i, gg)
				if dead(gg): return
				pending = []
				var was: int = g.cur
				if not g.act(i, a[0], a[1]):
					a = ["call" if g.legal(i).call == 0 else "fold", 0]
					g.act(i, a[0])
				push([["act", i, a[0], g.cur > was, g.cur > was and slip(i, a.size() > 2 and a[2])]])
				if g.cur > was: chatter(i, 1, .4)
				elif a[0] == "fold": chatter(i, 2, .2)
				await rest(.45)
				if dead(gg): return
			if g.left().size() == 1 or g.board.size() == 5: break
			if g.can().size() < 2 and not g.reveal:
				g.reveal = true
				push([["reveal"]])
				await rest(1.4)
				if dead(gg): return
			g.street()
			push([["board"]])
			await rest((2.8 if g.board.size() == 4 else 2.0) if g.reveal else .8)
			if dead(gg): return
		var r: Array = g.award()
		push([["win", r]] + (bluffs.filter(func(i): return not g.ps[i].folded).map(func(i): return ["note", i]) if g.reveal else []))
		chatter(r[0].who[0], 3, .65)
		await wait(4.2 if g.reveal else 2.4 * maxf(.5, pace()))
		if dead(gg): return
		var gone: Array = g.bust()
		if gone.size():
			push(gone.map(func(i): return ["out", i]))
			chatter(gone[0], 4, 1.0)
			await rest(2.2)
			if dead(gg): return
		if g.alive().size() < 2:
			state = "over"
			push([["over", g.alive()[0]]])
			return
		if not online and g.ps[0].out:
			state = "over"
			return
func slip(i: int, bluff: bool) -> bool: # чи смикнеться бот. Хитрі тримаються краще, а часом смикаються й без блефу
	if not g.ps[i].bot or randf() > ([.95, .8, .6] if bluff else [.06, .12, .2])[skill]: return false
	if bluff and not i in bluffs: bluffs.append(i)
	return true
func decide(i: int, gg: int) -> Array: # вибір міг прийти ще під час паузи після минулого ходу
	clock = limit
	var p: Dictionary = g.ps[i]
	if p.bot:
		await rest(randf_range(.5, 1.5) * think)
		if dead(gg): return []
		return g.bot(i, CAST.ALL[p.mask].mood, skill)
	while pending.is_empty():
		await get_tree().process_frame
		if dead(gg): return []
		if p.bot: return g.bot(i, [.5, .5, .2], skill)
		if limit > 0 and clock <= -1.5: return ["call" if g.legal(i).call == 0 else "fold", 0]
	return pending
## Знімок столу очима гравця me. Чужі карти сюди не потрапляють, поки їх не розкрито
func snapshot(me: int) -> Dictionary:
	var a := []
	var bets := 0
	for i in g.ps.size():
		var p: Dictionary = g.ps[i]
		bets += p.bet
		var c: Array = p.cards
		if p.folded and i != me: c = []
		elif i != me and not g.reveal: c = c.map(func(_x): return -1)
		a.append({"name": p.name, "mask": p.mask, "bot": p.bot, "chips": p.chips, "bet": p.bet, "cards": c.duplicate(), "folded": p.folded, "out": p.out, "last": p.last})
	return {"ps": a, "me": me, "board": g.board.duplicate(), "turn": g.turn, "bank": g.pot() - bets, "button": g.button, "hand": g.hand_no, "sb": g.sb, "bb": g.bb,
		"legal": g.legal(me) if g.turn == me else {}, "limit": limit}
func push(evs: Array) -> void:
	for i in g.ps.size():
		var id: int = g.ps[i].peer
		if id == 1: show_view(snapshot(i), evs)
		elif id > 1: update.rpc_id(id, snapshot(i), evs)
func say(s: String) -> void:
	m.ui.say(s, 3)
	for p in g.ps: if p.peer > 1: hear.rpc_id(p.peer, s)
@rpc("authority", "reliable")
func hear(s: String) -> void: m.ui.say(s, 3)
@rpc("authority", "reliable")
func update(v: Dictionary, evs: Array) -> void: show_view(v, evs)
@rpc("any_peer", "reliable")
func choose(kind: String, to: int) -> void:
	if g and g.turn >= 0 and g.ps[g.turn].peer == multiplayer.get_remote_sender_id() and kind in ["fold", "call", "raise"]: pending = [kind, to]

# ---------- показ ----------
func show_view(v: Dictionary, evs: Array) -> void:
	view = v
	limit = v.limit
	clock = limit
	var known: Array = m.stats.notes.duplicate()
	for e in evs:
		if e[0] == "sit": feats.sit()
		for k in feats.see(v, e, online, skill):
			toast.append(["Досягнення: " + F.ALL[k][0], F.ALL[k][1], 0.0])
			fresh.append(F.ALL[k][0])
			m.conf(true)
			later(.8, func(): m.sfx("win", 1.4, -4))
		match e[0]:
			"sit":
				state = "play"
				toast = []
				fresh = []
				m.mode = "table"
				idle = false
				tab.seat_all(v.ps, v.me)
				said = {}
				quick.visible = false
				combos.visible = false
				m.ui.close()
				over.visible = true
				m.ui.say("Сідай. Гра почалася.", 2.5)
			"deal":
				tab.shine = []
				why = ""
				looked = false
				calm_down()
				for i in v.ps.size(): tab.fidget(i, "")
				for k in 5: later(k * .1, func(): m.sfx("card", randf_range(.9, 1.1)))
			"act":
				tab.fidget(e[1], L.TELL[v.ps[e[1]].mask] if e.size() > 4 and e[4] else "")
				tab.gesture(e[1], "raise" if e[3] else e[2])
				if e[2] == "fold": m.sfx("card", .7)
				elif v.ps[e[1]].last == "чек": m.sfx("hold", .8)
				else: m.sfx("coin", .85 if e[3] else 1.0)
				if v.ps[e[1]].last == "олл-ін":
					m.sfx("evil", 1.5, -8)
					m.shake = .5
					m.ui.say("%s: олл-ін!" % v.ps[e[1]].name, 1.8, Color("ff4a36"))
			"board":
				m.sfx("card", .85)
				for i in v.ps.size(): tab.fidget(i, "")
			"reveal":
				m.sfx("press")
				heart = online or not v.ps[v.me].folded or not m.ui.opts.fast
				heart_t = .5
			"win":
				calm_down()
				for i in v.ps.size(): tab.fidget(i, "")
				won(e[1], v)
			"note": if not v.ps[e[1]].mask in known:
				var who: String = v.ps[e[1]].mask
				toast.append(["Звичку розгадано: " + who, "Коли блефує, " + L.TIC[L.TELL[who]], 0.0])
				m.conf(true)
			"out":
				m.sfx("hatch")
				if e[1] == v.me: fallen()
				else:
					later(.3, func(): m.sfx("fall", 1.6, -8))
					tab.drop(e[1])
					m.ui.say("%s падає" % v.ps[e[1]].name, 2, Color("ff4a36"))
			"over": finale(e[1] == v.me, v.ps[e[1]].name)
	tab.show_state(v)
	count_odds()
	count_chances()
	buttons()
func calm_down() -> void:
	heart = false
	chance = {}
	chance_key = []
func count_chances() -> void: # усі карти відкрито, а стіл ще ні: рахуємо, як у телетрансляціях
	var who := range(view.ps.size()).filter(func(i): return not view.ps[i].out and not view.ps[i].folded)
	if view.board.size() > 4 or who.size() < 2 or who.any(func(i): return view.ps[i].cards.size() < 2 or view.ps[i].cards[0] < 0):
		chance = {}
		return
	var key := [who, view.board.duplicate(), view.hand, gen]
	if key == chance_key: return
	chance_key = key
	chance = {}
	var hs := who.map(func(i): return view.ps[i].cards.duplicate())
	var b: Array = view.board.duplicate()
	WorkerThreadPool.add_task(func():
		var a := H.chances(hs, b)
		(func():
			if chance_key != key: return
			for k in who.size(): chance[who[k]] = a[k]
			if b.size() == 4 and not view.is_empty(): feats.hope = chance.get(view.me, 1.0)).call_deferred())
func later(x: float, f: Callable) -> void:
	var gg := gen
	await wait(x)
	if gg == gen: f.call()
func won(r: Array, v: Dictionary) -> void:
	var a := []
	var mine := false
	why = reason(r, v)
	for q in r:
		var names: Array = q.who.map(func(i): return "Ти" if i == v.me else v.ps[i].name)
		if v.me in q.who: mine = true
		a.append("%s: +%s%s" % [" і ".join(names), D.num(q.sum), " (%s)" % (H.full(v.ps[q.who[0]].cards + v.board) if v.board.size() == 5 and v.ps[q.who[0]].cards.size() == 2 else q.name) if q.name != "" else ""])
	m.ui.say("\n".join(a), 3.8 if g == null or g.reveal else 2.2)
	m.sfx("win" if mine else "coin")
	if mine and r[0].sum >= v.bb * 20: m.sfx("big")
	tab.pay(r[0].who[0])
	var open: bool = r[0].name != "" # було розкриття
	for i in v.ps.size():
		if i in r[0].who:
			tab.feel(i, "glad")
			tab.sparks(i)
			if open: for c in H.best(v.ps[i].cards + v.board): if not c in tab.shine: tab.shine.append(c)
		elif open and not v.ps[i].folded and not v.ps[i].out: tab.feel(i, "sad")
func reason(r: Array, v: Dictionary) -> String: # порівняти переможця зі мною, а як я не грав чи виграв, то з найближчим суперником
	if r[0].name == "" or v.board.size() < 5: return ""
	var w: int = r[0].who[0]
	var to := -1
	var top := -1
	for i in v.ps.size():
		if i in r[0].who or v.ps[i].folded or v.ps[i].out or v.ps[i].cards.size() < 2: continue
		var x := H.eval(v.ps[i].cards + v.board)
		if i == v.me:
			to = i
			break
		if x > top:
			top = x
			to = i
	if r[0].who.size() > 1 and (to != v.me or to < 0): return "Руки рівні, банк ділять"
	return H.why(v.ps[w].cards + v.board, v.ps[to].cards + v.board) if to >= 0 else ""
func fallen() -> void:
	m.sfx("fall")
	m.shake = .8
	fade = create_tween()
	var tw := fade
	tw.tween_method(func(x): m.post.set_shader_parameter("dark", x), 0.0, 1.0, .9)
	tw.tween_interval(.8)
	if online: tw.tween_method(func(x): m.post.set_shader_parameter("dark", x), 1.0, .25, .8)
	else:
		var gg := gen
		tw.tween_callback(func(): if gg == gen: finale(false, ""))
func finale(win: bool, who: String) -> void:
	state = "over"
	over.visible = false
	if not online: forget()
	m.stats.games += 1
	if win: m.stats.wins += 1
	m.conf(true)
	var v: VBoxContainer = m.ui.open(.55)
	m.ui.lab(v, "СТІЛ ТВІЙ" if win else "ЛЮК ЗАЧИНИВСЯ", 100, AMBER if win else Color("ff4a36"))
	m.ui.lab(v, "Усі фішки в тебе. Інші стільці порожні." if win else "За столом лишається %s." % who if who != "" else "Фішки скінчилися на роздачі %d." % view.hand, 34)
	if fresh.size(): m.ui.lab(v, "Здобуто за цим столом: " + ", ".join(fresh), 28, AMBER).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	if win: m.sfx("big")
	if not online: m.ui.btn(v, "Ще раз", solo)
	elif multiplayer.is_server(): m.ui.btn(v, "Ще одна гра", again)
	else: m.ui.lab(v, "Господар може почати ще одну гру.", 28)
	m.ui.btn(v, "Встати з-за столу", func(): lobby())
func again() -> void: # ті самі люди, нові боти
	gen += 1
	list = []
	for p in g.ps: if p.peer > 0: list.append({"name": p.name, "mask": p.mask, "bot": false, "peer": p.peer})
	g = null
	view = {}
	state = "host"
	to_menu()
	host_panel()
	tell_again()
func tell_again() -> void:
	for p in list: if p.peer > 1: back.rpc_id(p.peer)
	tell_list()
@rpc("authority", "reliable")
func back() -> void:
	state = "client"
	to_menu()

# ---------- мій хід ----------
func my_turn() -> bool: return state == "play" and view.size() > 0 and view.turn == view.me and view.legal.size() > 0
func buttons() -> void:
	bar.visible = my_turn()
	if not bar.visible: return
	var l: Dictionary = view.legal
	b_call.text = ("Чек" if l.call == 0 else "Колл %s" % D.num(l.call)) + " [C]"
	b_raise.visible = l.raise
	amount_box.visible = l.raise and l.max > l.min
	if l.raise:
		amount.min_value = 0 # спершу розширити межі, щоб значення не обрізалось
		amount.max_value = l.max
		amount.min_value = l.min
		amount.value = l.min
		raise_text()
	m.sfx("tick", 1.3)
func raise_to() -> int: # кінці повзунка точні, навіть якщо фішки не кратні п'яти
	var l: Dictionary = view.legal
	return l.max if amount.value >= l.max - 4 else clampi(int(amount.value), l.min, l.max)
func raise_text() -> void: if my_turn(): b_raise.text = ("Олл-ін %s [R]" if raise_to() == view.legal.max else "До %s [R]") % D.num(raise_to())
func preset(k: float) -> void:
	if not my_turn(): return
	var all: int = view.bank
	var top := 0
	for p in view.ps:
		all += p.bet
		top = maxi(top, p.bet)
	amount.value = view.legal.min if k == 0 else view.legal.max if k > 5 else top + int((all + view.legal.call) * k)
	raise_text()
func press(kind: String) -> void:
	if not my_turn() or (kind == "raise" and not view.legal.raise): return
	var to := raise_to() if kind == "raise" else 0
	view.legal = {}
	bar.visible = false
	m.sfx("press")
	if g: pending = [kind, to]
	else: choose.rpc_id(1, kind, to)
func pause() -> void:
	if m.ui.panel:
		m.ui.close()
		return
	var v: VBoxContainer = m.ui.open(.7)
	m.ui.lab(v, "СТІЛ ЧЕКАЄ" if not online else "ГРА ТРИВАЄ", 70, AMBER)
	m.ui.btn(v, "Продовжити", func(): m.ui.close())
	m.ui.slider(v, "Гучність", "vol", 0, 1)
	if online: m.ui.btn(v, "Мікрофон", func(): voice.panel(func():
		m.ui.close()
		pause()))
	m.ui.btn(v, "Встати з-за столу", func(): lobby())
func _unhandled_input(e: InputEvent) -> void:
	if m.mode != "table" or state == "over": return
	if e.is_action_pressed("ui_cancel"):
		pause()
		get_viewport().set_input_as_handled()
		return
	if m.ui.panel: return
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var d: Vector2 = (e.position - over.at(tab.own_spot())).abs()
		grab = d.x < 175 and d.y < 90
	if e is InputEventMouseButton and e.pressed and my_turn():
		if e.button_index == MOUSE_BUTTON_WHEEL_UP: amount.value += view.bb
		if e.button_index == MOUSE_BUTTON_WHEEL_DOWN: amount.value -= view.bb
	if e is InputEventKey and e.pressed and not e.echo:
		match e.physical_keycode:
			KEY_F: press("fold")
			KEY_C, KEY_SPACE: press("call")
			KEY_R: press("raise")
			KEY_TAB: combos.visible = not combos.visible
			KEY_T: quick.visible = not quick.visible
			KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6: speak(e.physical_keycode - KEY_1)

func _process(dt: float) -> void:
	clock -= dt
	if tab: look_cards()
	tense = move_toward(tense, 1.0 if heart else 0.0, dt * (.5 if heart else 1.4))
	if heart:
		heart_t -= dt
		if heart_t <= 0: # що ближче остання карта, то частіше б'ється
			heart_t = [1.05, 1.05, 1.05, .9, .68, .68][view.board.size()] if not view.is_empty() else 1.0
			m.sfx("beat", 1.0, -3)
	if caster and state == "host":
		cast_t -= dt
		if cast_t <= 0:
			cast_t = 1.0
			for a in ["255.255.255.255", "127.0.0.1"]:
				caster.set_dest_address(a, FIND)
				caster.put_packet(("OSTRUKA|%s|%s" % [VER, my_name()]).to_utf8_buffer())
	if finder and state == "friends":
		while finder.get_available_packet_count() > 0:
			var s := finder.get_packet().get_string_from_utf8().split("|")
			var ip := finder.get_packet_ip()
			if s.size() == 3 and s[0] == "OSTRUKA" and s[1] == VER and not found.has(ip) and found.size() < 3 and m.ui.panel:
				found[ip] = s[2].left(14)
				info.text = "Столи поруч:"
				m.ui.btn(m.ui.panel.find_child("Near", true, false), "Стіл: %s" % found[ip], func(): join(ip)).custom_minimum_size.x = 260
