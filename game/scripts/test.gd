extends Node
## Автотести: -- table | table2 | tplay | thost | tjoin [quits]; out=папка для знімків
var m: Node
var out := "/tmp"
var bad := 0
func _ready() -> void:
	m = get_parent()
	m.saving = false
	m.room.voice.fake = true # справжній мікрофон тести не вмикають
	for k in {"mic": "key", "mic_dev": "Default", "mic_gain": 1.0, "mic_mask": false, "voice": 1.0, "mic_mood": true, "mic_bots": false}: m.ui.opts[k] = {"mic": "key", "mic_dev": "Default", "mic_gain": 1.0, "mic_mask": false, "voice": 1.0, "mic_mood": true, "mic_bots": false}[k]
	m.ui.opts.full = false
	for k in ["odds", "fast", "talk", "peek"]: m.ui.opts[k] = true # не залежати від налаштувань гравця
	m.stats.merge({"games": 0, "wins": 0, "hands": 0, "won": 0, "pot": 0, "best": 0, "online": 0, "done": [], "notes": []}, true)
	m.room.keep = "user://test_table_%d.cfg" % OS.get_process_id() # тести йдуть паралельно
	m.room.forget()
	m.room.lobby()
	m.ui.opts.pixel = "pixel" in OS.get_cmdline_user_args()
	m.resize()
	for a in OS.get_cmdline_user_args(): if a.begins_with("out="): out = a.substr(4)
	await wait(1.5)
	for q in ["photo", "rooms", "tells", "peek", "reasons", "mic", "moods", "vhost", "vjoin", "keeps", "choose", "talk", "perf", "look", "table", "table2", "tplay", "thost", "tjoin"]: if q in OS.get_cmdline_user_args(): await call(q)
	m.room.forget()
	print("TEST DONE")
	get_tree().quit()
func wait(x: float) -> void: await get_tree().create_timer(x).timeout
func snap(n: String) -> void:
	if DisplayServer.get_name() == "headless": return
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("%s/%s.png" % [out, n])
	var r: RID = m.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(r, true)
	await wait(.25)
	print("shot ", n, " gpu ms ", RenderingServer.viewport_get_measured_render_time_gpu(r), " cpu ms ", RenderingServer.viewport_get_measured_render_time_cpu(r))
func ok(n: String, c: bool) -> void:
	print("ok   " if c else "FAIL ", n)
	if not c: bad += 1
func key(k: Key, hold := 0.0) -> void:
	for d in [true, false]:
		var e := InputEventKey.new()
		e.keycode = k
		e.physical_keycode = k
		e.pressed = d
		Input.parse_input_event(e)
		await wait(hold if d and hold > 0 else .05)
func click(p: Vector2, b := MOUSE_BUTTON_LEFT) -> void:
	p = get_window().get_final_transform() * p # вікно може бути масштабоване
	var mv := InputEventMouseMotion.new()
	mv.position = p
	mv.global_position = p
	Input.parse_input_event(mv)
	for d in [true, false]:
		var e := InputEventMouseButton.new()
		e.button_index = b
		e.position = p
		e.global_position = p
		e.pressed = d
		Input.parse_input_event(e)
		await wait(.05)
func table() -> void: ## знімки й справжні клаци
	var r: Node = m.room
	await snap("t1menu")
	var b: Array
	r.bots = 5
	r.think = .2
	seed(4)
	b = m.ui.panel.find_children("*", "Button", true, false).filter(func(x): return x.text == "Грати з ботами")
	await click(b[0].get_global_rect().get_center())
	ok("за столом", m.mode == "table")
	var fr := Engine.get_process_frames()
	var ms := Time.get_ticks_msec()
	while not r.my_turn(): await wait(.05)
	print("чекали ходу мс ", Time.get_ticks_msec() - ms, " кадрів ", Engine.get_process_frames() - fr)
	await wait(.9)
	await snap("t2preflop")
	var was: int = r.view.ps[r.view.me].chips
	if r.view.legal.raise:
		r.preset(0.0)
		var want: int = r.raise_to()
		await click(r.b_raise.get_global_rect().get_center())
		await wait(.1)
		ok("рейз кнопкою", r.g.ps[0].bet == want and r.g.ps[0].chips < was)
	var n := 0
	while r.view.board.size() < 5 and n < 900 and r.state == "play":
		n += 1
		if r.my_turn(): await key(KEY_C)
		await wait(.05)
		if r.view.board.size() == 3 and not has_meta("f"):
			set_meta("f", 1)
			await wait(.7)
			await snap("t3flop")
			Engine.time_scale = 4
	Engine.time_scale = 4
	while not r.g.reveal and n < 1400 and r.state == "play":
		n += 1
		if r.my_turn(): await key(KEY_C)
		await wait(.05)
	await wait(3)
	Engine.time_scale = 1
	print("роздача ", r.g.hand_no, ", кроків ", n, ", хід ", r.g.turn, ", стан ", r.state)
	ok("дійшли до розкриття", r.g.reveal)
	await wait(1.4)
	await snap("t4show")
	print("TABLE помилок: ", bad)
func perf() -> void:
	m.room.bots = 5
	m.room.solo()
	await wait(2)
	var q: RID = m.view.get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(q, true)
	for z in [Vector2i(1600, 900), Vector2i(2133, 1200)]:
		m.view.size = z
		await wait(1.5)
		var a := []
		for i in 12:
			await get_tree().process_frame
			a.append(RenderingServer.viewport_get_measured_render_time_gpu(q))
		a.sort()
		print("perf ", z, " процесор мс ", snappedf(Performance.get_monitor(Performance.TIME_PROCESS) * 1000, .1), " викликів ", RenderingServer.viewport_get_render_info(q, RenderingServer.VIEWPORT_RENDER_INFO_TYPE_VISIBLE, RenderingServer.VIEWPORT_RENDER_INFO_DRAW_CALLS_IN_FRAME), " gpu мс ", snappedf(a[6], .1))
func look() -> void: ## розкриття карт і піксельний режим
	var r: Node = m.room
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.2)
	r.g.board = [48, 21, 34, 7, 42]
	r.g.reveal = true
	for i in [2, 4]: r.g.ps[i].folded = true
	r.show_view(r.snapshot(0), [])
	await wait(2.5)
	await snap("l1show")
	m.ui.opts.pixel = true
	m.resize()
	await wait(.6)
	await snap("l2pixel")
	r.settings()
	m.ui.opts.pixel = false
	m.resize()
	await wait(.6)
	await snap("l3settings")
func table2() -> void:
	var r: Node = m.room
	r.bots = 5
	r.solo()
	await wait(1.5)
	r.g.ps[2].out = true
	r.show_view(r.snapshot(0), [["out", 2]])
	await wait(.55)
	await snap("t5drop")
	await key(KEY_ESCAPE)
	ok("меню за столом", m.ui.panel != null)
	await key(KEY_ESCAPE)
	r.friends()
	await wait(.3)
	await snap("t6friends")
	r.host()
	await wait(.4)
	await snap("t7host")
	r.lobby()
	ok("стіл закрито", not r.online)
	ok("назад у меню", m.mode == "title" and r.state == "lobby")
	r.rules()
	await wait(.2)
	await snap("t8rules")
	print("TABLE2 помилок: ", bad)
func auto(r: Node) -> void: # грає сам, як гравець біля кнопок
	var x := randf()
	if x < .12 and r.view.legal.raise:
		r.preset([0.0, .5, 1.0, 9.0][randi() % 4])
		r.press("raise")
	elif x < .3 and r.view.legal.call > 0: r.press("fold")
	else: r.press("call")
func check(r: Node) -> void: # чужі карти видно лише після розкриття
	var open := 0
	for i in r.view.ps.size():
		var p: Dictionary = r.view.ps[i]
		if i != r.view.me and p.cards.size() and p.cards[0] >= 0:
			open += 1
			if r.view.board.size() < 5 and r.view.turn >= 0: ok("підглянуто чужу карту", false)
	if open > 0: set_meta("shown", true)
func tplay() -> void:
	for a in OS.get_cmdline_user_args(): if a.begins_with("seed="): seed(int(a.substr(5)))
	Engine.time_scale = 15
	var r: Node = m.room
	r.think = .1
	r.bots = 1 + randi() % 5
	r.solo()
	while r.state == "play":
		await get_tree().process_frame
		if r.view.size(): check(r)
		if r.my_turn(): auto(r)
	while m.ui.panel == null: await wait(.1)
	var sum := 0
	for p in r.g.ps: sum += p.chips
	ok("гра %d гравців до кінця, роздач %d, фішки цілі" % [r.g.ps.size(), r.g.hand_no], sum == 1500 * r.g.ps.size())
func thost() -> void:
	Engine.time_scale = 12
	var r: Node = m.room
	r.think = .1
	m.ui.opts.name = "Господар"
	r.host()
	r.bots = 1
	while r.list.size() < 3: await wait(.1)
	ok("друзі сіли: %s" % ", ".join(r.list.map(func(p): return p.name)), true)
	r.start_online()
	var t0 := Time.get_ticks_msec()
	while r.state == "play" and Time.get_ticks_msec() - t0 < 25000:
		await get_tree().process_frame
		if r.my_turn(): auto(r)
		for i in r.said: if i > 0 and r.said[i][0] in r.L.QUICK: set_meta("heard", 1)
	ok("онлайн-гра: роздач %d, стан %s" % [r.g.hand_no, r.state], r.g.hand_no > 3)
	var sum := 0
	for p in r.g.ps: sum += p.chips + p.total
	ok("фішки цілі", sum == 6000)
	ok("чути фразу гостя", has_meta("heard"))
	ok("гравець вийшов, грає бот", r.g.ps.filter(func(p): return p.name.ends_with("(бот)")).size() == 1)
	await wait(12)
func tjoin() -> void:
	Engine.time_scale = 12
	var quits := "quits" in OS.get_cmdline_user_args()
	var r: Node = m.room
	m.ui.opts.name = "Друг"
	if quits: r.join("127.0.0.1")
	else:
		r.friends()
		var t1 := Time.get_ticks_msec()
		while r.found.is_empty() and Time.get_ticks_msec() - t1 < 8000: await get_tree().process_frame
		ok("стіл знайдено в мережі: %s" % [r.found], r.found.size() > 0)
		r.join("127.0.0.1")
	var t0 := Time.get_ticks_msec()
	var hands := 0
	while Time.get_ticks_msec() - t0 < 34000:
		await get_tree().process_frame
		if r.view.size():
			hands = maxi(hands, r.view.hand)
			check(r)
			ok("рушія в клієнта немає", r.g == null) if hands == 1 and not has_meta("g") else null
			set_meta("g", 1)
		if r.my_turn(): auto(r)
		if hands >= 1 and not quits and not has_meta("echo"):
			if r.view.ps[r.view.me].out: print("вибув до фрази")
			r.speak(randi() % 6)
			if r.said.has(r.view.me): set_meta("echo", r.said[r.view.me][0])
		if quits and hands >= 2: break
		if r.state in ["friends", "over"]: break
	if not quits: ok("гість бачить свою фразу: %s" % get_meta("echo", "-"), has_meta("echo"))
	ok("клієнт: роздач %d, стан %s, розкриття бачив %s" % [hands, r.state, has_meta("shown")], hands >= 2)
	r.stop()

func photo() -> void: ## знімає персонажів: full на весь зріст, інакше портрет. ids=Заєць,Лис
	var w: SubViewport = load("res://scripts/studio.gd").new()
	add_child(w)
	m.view.render_target_update_mode = SubViewport.UPDATE_DISABLED
	var full := "full" in OS.get_cmdline_user_args()
	w.size = Vector2i(420, 540) if full else Vector2i(256, 256) if "ico" in OS.get_cmdline_user_args() else Vector2i(384, 384)
	w.shot(full)
	var all: Dictionary = load("res://scripts/cast.gd").ALL
	for a in OS.get_cmdline_user_args(): if a.begins_with("ids="): for q in a.substr(4).split(","):
		var who: String = all.keys().filter(func(k): return all[k].id == q)[0]
		w.wear(who, true)
		for i in 3: await RenderingServer.frame_post_draw
		if "ico" in OS.get_cmdline_user_args(): w.get_texture().get_image().save_png("%s/%s.png" % [out, q])
		else: w.get_texture().get_image().save_png("%s/%s%s.png" % [out, q, "_full" if full else ""])
func press_text(s: String) -> void:
	var b: Array = m.ui.panel.find_children("*", "Button", true, false).filter(func(x): return x.text.begins_with(s))
	await click(b[0].get_global_rect().get_center())
	await wait(.25)
func press_who(s: String) -> void:
	var b: Array = m.ui.panel.find_children("*", "Button", true, false).filter(func(x): return x.has_meta("who") and x.get_meta("who") == s)
	await click(b[0].get_global_rect().get_center())
	await wait(.1)
func choose() -> void: ## вибір персонажів справжніми клацами, далі стіл з обраними
	var r: Node = m.room
	m.ui.opts.face = "Лис"
	m.ui.opts.foes = []
	r.lobby()
	await wait(.3)
	await snap("c0menu")
	await press_text("Персонажі")
	await press_who("Диявол")
	ok("обрано себе", r.my_face() == "Диявол")
	await wait(1.2)
	await snap("c1me")
	await press_text("Суперники")
	var want := ["Клоун", "Лікар", "Сова", "Жаба", "Гарбуз"]
	for k in want: await press_who(k)
	await press_who("Кіт")
	ok("суперників рівно п'ять", r.foes() == want)
	await snap("c2foes")
	await press_text("Готово")
	await press_text("Грати з ботами")
	ok("за столом саме вони", r.g.ps.map(func(p): return p.mask) == ["Диявол"] + want)
	await wait(2.5)
	await snap("c3table")
	r.friends()
	await wait(.3)
	await press_text("Персонаж")
	await wait(1.2) # пошук столів не має падати на цьому екрані
	await press_text("Готово")
	ok("назад до друзів", r.state == "friends")
	var ms := []
	for k in r.CAST.ALL: # кожен завантажується й сідає
		var t0 := Time.get_ticks_msec()
		r.tab.seat_all([{"mask": k}, {"mask": k}], 0)
		ms.append(Time.get_ticks_msec() - t0)
		await get_tree().process_frame
	ok("усі %d сідають, найдовше %d мс" % [ms.size(), ms.max()], true)
	r.idle = false
	r.lobby()
	print("CHOOSE помилок: ", bad)
func talk() -> void: ## репліки, швидкі фрази, підсвітка переможної руки
	var r: Node = m.room
	m.ui.opts.foes = ["Кіт", "Робот", "Клоун", "Диявол", "Ведмідь"]
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.4)
	await click(r.over.find_children("*", "Button", true, false).filter(func(x): return x.text == "Сказати [T]")[0].get_global_rect().get_center())
	ok("список фраз відкрито", r.quick.visible)
	await wait(.2)
	await snap("k1quick")
	await click(r.quick.get_child(1).get_global_rect().get_center())
	ok("фразу сказано", r.said.has(0) and r.said[0][0] == r.L.QUICK[1] and not r.quick.visible)
	r.said = {}
	await key(KEY_3)
	ok("не частіше ніж раз на півтори секунди", not r.said.has(0))
	for i in range(1, 6): r.talk(i, r.L.SAY[r.g.ps[i].mask][i % 4 + 1])
	for i in r.said: r.said[i][1] += 60.0 # на прихованому екрані кадри повільні
	await wait(.6)
	await snap("k2say")
	r.said = {}
	r.g.board = [48, 21, 34, 7, 42]
	for i in [2, 4]: r.g.ps[i].folded = true
	r.g.ps[0].cards = [1, 9]
	r.g.ps[1].cards = [49, 20]
	r.g.ps[3].cards = [50, 0]
	r.g.ps[5].cards = [4, 16]
	for i in 6: r.g.ps[i].total = 20
	var w: Array = r.g.award()
	r.push([["win", w]])
	ok("п'ять карт підсвічено", r.tab.shine.size() == 5)
	r.tell(w[0].who[0], r.L.SAY[r.g.ps[w[0].who[0]].mask][3])
	for i in r.said: r.said[i][1] += 60.0
	await wait(1.4)
	await snap("k3win")
	m.ui.opts.talk = false
	r.said = {}
	r.talk(1, "а")
	ok("репліки вимикаються", r.said.is_empty())
	print("TALK помилок: ", bad)
func keeps() -> void: ## збереження столу, прискорення після пасу, підказка шансів, карти зблизька
	var r: Node = m.room
	r.bots = 4
	r.think = .1
	Engine.time_scale = 6
	r.solo()
	while r.g.hand_no < 3 and r.state == "play":
		await get_tree().process_frame
		if r.my_turn():
			if r.g.hand_no == 2 and not has_meta("odds"):
				var t0 := Time.get_ticks_msec()
				while r.odds < 0 and Time.get_ticks_msec() - t0 < 4000: await get_tree().process_frame
				ok("шанс пораховано: %d%%" % r.odds, r.odds > 0 and r.odds <= 100)
				set_meta("odds", 1)
			ok("звичайний темп", r.pace() == 1.0) if not r.g.ps[0].folded else null
			var pas: bool = r.view.legal.call > 0
			r.press("fold" if pas else "call")
			var no: int = r.g.hand_no
			while pas and r.g.hand_no == no and not r.g.ps[0].folded: await get_tree().process_frame
			if pas: ok("після пасу швидше", r.pace() < .5)
	var k: Dictionary = r.kept()
	ok("стіл записано", k.size() == 4 and k.hand == 2)
	var chips: Array = k.ps.map(func(p): return p.chips)
	var faces: Array = k.ps.map(func(p): return p.mask)
	r.lobby()
	await wait(1.5)
	await snap("s1menu")
	r.think = 99.0
	await press_text("Продовжити")
	ok("той самий стіл", r.state == "play" and r.g.ps.map(func(p): return p.mask) == faces)
	while r.g.hand_no < 3: await get_tree().process_frame
	ok("ті самі фішки й роздача", r.g.hand_no == 3 and r.g.ps.map(func(p): return p.chips + p.total) == chips)
	Engine.time_scale = 1
	r.g.board = [44, 41, 38, 51, 36]
	r.g.ps[0].cards = [43, 46]
	r.g.ps[0].folded = false
	r.show_view(r.snapshot(0), [])
	await wait(2.5)
	await snap("s2cards")
	r.finale(false, "")
	ok("після кінця запис стерто", r.kept().is_empty())
	var f := FileAccess.open(r.keep, FileAccess.WRITE)
	f.store_string("[t]\nps=5\nbutton=\"a\"")
	f.close()
	r.lobby()
	ok("зіпсований запис не заважає", r.kept().is_empty())
	r.forget()
	print("KEEPS помилок: ", bad)
func rooms() -> void: ## кімнати клацами, досягнення на підкладених роздачах
	var r: Node = m.room
	var n: int = r.Table.ROOMS.size()
	m.ui.opts.room = "Червона"
	for i in n:
		await press_text("Кімната")
		await wait(.6)
		await snap("m%d" % i)
	ok("по колу назад до червоної", m.ui.opts.room == "Червона" and m.view.get_children().filter(func(x): return x is Node3D and not x is Camera3D).size() == 1)
	var f: RefCounted = load("res://scripts/feats.gd").new()
	f.st = m.stats.duplicate(true)
	var P := func(cards: Array, chips := 500, bet := 0): return {"name": "", "mask": "Диявол", "chips": chips, "bet": bet, "cards": cards, "folded": false, "out": false, "last": ""}
	var v := {"me": 0, "ps": [P.call([1, 9]), P.call([-1, -1])], "board": [44, 21, 34]}
	f.sit()
	f.see(v, ["deal"], false, 1)
	ok("чужий банк нічого не дає", f.see(v, ["win", [{"sum": 50, "who": [1], "name": ""}]], false, 1).is_empty())
	ok("вибив не я", f.see(v, ["out", 1], false, 1).is_empty())
	ok("блеф", f.see(v, ["win", [{"sum": 50, "who": [0], "name": ""}]], false, 1) == ["first", "bluff"])
	ok("двічі не дається", f.see(v, ["win", [{"sum": 50, "who": [0], "name": ""}]], false, 1).is_empty())
	v.board = [0, 4, 21, 2, 3]
	v.ps[0].cards = [1, 9]
	v.ps[0].last = "олл-ін"
	f.see(v, ["act", 0, "raise", true], false, 1)
	var a: Array = f.see(v, ["win", [{"sum": 3200, "who": [0], "name": "Каре"}]], false, 1)
	a.sort()
	ok("каре, олл-ін, куш і серія", a == ["allin", "flush", "full", "pot", "quads", "streak"])
	ok("вибито Диявола", f.see(v, ["out", 1], false, 1) == ["kick", "devil"])
	v.ps[0].chips = 90
	f.see(v, ["deal"], false, 2)
	ok("стіл із попелу проти хитрих", f.see(v, ["over", 0], false, 2) == ["win", "ash", "sly"])
	for i in 10: a = f.see(v, ["deal"], true, 1)
	ok("десять роздач із друзями", a == ["friends"])
	ok("статистика: %s" % f.st, f.st.hands == 12 and f.st.won == 3 and f.st.pot == 3200 and f.st.best == 7)
	m.stats.merge(f.st, true)
	r.trophies()
	await wait(.4)
	await snap("m_feats")
	m.stats.done.clear()
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.2)
	r.g.board = [48, 21, 34, 7, 42]
	r.g.ps[0].cards = [49, 20]
	for i in 6: r.g.ps[i].total = 20
	for i in range(1, 6): r.g.ps[i].cards = [[1, 9], [2, 10], [3, 14], [0, 13], [5, 11]][i - 1]
	r.push([["win", r.g.award()]])
	ok("досягнення спливло", r.toast.size() == 1)
	while r.toast.size() and r.toast[0][2] == 0.0: await get_tree().process_frame
	await wait(1.5)
	if r.toast.is_empty(): r.toast.append(["Перший банк", "Виграй роздачу", 0.0])
	for i in 4: # кадри на прихованому екрані повільні: тримаємо напис посередині показу
		r.toast[0][2] = Time.get_ticks_msec() / 1000.0 + 3.0
		await RenderingServer.frame_post_draw if DisplayServer.get_name() != "headless" else get_tree().process_frame
		print("напис: черга ", r.toast.size(), " лишилось ", r.toast[0][2] - Time.get_ticks_msec() / 1000.0 if r.toast.size() else 0.0)
	if DisplayServer.get_name() != "headless": get_viewport().get_texture().get_image().save_png("%s/m_toast2.png" % out)
	await snap("m_toast")
	r.push([["over", 0]])
	ok("здобуте видно на фінальному екрані", m.ui.panel.find_children("*", "Label", true, false).any(func(x): return "Остання рука" in x.text and "Проти всіх" in x.text))
	await wait(.3)
	await snap("m_final")
	print("ROOMS помилок: ", bad)
func tells() -> void: ## звички ботів, нотатник, шанси при олл-іні
	var r: Node = m.room
	ok("звичка є в усіх 26", r.CAST.ALL.keys().all(func(k): return r.L.TIC.has(r.L.TELL.get(k, ""))))
	var a: Array = r.H.chances([[48, 49], [44, 45]], [])
	ok("тузи проти королів %.2f" % a[0], a[0] > .77 and a[0] < .87)
	a = r.H.chances([[48, 49], [44, 45]], [0, 5, 22, 27])
	ok("два аути з 44", is_equal_approx(a[1], 2.0 / 44))
	var ms := Time.get_ticks_msec()
	r.H.chances([[48, 49], [44, 45], [1, 9], [2, 10], [3, 14], [20, 24]], [6, 31, 38])
	print("шанси шістьох на флопі, мс ", Time.get_ticks_msec() - ms)
	m.ui.opts.foes = ["Лис", "Сова", "Вовк", "Черниця", "Щур"]
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.2)
	var g: RefCounted = r.g
	# як часто смикаються: блеф і без блефу
	var n := [0, 0]
	r.skill = 1
	for i in 2000: for b in 2: if r.slip(1, b == 1): n[b] += 1
	ok("смикаються: блеф %d, без блефу %d з 2000" % [n[1], n[0]], n[1] > 1450 and n[0] < 340)
	ok("гравець не смикається", not r.slip(0, true))
	r.bluffs = []
	var it := {}
	for i in range(1, 6):
		r.push([["act", i, "raise", true, true]])
		it[i] = r.tab.seats[i].man
	ok("у кожного своя звичка", range(1, 6).all(func(i): return it[i].tic == r.L.TELL[g.ps[i].mask]))
	if DisplayServer.get_name() != "headless":
		for i in it: it[i].calm = true
		await snap("n1calm")
		for i in it:
			it[i].calm = false
			it[i].set_process(false)
			it[i].tic_t = .62
			for k in 12:
				it[i].tic_t += .01
				it[i]._process(.01)
			for l in it[i].lids: l.visible = l.visible or it[i].tic == "blink"
		await snap("n2tics")
		for i in it: it[i].set_process(true)
	r.push([["board"]])
	ok("на новій вулиці звичка минає", range(1, 6).all(func(i): return it[i].tic == ""))
	# олл-ін утрьох
	g.board = [0, 21, 34, 27]
	for i in 6: g.ps[i].folded = not i in [0, 1, 4]
	for q in [[0, [48, 49]], [1, [44, 45]], [4, [32, 33]]]:
		g.ps[q[0]].cards = q[1]
		g.ps[q[0]].total = 1500
		g.ps[q[0]].chips = 0
	g.reveal = true
	r.push([["reveal"]])
	while r.chance.is_empty(): await get_tree().process_frame
	ok("шанси всіх: %s" % r.chance, r.chance.size() == 3 and absf(r.chance[0] + r.chance[1] + r.chance[4] - 1) < .001 and r.chance[4] > .8)
	ok("серце б'ється", r.heart)
	m.ui.opts.odds = false
	var seen: bool = "шанс 5%" in r.odds_text()
	while r.tense < 1: await get_tree().process_frame
	await wait(.8)
	await snap("n3allin")
	g.board.append(50)
	r.push([["board"]])
	var w: Array = g.award()
	r.push([["win", w], ["note", 4]])
	ok("рівер, прочитаний блеф", ["river", "read"].all(func(k): return k in m.stats.done) and m.stats.notes == ["Черниця"])
	ok("серце вщухло", not r.heart and r.chance.is_empty())
	ok("шанси при олл-іні не залежать від підказки", seen)
	r.toast = r.toast.filter(func(q): return "Звичку" in q[0])
	ok("напис про звичку", r.toast.size() == 1)
	m.mpos = r.over.at(r.tab.head_pos(4)).max(Vector2(0, 78)) - Vector2(0, 30)
	for i in 6:
		if r.toast.size(): r.toast[0][2] = Time.get_ticks_msec() / 1000.0 + 3.0
		await get_tree().process_frame
	await snap("n4note")
	r.push([["note", 4]])
	ok("двічі не записує", m.stats.notes.size() == 1)
	m.ui.opts.face = "Черниця"
	r.lobby()
	r.pick(func(): r.lobby(), true)
	await wait(1)
	await snap("n5pick")
	r.trophies()
	await wait(.3)
	await snap("n6feats")
	r.rules()
	await wait(.3)
	await snap("n7rules")
	print("TELLS помилок: ", bad)
func hold_btn(b: MouseButton, down: bool, p := Vector2(1200, 500)) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = b
	e.pressed = down
	e.position = get_window().get_final_transform() * p
	e.global_position = e.position
	Input.parse_input_event(e)
	for i in 4: await get_tree().process_frame
func up() -> bool: # чи дивиться моя карта лицем до камери
	var n: Node3D = m.room.tab.cards["p0_0"].n
	return n.global_basis.z.normalized().dot((m.cam.global_position - n.global_position).normalized()) > .7
func peek() -> void: ## свої карти сорочкою догори, доки їх не піднято
	var r: Node = m.room
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(3)
	ok("спершу закриті", not up() and not r.open_hand() and not r.looked)
	await snap("p1down")
	await hold_btn(MOUSE_BUTTON_RIGHT, true)
	await wait(1)
	ok("права кнопка піднімає", up() and r.looked)
	await snap("p2up")
	await hold_btn(MOUSE_BUTTON_RIGHT, false)
	await wait(1)
	ok("відпустив, лягли", not up())
	await snap("p3again")
	var c: Vector2 = r.over.at(r.tab.own_spot())
	await hold_btn(MOUSE_BUTTON_LEFT, true, c)
	await wait(1)
	ok("ліва на картах піднімає", up())
	await hold_btn(MOUSE_BUTTON_LEFT, false, c)
	await hold_btn(MOUSE_BUTTON_LEFT, true, Vector2(1200, 300))
	await wait(1)
	ok("ліва повз карти нічого не робить", not up())
	await hold_btn(MOUSE_BUTTON_LEFT, false, Vector2(1200, 300))
	key(KEY_V, 1.2)
	await wait(.9)
	ok("V піднімає", up())
	await wait(1.4)
	ok("V відпущено", not up())
	m.ui.opts.peek = false
	await wait(1)
	ok("налаштування тримає відкритими", up())
	m.ui.opts.peek = true
	r.g.board = [48, 21, 34, 7, 42]
	r.g.reveal = true
	r.show_view(r.snapshot(0), [])
	await wait(1.2)
	ok("на розкритті догори", up() and r.open_hand())
	await snap("p4show")
	r.g.reveal = false
	r.g.ps[0].folded = true
	r.show_view(r.snapshot(0), [])
	await hold_btn(MOUSE_BUTTON_RIGHT, true)
	ok("після пасу нема що дивитися", not r.tab.peek)
	await hold_btn(MOUSE_BUTTON_RIGHT, false)
	r.settings()
	await wait(.3)
	await snap("p5set")
	r.rules()
	await wait(.3)
	await snap("p6rules")
	print("PEEK помилок: ", bad)
func reasons() -> void: ## чому виграв саме він, і шпаргалка комбінацій
	var r: Node = m.room
	m.ui.opts.foes = ["Лис", "Сова", "Вовк", "Черниця", "Щур"]
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.6)
	key(KEY_TAB)
	await wait(.4)
	ok("Tab відкриває шпаргалку", r.combos.visible)
	r.g.board = [28, 29, 12, 3, 26]
	r.g.ps[0].cards = [48, 49]
	r.show_view(r.snapshot(0), [])
	await hold_btn(MOUSE_BUTTON_RIGHT, true)
	await wait(.6)
	await snap("c1combos")
	await hold_btn(MOUSE_BUTTON_RIGHT, false)
	key(KEY_TAB)
	await wait(.4)
	ok("Tab закриває", not r.combos.visible)
	# у мене тузи, у Лиса дев'ятки й королі з дошкою: дві пари на дошці
	r.g.board = [28, 45, 13, 3, 22]
	for i in 6:
		r.g.ps[i].folded = not i in [0, 1, 3]
		r.g.ps[i].total = 200
	r.g.ps[1].cards = [44, 30]
	r.g.ps[3].cards = [33, 36]
	var w: Array = r.g.award()
	r.push([["win", w]])
	ok("пояснення: " + r.why, r.why == "Дві пари: королі й дев'ятки. Це сильніше, ніж пара тузів")
	await wait(1.4)
	await snap("c2why")
	print("REASONS помилок: ", bad)
func tone(hz: float, sec: float, from := 0.0, rate := 48000.0) -> PackedVector2Array:
	var a := PackedVector2Array()
	for i in int(sec * rate): a.append(Vector2.ONE * sin(TAU * hz * (from + i / rate)) * .4)
	return a
func mic() -> void: ## стиснення, пороги, екран мікрофона
	var r: Node = m.room
	var V: Node = r.voice
	ok("мікрофон закрито в меню", not V.on)
	var st := [0, 0]
	var err := 0.0
	var pw := 0.0
	var ms := Time.get_ticks_usec()
	for k in 25: # секунда мовоподібного сигналу
		var f := PackedFloat32Array()
		for i in V.PART:
			var t: float = (k * V.PART + i) / 16000.0
			f.append((sin(TAU * 180 * t) * .3 + sin(TAU * 720 * t) * .2 + sin(TAU * 2100 * t) * .08) * (.6 + .4 * sin(TAU * 4 * t)))
		var d: PackedByteArray = V.pack(f, st)
		var o: PackedVector2Array = V.unpack(d)
		for i in V.PART:
			err += pow(o[i].x - f[i] * 32000 / 32768.0, 2)
			pw += f[i] * f[i]
	print("секунда голосу: стиснути й розгорнути, мс ", (Time.get_ticks_usec() - ms) / 1000.0, ", байтів ", V.SIZE * 25)
	ok("шум стиснення %.1f дБ" % (10 * log(pw / err) / log(10)), pw / err > 100)
	m.ui.opts.mic = "open"
	V.probe = true
	await get_tree().process_frame
	await get_tree().process_frame
	ok("перевірка відкриває мікрофон", V.on)
	V.got = {}
	var q := PackedVector2Array()
	q.resize(48000)
	V.feed(q, 48000)
	ok("тишу не шле", V.got.is_empty())
	V.feed(tone(200, 1), 48000)
	ok("секунда звуку: %d пакетів" % V.got.get(0, 0), V.got.get(0, 0) in [24, 25])
	V.got = {}
	V.feed(tone(200, 1, 0, 44100), 44100)
	ok("44,1 кГц теж: %d" % V.got.get(0, 0), V.got.get(0, 0) in [24, 25, 26])
	V.panel(func(): r.lobby())
	V.level = .7
	await get_tree().process_frame
	await snap("v1panel")
	await press_text("Назад")
	await get_tree().process_frame
	await get_tree().process_frame
	ok("після виходу закрито", not V.on and V.mouths.is_empty())
	r.settings()
	await wait(.3)
	await snap("v2settings")
	r.bots = 3
	r.solo()
	await wait(1)
	ok("з ботами мікрофон закрито", not V.on)
	print("MIC помилок: ", bad)
func vhost() -> void: ## голос через мережу: господар і двоє гостей (vjoin, vjoin loud)
	var r: Node = m.room
	r.think = 99.0
	m.ui.opts.mic = "open"
	m.ui.opts.name = "Господар"
	r.host()
	r.bots = 2
	while r.list.size() < 3: await wait(.1)
	r.start_online()
	await wait(2)
	var V: Node = r.voice
	ok("за столом із друзями мікрофон відкрито", V.on)
	var shot := false
	for k in 70 if DisplayServer.get_name() == "headless" else 16:
		V.feed(tone(200, .1, k * .1), 48000)
		if V.talks(2) > 0 and V.talks(1) > 0 and not shot and k > 5:
			shot = true
			await snap("v3talk")
		await wait(.1)
	ok("господар чує обох: %s" % V.got, V.got.get(1, 0) > 30 and V.got.get(2, 0) > 30 and not V.got.has(0))
	ok("голова рухалася", shot)
	ok("звук іде з місця за столом", V.mouths.has(1) and V.mouths[1].p is AudioStreamPlayer3D and V.mouths[1].p.global_position.distance_to(r.tab.head_pos(1)) < .4)
	await wait(1.5)
	ok("замовкли", V.talks(1) == 0)
	r.lobby()
	await wait(.3)
	ok("встав, мікрофон закрито", not V.on and V.mouths.is_empty())
	print("VHOST помилок: ", bad)
func vjoin() -> void:
	var r: Node = m.room
	var V: Node = r.voice
	m.ui.opts.name = "Друг"
	m.ui.opts.mic = "key"
	r.join("127.0.0.1")
	var t0 := Time.get_ticks_msec()
	while r.view.is_empty() and Time.get_ticks_msec() - t0 < 30000: await wait(.1)
	await wait(1.5)
	V.feed(tone(300, .5), 48000)
	ok("без кнопки не шле", not V.sending)
	var e := InputEventKey.new()
	e.physical_keycode = KEY_B
	e.keycode = KEY_B
	e.pressed = true
	Input.parse_input_event(e)
	await get_tree().process_frame
	await get_tree().process_frame
	ok("B вмикає", V.sending)
	for k in 350 if "long" in OS.get_cmdline_user_args() else 70: # long: господар малює на повільному прихованому екрані
		if not V.seated(): break
		V.feed(tone(300, .1, k * .1), 48000)
		await wait(.1)
	var me: int = r.view.me if r.view.size() else -1
	ok("гість %d чує інших: %s" % [me, V.got], V.got.size() == 2 and not V.got.has(me) and V.got.values().min() > 25)
	print("VJOIN помилок: ", bad)
	await wait(4)
func sing(kind: String, sec: float) -> PackedFloat32Array: # штучні голоси, 16 кГц: гармоніки з обвідною
	var a := PackedFloat32Array()
	var ph := 0.0
	for i in int(sec * 16000):
		var x := i / 16000.0
		var hz := 130.0 + 14 * sin(TAU * .7 * x)
		var amp := .13 * (.65 + .35 * sin(TAU * 4.1 * x + sin(x * 3)))
		match kind:
			"shout": amp = .55
			"laugh":
				hz = 190
				amp = .22 * pow(maxf(0, sin(TAU * 4.7 * x)), 1.5)
			"wow": if x > sec - .7: hz = 235.0
			"woman": hz = 215 + 25 * sin(TAU * .9 * x)
		ph += TAU * hz / 16000
		a.append(randf_range(-1, 1) * .045 if kind == "whisper" else (sin(ph) + .5 * sin(ph * 2) + .3 * sin(ph * 3)) * amp + randf_range(-1, 1) * .003)
	return a
func judge(kind: String, sec: float) -> Array:
	var M: RefCounted = m.room.voice.Mood.new()
	var a := sing(kind, sec)
	var o := []
	for i in range(0, a.size() - 639, 640):
		var k: String = M.hear(a.slice(i, i + 640))
		if k != "" and not k in o: o.append(k)
	return o
func moods() -> void: ## емоції від голосу
	seed(3)
	var M = m.room.voice.Mood
	for hz in [95, 130, 220, 330]:
		var f := PackedFloat32Array()
		for i in 640: f.append(sin(TAU * hz * i / 16000.0) * .3 + sin(TAU * hz * 2 * i / 16000.0) * .15)
		ok("висота %d Гц: %.0f" % [hz, M.pitch(f)], absf(M.pitch(f) - hz) < hz * .08)
	for q in [["calm", []], ["woman", []], ["shout", ["shout"]], ["laugh", ["laugh"]], ["whisper", ["whisper"]], ["wow", ["wow"]]]:
		var o := judge(q[0], 4.0)
		ok("%s: %s" % [q[0], o], o == q[1])
	var f := sing("calm", 1)
	var U: RefCounted = M.new()
	var ms := Time.get_ticks_usec()
	for i in 25: U.hear(f.slice(i * 640, i * 640 + 640))
	print("секунда голосу, мс ", (Time.get_ticks_usec() - ms) / 1000.0)
	# за столом: боти слухають лише з дозволу
	var r: Node = m.room
	var V: Node = r.voice
	m.ui.opts.mic = "open"
	m.ui.opts.foes = ["Лис", "Сова", "Вовк", "Черниця", "Щур"]
	r.bots = 5
	r.think = 99.0
	r.solo()
	await wait(2.4)
	ok("без дозволу закрито", not V.on)
	m.ui.opts.mic_bots = true
	await get_tree().process_frame
	await get_tree().process_frame
	ok("з дозволом слухає", V.on and V.alone())
	V.got = {}
	for x in sing("shout", .6): V.feed(PackedVector2Array([Vector2(x, x)]), 16000)
	ok("крик почуто", V.feels(0) == "shout")
	ok("боти здригнулися", range(1, 6).all(func(i): return r.tab.seats[i].man.feeling == "scare"))
	ok("звук нікуди не пішов", V.got.is_empty())
	# вигляд: кожен зі своєю емоцією
	var ks := ["shout", "glad", "whisper", "wow", "scare"]
	for i in 5:
		V.felt[i + 1] = [["shout", "laugh", "whisper", "wow", "wow"][i], Time.get_ticks_msec() / 1000.0 + 60]
		r.tab.feel(i + 1, ks[i], 60)
	V.felt.erase(5)
	ok("голови звичайного розміру", range(1, 6).all(func(i): return r.tab.seats[i].man.face.scale.y < .5))
	r.said = {}
	await wait(1.2)
	await snap("e1moods")
	V.probe = true
	V.panel(func(): r.lobby())
	V.felt[-1] = ["laugh", Time.get_ticks_msec() / 1000.0 + 60]
	await wait(.3)
	V.level = .6
	await snap("e2panel")
	V.probe = false
	print("MOODS помилок: ", bad)
