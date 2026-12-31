extends RefCounted
## Настрій голосу з гучності, висоти й ритму. Слів не розпізнає, лише манеру: крик, сміх, шепіт, подив
const NAMES := {"shout": "кричить", "laugh": "сміється", "whisper": "шепоче", "wow": "дивується"}
var t := 0                 # номер шматка по 40 мс
var calm_until := 0        # не частіше ніж раз на півтори секунди
var usual := 0.0           # звична висота голосу людини, Гц
var voiced := 0
var loud_n := 0
var quiet_n := 0
var high_n := 0
var top := 0.0             # останній пік гучності
var down := true
var peaks := []            # коли були сплески сміху
func hear(f: PackedFloat32Array) -> String: ## 640 відліків, 16 кГц -> назва настрою або ""
	t += 1
	var s := 0.0
	var cross := 0
	for i in f.size():
		s += f[i] * f[i]
		if i and (f[i] > 0) != (f[i - 1] > 0): cross += 1
	var v := sqrt(s / f.size())
	var hz := pitch(f) if v > .02 else 0.0
	loud_n = loud_n + 1 if v > .24 else 0
	quiet_n = quiet_n + 1 if v > .006 and v < .05 and hz == 0 and cross > 90 else maxi(0, quiet_n - 2)
	if hz > 0:
		var high := usual > 0 and voiced > 25 and hz > usual * 1.45 and v > .025
		high_n = high_n + 1 if high else maxi(0, high_n - 2)
		usual = hz if usual == 0 else lerpf(usual, hz, .01 if high else .04) # до нового голосу поволі звикає
		voiced += 1
	else: high_n = maxi(0, high_n - 1)
	# сміх: рівні короткі сплески з майже повною тишею між ними
	top = maxf(top * .93, v)
	if down and v > .05 and v > top * .7:
		down = false
		if peaks.size() and t - peaks[-1] > 9: peaks.clear()
		peaks.append(t)
	elif v < top * .3: down = true
	if peaks.size() > 5: peaks.pop_front()
	var laugh := false
	if peaks.size() == 5 and peaks[-1] == t:
		var gaps := range(4).map(func(i): return peaks[i + 1] - peaks[i])
		laugh = gaps.min() >= 3 and gaps.max() - gaps.min() <= 2
	if t < calm_until: return ""
	var o := "laugh" if laugh else "shout" if loud_n >= 7 else "wow" if high_n >= 6 else "whisper" if quiet_n >= 14 else ""
	if o != "":
		calm_until = t + 38
		loud_n = 0
		quiet_n = 0
		high_n = 0
		peaks.clear()
	return o
static func pitch(f: PackedFloat32Array) -> float: # автокореляція на 4 кГц, 80-500 Гц; 0 = шум
	var a := PackedFloat32Array()
	for i in range(0, f.size() - 3, 4): a.append((f[i] + f[i + 1] + f[i + 2] + f[i + 3]) * .25)
	var n := a.size() - 50
	var z := 0.0
	for i in n: z += a[i] * a[i]
	if z < .0001: return 0.0
	var c := PackedFloat32Array()
	var best := 0.0
	for lag in range(8, 51):
		var x := 0.0
		var y := .000001
		for i in n:
			x += a[i] * a[i + lag]
			y += a[i + lag] * a[i + lag]
		c.append(x / sqrt(z * y))
		best = maxf(best, c[-1])
	if best < .6: return 0.0
	for i in range(1, c.size() - 1): if c[i] > best * .88 and c[i] >= c[i - 1] and c[i] >= c[i + 1]: return 4000.0 / (i + 8) # перша вершина, щоб не взяти октаву нижче
	return 0.0
