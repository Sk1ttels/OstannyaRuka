extends Node
## Голос за столом: мікрофон -> 16 кГц, стиснення вчетверо (IMA ADPCM) -> господар -> решта. Кожного чути з його місця.
## Нічого не записується на диск. Мікрофон увімкнено лише за столом із друзями або на екрані перевірки.
const L = preload("res://scripts/lines.gd")
const Mood := preload("res://scripts/mood.gd")
const RATE := 16000
const PART := 640          # відліків у пакеті: 40 мс
const SIZE := 4 + PART / 2 # прапорці, індекс, передбачення (2 байти), дані
const STEP: Array[int] = [7, 8, 9, 10, 11, 12, 13, 14, 16, 17, 19, 21, 23, 25, 28, 31, 34, 37, 41, 45, 50, 55, 60, 66, 73, 80, 88, 97, 107, 118, 130, 143, 157, 173, 190, 209, 230, 253, 279, 307, 337, 371, 408, 449, 494, 544, 598, 658, 724, 796, 876, 963, 1060, 1166, 1282, 1411, 1552, 1707, 1878, 2066, 2272, 2499, 2749, 3024, 3327, 3660, 4026, 4428, 4871, 5358, 5894, 6484, 7132, 7845, 8630, 9493, 10442, 11487, 12635, 13899, 15289, 16818, 18500, 20350, 22385, 24623, 27086, 29794, 32767]
const NEXT: Array[int] = [-1, -1, -1, -1, 2, 4, 6, 8]
const MODES := {"key": "за кнопкою B", "open": "завжди ввімкнено", "off": "вимкнено"}
var r: Node
var on := false            # мікрофон зараз відкрито
var probe := false         # екран перевірки: чути себе
var fake := false          # тест подає звук сам, справжній мікрофон не чіпаємо
var broken := false        # система не дала мікрофон
var level := 0.0           # гучність мого голосу, 0..1
var sending := false
var hang := 0.0
var part := PackedFloat32Array()
var pos := 0.0             # дробова позиція під час переходу на 16 кГц
var acc := 0.0
var cnt := 0
var enc := [0, 0]          # передбачення, індекс
var mouths := {}           # місце -> {p, play, loud, t, fx, bus}
var mood_l: Label
var meter: ProgressBar      # смужка на екрані перевірки
var got := {}              # місце -> скільки пакетів прийшло (для тестів)

var moods := {}            # місце -> розпізнавач
var felt := {}             # місце -> [настрій, до якої секунди]
func alone() -> bool: return not r.online and r.m.ui.opts.mic_bots and r.state == "play" and not r.view.is_empty() # лише боти слухають
func seated() -> bool: return r.online and r.state in ["play", "over"] and not r.view.is_empty()
func want() -> bool: return r.m.ui.opts.mic != "off" and (seated() or probe or alone())
func _process(dt: float) -> void:
	if want() != on: turn(want())
	level = maxf(0, level - dt * 2.5)
	hang -= dt
	if is_instance_valid(meter):
		meter.value = level
		mood_l.text = "Настрій голосу: " + (Mood.NAMES[feels(-1)] if feels(-1) != "" else "спокійний") if probe else ""
	var key: bool = Input.is_physical_key_pressed(KEY_B) and not get_viewport().gui_get_focus_owner() is LineEdit
	sending = on and (probe or key if r.m.ui.opts.mic == "key" else hang > 0)
	if on and not fake and not broken:
		var n := AudioServer.get_input_frames_available()
		if n > 0: feed(AudioServer.get_input_frames(n), AudioServer.get_input_mix_rate())
	for i in mouths.keys():
		var q: Dictionary = mouths[i]
		q.loud = maxf(0, q.loud - dt * 5)
		q.t -= dt
		if i < r.tab.seats.size() and r.tab.seats[i].man: r.tab.seats[i].man.loud = q.loud
		if q.t < -20 or not (seated() or probe): drop(i)
func turn(x: bool) -> void:
	on = x
	part.clear()
	enc = [0, 0]
	level = 0
	moods = {}
	felt = {}
	if fake: return
	if x and str(r.m.ui.opts.mic_dev) in AudioServer.get_input_device_list(): AudioServer.set_input_device(r.m.ui.opts.mic_dev)
	broken = AudioServer.set_input_device_active(x) != OK and x
func feed(f: PackedVector2Array, rate: float) -> void: # усереднює до 16 кГц і ріже на пакети
	var k := RATE / rate
	var gain: float = r.m.ui.opts.mic_gain * .5
	for v in f:
		acc += v.x + v.y
		cnt += 1
		pos += k
		if pos >= 1:
			pos -= 1
			part.append(clampf(acc / cnt * gain, -1, 1))
			acc = 0
			cnt = 0
			if part.size() == PART:
				ready_part()
				part.clear()
func ready_part() -> void:
	var s := 0.0
	for x in part: s += x * x
	var loud := clampf(sqrt(s / PART) * 6, 0, 1)
	level = maxf(level, loud)
	if loud > .09: hang = .45 # у режимі «завжди» тишу не шлемо
	if r.m.ui.opts.mic == "open": sending = hang > 0
	if not sending: return
	if r.m.ui.opts.mic_mood: mood(-1 if probe else r.view.me, part)
	if alone(): return # звук нікуди не йде
	var d := pack(part, enc)
	d[0] = 1 if r.m.ui.opts.mic_mask else 0
	if probe: say(0, d)
	elif seated():
		if r.g: relay(r.view.me, d)
		else: up.rpc_id(1, d)
# ---------- мережа ----------
@rpc("any_peer", "unreliable_ordered", "call_remote", 2)
func up(d: PackedByteArray) -> void: # місце визначає господар, а не той, хто шле
	if r.g == null or d.size() != SIZE: return
	var id := multiplayer.get_remote_sender_id()
	for i in r.g.ps.size(): if r.g.ps[i].peer == id: relay(i, d)
func relay(i: int, d: PackedByteArray) -> void:
	for j in r.g.ps.size():
		var id: int = r.g.ps[j].peer
		if j == i or id == 0: continue
		if id == 1: say(i, d)
		else: down.rpc_id(id, i, d)
@rpc("authority", "unreliable_ordered", "call_remote", 2)
func down(i: int, d: PackedByteArray) -> void: if seated() and i >= 0 and i < r.view.ps.size() and d.size() == SIZE: say(i, d)
# ---------- відтворення ----------
func say(i: int, d: PackedByteArray) -> void:
	got[i] = got.get(i, 0) + 1
	var vol: float = r.m.ui.opts.voice
	if vol <= 0 or (not probe and not seated()): return
	if not mouths.has(i): mouths[i] = mouth(i)
	var q: Dictionary = mouths[i]
	var f := unpack(d)
	var s := 0.0
	var mono := PackedFloat32Array()
	for v in f:
		s += v.x * v.x
		mono.append(v.x)
	if not probe and r.m.ui.opts.mic_mood: mood(i, mono)
	q.loud = maxf(q.loud, clampf(sqrt(s / PART) * 7, 0, 1))
	q.t = .3
	q.p.volume_db = linear_to_db(vol) + 4
	if q.p is AudioStreamPlayer3D: q.p.global_position = r.tab.head_pos(i) - Vector3(0, .3, 0)
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(q.bus), 0, d[0] & 1)
	var play: AudioStreamGeneratorPlayback = q.play
	var held: int = q.room - play.get_frames_available()
	if held <= 0: # запас 80 мс на нерівну мережу
		var z := PackedVector2Array()
		z.resize(PART * 2)
		play.push_buffer(z)
	if held < RATE * .32 and play.can_push_buffer(PART): play.push_buffer(f) # не накопичувати відставання
func mood(i: int, f: PackedFloat32Array) -> void: ## i = -1 на екрані перевірки
	if not moods.has(i): moods[i] = Mood.new()
	var k: String = moods[i].hear(f)
	if k == "": return
	felt[i] = [k, Time.get_ticks_msec() / 1000.0 + 1.8]
	if i < 0: return
	r.tab.feel(i, "glad" if k == "laugh" else k, 1.8)
	if i == r.view.me and k == "shout": r.tab.gesture(i, "call") # власні руки б'ють по столу
	for j in r.view.ps.size(): # боти чують
		if j == i or not r.is_bot(j) or r.view.ps[j].out: continue
		if k == "shout": r.tab.feel(j, "scare", 1.0)
		elif k == "laugh" and j % 2 == 0: r.later(.35, func(): r.tab.feel(j, "glad", 1.4))
		elif k == "whisper": r.tab.feel(j, "whisper", 1.6)
	r.answer(k)
func feels(i: int) -> String: return felt[i][0] if felt.has(i) and felt[i][1] > Time.get_ticks_msec() / 1000.0 else ""
func mouth(i: int) -> Dictionary:
	var b := "Voice%d" % i
	if AudioServer.get_bus_index(b) < 0:
		AudioServer.add_bus()
		AudioServer.set_bus_name(AudioServer.bus_count - 1, b)
		var pit := AudioEffectPitchShift.new()
		pit.fft_size = AudioEffectPitchShift.FFT_SIZE_1024
		var rev := AudioEffectReverb.new() # невелика кімната
		rev.room_size = .3
		rev.wet = .12
		rev.dry = .95
		for e in [pit, rev]: AudioServer.add_bus_effect(AudioServer.bus_count - 1, e)
	var who: String = r.my_face() if probe else r.view.ps[i].mask
	AudioServer.get_bus_effect(AudioServer.get_bus_index(b), 0).pitch_scale = lerpf(1.0, L.SAY[who][0], .6)
	var s := AudioStreamGenerator.new()
	s.mix_rate_mode = AudioStreamGenerator.MIX_RATE_CUSTOM
	s.mix_rate = RATE
	s.buffer_length = .5
	var p: Node = AudioStreamPlayer.new() if probe or i == r.view.me else AudioStreamPlayer3D.new()
	if p is AudioStreamPlayer3D:
		p.unit_size = 3
		p.panning_strength = 1.4
		p.attenuation_filter_cutoff_hz = 20500
		r.m.view.add_child(p)
	else: add_child(p)
	p.stream = s
	p.bus = b
	p.play()
	var play: AudioStreamGeneratorPlayback = p.get_stream_playback()
	return {"p": p, "play": play, "room": play.get_frames_available(), "loud": 0.0, "t": 0.0, "bus": b}
func drop(i: int) -> void:
	if i < r.tab.seats.size() and r.tab.seats[i].man: r.tab.seats[i].man.loud = 0.0
	mouths[i].p.queue_free()
	mouths.erase(i)
func talks(i: int) -> float: return mouths[i].loud if mouths.has(i) and mouths[i].t > 0 else 0.0
# ---------- стиснення: 4 біти на відлік; кожен пакет самодостатній, тож загублений не псує наступних ----------
static func pack(f: PackedFloat32Array, st: Array) -> PackedByteArray:
	var d := PackedByteArray()
	d.resize(SIZE)
	var p: int = st[0]
	var k: int = st[1]
	d[1] = k
	d.encode_s16(2, p)
	for i in PART:
		var step := STEP[k]
		var e := int(f[i] * 32000) - p
		var c := 0
		if e < 0:
			c = 8
			e = -e
		var x := step >> 3
		if e >= step:
			c |= 4
			e -= step
			x += step
		step >>= 1
		if e >= step:
			c |= 2
			e -= step
			x += step
		step >>= 1
		if e >= step:
			c |= 1
			x += step
		p = clampi(p - x if c & 8 else p + x, -32768, 32767)
		k = clampi(k + NEXT[c & 7], 0, 88)
		d[4 + (i >> 1)] |= c << 4 if i & 1 else c
	st[0] = p
	st[1] = k
	return d
static func unpack(d: PackedByteArray) -> PackedVector2Array:
	var o := PackedVector2Array()
	o.resize(PART)
	var k := mini(d[1], 88)
	var p := d.decode_s16(2)
	for i in PART:
		var c := d[4 + (i >> 1)]
		c = c >> 4 if i & 1 else c & 15
		var step := STEP[k]
		var x := step >> 3
		if c & 4: x += step
		if c & 2: x += step >> 1
		if c & 1: x += step >> 2
		p = clampi(p - x if c & 8 else p + x, -32768, 32767)
		k = clampi(k + NEXT[c & 7], 0, 88)
		o[i] = Vector2.ONE * (p / 32768.0)
	return o
# ---------- екран «Мікрофон» ----------
func panel(back: Callable) -> void:
	var ui: Node = r.m.ui
	var o: Dictionary = ui.opts
	var v: VBoxContainer = ui.open(.8)
	var again := func():
		r.m.conf(true)
		if on: turn(false) # перевідкрити з новими налаштуваннями
		panel(back)
	ui.lab(v, "МІКРОФОН", 56, ui.AMBER)
	ui.lab(v, "Говорити можна за столом із друзями. Краще в навушниках, інакше друзі чутимуть самі себе.", 26)
	ui.btn(v, "Мікрофон: " + MODES[o.mic], func():
		var k := MODES.keys()
		o.mic = k[(k.find(o.mic) + 1) % 3]
		again.call()).custom_minimum_size.x = 620
	var dev: String = o.mic_dev if o.mic_dev in AudioServer.get_input_device_list() else "Default"
	var b: Button = ui.btn(v, "Пристрій: " + ("системний" if dev == "Default" else dev), func():
		var a := AudioServer.get_input_device_list()
		o.mic_dev = a[(a.find(dev) + 1) % a.size()] if a.size() else "Default"
		again.call())
	b.custom_minimum_size.x = 620
	b.clip_text = true
	ui.btn(v, "Мій голос: " + ("як у персонажа" if o.mic_mask else "справжній"), func():
		o.mic_mask = not o.mic_mask
		again.call()).custom_minimum_size.x = 620
	var h: HBoxContainer = r.row(v)
	for q in [["Емоції від голосу: ", "mic_mood"], ["Боти слухають і без друзів: ", "mic_bots"]]: ui.btn(h, q[0] + ("так" if o[q[1]] else "ні"), func():
		o[q[1]] = not o[q[1]]
		again.call()).custom_minimum_size.x = 480
	ui.slider(v, "Мій голос", "mic_gain", .5, 4)
	ui.slider(v, "Голоси друзів", "voice", 0, 1.5)
	ui.btn(v, "Зупинити перевірку" if probe else "Перевірити: почути себе", func():
		probe = not probe
		again.call()).custom_minimum_size.x = 620
	var bar := ProgressBar.new()
	bar.custom_minimum_size = Vector2(620, 26)
	bar.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	bar.show_percentage = false
	bar.max_value = 1
	bar.add_theme_stylebox_override("background", ui.style("140c0aee", "3a2a1a", 2, 0))
	bar.add_theme_stylebox_override("fill", ui.style("ffc060", "ffc060", 0, 0))
	v.add_child(bar)
	mood_l = ui.lab(v, "", 28, ui.AMBER)
	meter = bar
	ui.btn(v, "Назад", func():
		probe = false
		r.m.conf(true)
		back.call())
