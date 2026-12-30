extends RefCounted
## Техаський холдем без ліміту. Тільки правила: ні графіки, ні мережі, ні пауз.
## Карта = число 0..51: ранг c/4+2 (2..14), масть c%4 (чирва, бубна, трефа, піка)

const NAMES := ["Старша карта", "Пара", "Дві пари", "Трійка", "Стрейт", "Флеш", "Фул-хауз", "Каре", "Стрейт-флеш", "Роял-флеш"]
const BLINDS := [10, 15, 25, 40, 60, 100, 150, 250, 400, 600, 1000]
const LEVEL := 8       # роздач на один рівень блайндів
const CHIPS := 1500
var ps := []           # гравці
var rng := RandomNumberGenerator.new()
var deck := []
var board := []
var button := -1
var turn := -1         # чий хід; -1 = торги на цій вулиці скінчено
var cur := 0           # до скількох треба зрівняти
var min_raise := 0
var hand_no := 0
var sb := 10
var bb := 20
var reveal := false    # усі в олл-іні або розкриття: карти видно всім

func setup(list: Array, sd := -1) -> void: ## list: [{name, mask, bot}]
	if sd < 0: rng.randomize()
	else: rng.seed = sd
	ps = []
	for q in list:
		var p: Dictionary = q.duplicate()
		p.merge({"chips": CHIPS, "cards": [], "bet": 0, "total": 0, "folded": true, "out": false, "acted": false, "last": ""}, true)
		ps.append(p)
	button = rng.randi() % ps.size()
	hand_no = 0

func alive() -> Array: return range(ps.size()).filter(func(i): return not ps[i].out)
func left() -> Array: return range(ps.size()).filter(func(i): return not ps[i].out and not ps[i].folded)
func can() -> Array: return left().filter(func(i): return ps[i].chips > 0)
func pot() -> int:
	var n := 0
	for p in ps: n += p.total
	return n
func after(i: int) -> int: # наступний живий гравець
	for k in ps.size():
		i = (i + 1) % ps.size()
		if not ps[i].out: return i
	return i
func put(i: int, n: int) -> int:
	n = mini(n, ps[i].chips)
	ps[i].chips -= n
	ps[i].bet += n
	ps[i].total += n
	return n

func start_hand() -> void:
	sb = BLINDS[mini(hand_no / LEVEL, BLINDS.size() - 1)]
	bb = sb * 2
	hand_no += 1
	button = after(button)
	deck = range(52)
	for i in range(51, 0, -1):
		var j := rng.randi() % (i + 1)
		var x: int = deck[i]
		deck[i] = deck[j]
		deck[j] = x
	board = []
	reveal = false
	for p in ps:
		p.cards = [] if p.out else [deck.pop_back(), deck.pop_back()]
		p.bet = 0
		p.total = 0
		p.folded = p.out
		p.acted = false
		p.last = ""
	var s := button if alive().size() == 2 else after(button) # удвох малий блайнд ставить дилер
	var b := after(s)
	put(s, sb)
	put(b, bb)
	ps[s].last = "малий блайнд"
	ps[b].last = "великий блайнд"
	cur = bb
	min_raise = bb
	seek(b)

func needs(i: int) -> bool: # чи має цей гравець ще щось вирішити
	var p: Dictionary = ps[i]
	if p.out or p.folded or p.chips <= 0: return false
	if can().size() > 1: return p.bet < cur or not p.acted
	var top := 0
	for k in left(): if k != i: top = maxi(top, ps[k].bet)
	return p.bet < top
func seek(i: int) -> void:
	turn = -1
	if left().size() < 2: return
	for k in ps.size():
		i = (i + 1) % ps.size()
		if needs(i):
			turn = i
			return

func legal(i: int) -> Dictionary:
	var p: Dictionary = ps[i]
	var top: int = p.bet + p.chips
	var others := can().filter(func(k): return k != i)
	# короткий олл-ін не дає права рейзити тим, хто вже ходив
	return {"call": mini(cur - p.bet, p.chips), "raise": top > cur and not p.acted and others.size() > 0, "min": mini(cur + min_raise, top), "max": top}

func act(i: int, kind: String, to := 0) -> bool: ## to = до якої суми підняти
	if i != turn or i < 0: return false
	var p: Dictionary = ps[i]
	var l := legal(i)
	match kind:
		"fold":
			p.folded = true
			p.last = "пас"
		"call":
			put(i, l.call)
			p.last = "чек" if l.call == 0 else "олл-ін" if p.chips == 0 else "колл"
		"raise":
			if not l.raise: return false
			to = clampi(to, l.min, l.max)
			var was := cur
			put(i, to - p.bet)
			if to - was >= min_raise:
				min_raise = to - was
				for q in ps: q.acted = false
			cur = to
			p.last = "олл-ін" if p.chips == 0 else "ставка" if was == 0 else "рейз"
		_: return false
	p.acted = true
	seek(i)
	return true

func street() -> void: ## відкрити наступні карти столу
	deck.pop_back()
	for k in 3 if board.is_empty() else 1: board.append(deck.pop_back())
	for p in ps:
		p.bet = 0
		p.acted = false
		if not p.folded and p.chips > 0: p.last = ""
	cur = 0
	min_raise = bb
	seek(button)

func award() -> Array: ## роздати банк. [{sum, who, name, best}]
	var w := left()
	var hi := -1
	for i in ps.size(): if not ps[i].out and (hi < 0 or ps[i].total > ps[hi].total): hi = i
	var second := 0
	for i in ps.size(): if i != hi: second = maxi(second, ps[i].total)
	var extra: int = ps[hi].total - second # незрівняне повертається
	ps[hi].chips += extra
	ps[hi].total -= extra
	var out := []
	if w.size() == 1:
		out.append({"sum": pot(), "who": w, "name": ""})
		ps[w[0]].chips += pot()
	else:
		reveal = true
		var sc := {}
		for i in w: sc[i] = eval(ps[i].cards + board)
		var steps := []
		for i in w: if not ps[i].total in steps: steps.append(ps[i].total)
		steps.sort()
		var low := 0
		for st in steps:
			var sum := 0
			for p in ps: sum += maxi(0, (p.total if st == steps[-1] else mini(p.total, st)) - low) # гроші тих, хто спасував, теж у банку
			var el := w.filter(func(i): return ps[i].total >= st)
			low = st
			if sum == 0: continue
			var top := -1
			for i in el: top = maxi(top, sc[i])
			var win := []
			var k := button
			for x in ps.size(): # зайва фішка йде першому після дилера
				k = (k + 1) % ps.size()
				if k in el and sc[k] == top: win.append(k)
			for n in win.size(): ps[win[n]].chips += sum / win.size() + (1 if n < sum % win.size() else 0)
			if out.size() and out[-1].who == win: out[-1].sum += sum
			else: out.append({"sum": sum, "who": win, "name": NAMES[kind(top)]})
	for p in ps:
		p.total = 0
		p.bet = 0
	turn = -1
	return out
func bust() -> Array: ## хто щойно вибув
	var o := []
	for i in ps.size():
		if not ps[i].out and ps[i].chips <= 0:
			ps[i].out = true
			ps[i].folded = true
			o.append(i)
	return o

# ---------- сила руки ----------
static func kind(v: int) -> int: return v / 759375 # 15^5
static func pack(t: int, a: Array) -> int:
	for i in 5: t = t * 15 + (a[i] if i < a.size() else 0)
	return t
static func run_top(mask: int) -> int: # старша карта стрейту або 0
	if mask & (1 << 14): mask |= 2
	for r in range(14, 4, -1):
		if (mask >> (r - 4)) & 31 == 31: return r
	return 0
static func eval(c: Array) -> int: ## 2..7 карт -> число, більше = сильніше
	var cnt := PackedInt32Array()
	cnt.resize(15)
	var sm := [0, 0, 0, 0]
	var sn := [0, 0, 0, 0]
	var all := 0
	for x in c:
		var r: int = x / 4 + 2
		cnt[r] += 1
		all |= 1 << r
		sm[x % 4] |= 1 << r
		sn[x % 4] += 1
	var fl := -1
	for s in 4: if sn[s] >= 5: fl = s
	if fl >= 0:
		var t := run_top(sm[fl])
		if t > 0: return pack(9 if t == 14 else 8, [t])
	var g := [[], [], [], [], []]
	for r in range(14, 1, -1): g[cnt[r]].append(r)
	var three: Array = g[3]
	if g[4].size():
		var k := 0
		for r in range(14, 1, -1): if cnt[r] > 0 and r != g[4][0]:
			k = r
			break
		return pack(7, [g[4][0], k])
	if three.size() and three.size() + g[2].size() > 1:
		var pr := 0
		if three.size() > 1: pr = three[1]
		if g[2].size(): pr = maxi(pr, g[2][0])
		return pack(6, [three[0], pr])
	if fl >= 0:
		var a := []
		for r in range(14, 1, -1): if sm[fl] & (1 << r) and a.size() < 5: a.append(r)
		return pack(5, a)
	var st := run_top(all)
	if st > 0: return pack(4, [st])
	if three.size(): return pack(3, [three[0]] + g[1].slice(0, 2))
	if g[2].size() > 1:
		var k := 0
		for r in range(14, 1, -1): if cnt[r] > 0 and r != g[2][0] and r != g[2][1]:
			k = r
			break
		return pack(2, [g[2][0], g[2][1], k])
	if g[2].size(): return pack(1, [g[2][0]] + g[1].slice(0, 3))
	return pack(0, g[1].slice(0, 5))
static func best(c: Array) -> Array: ## ті п'ять карт, що складають руку
	var top := eval(c)
	for a in c.size(): for b in range(a + 1, c.size()): # перебір пар, які лишаються поза рукою
		var q := range(c.size()).filter(func(i): return i != a and i != b).map(func(i): return c[i])
		if q.size() == 5 and eval(q) == top: return q
	return c
static func title(c: Array) -> String: return NAMES[kind(eval(c))]
# ранги словами: хто, кого, до кого
const WHO := ["двійка", "трійка", "четвірка", "п'ятірка", "шістка", "сімка", "вісімка", "дев'ятка", "десятка", "валет", "дама", "король", "туз"]
const MANY := ["двійки", "трійки", "четвірки", "п'ятірки", "шістки", "сімки", "вісімки", "дев'ятки", "десятки", "валети", "дами", "королі", "тузи"]
const OF := ["двійок", "трійок", "четвірок", "п'ятірок", "шісток", "сімок", "вісімок", "дев'яток", "десяток", "валетів", "дам", "королів", "тузів"]
const UPTO := ["двійки", "трійки", "четвірки", "п'ятірки", "шістки", "сімки", "вісімки", "дев'ятки", "десятки", "валета", "дами", "короля", "туза"]
static func ranks(v: int) -> Array: # п'ять рангів із числа сили, 0 = порожньо
	var a := []
	for i in 5:
		a.push_front(v % 15)
		v /= 15
	return a
static func full(c: Array) -> String: ## рука докладно: «Дві пари: королі й сімки»
	var v := eval(c)
	var r := ranks(v)
	var n: String = NAMES[kind(v)]
	match kind(v):
		0: return "Старша карта: " + WHO[r[0] - 2]
		1, 3, 7: return n + " " + OF[r[0] - 2]
		2, 6: return "%s: %s й %s" % [n, MANY[r[0] - 2], MANY[r[1] - 2]]
		9: return n
	return n + " до " + UPTO[r[0] - 2]
static func why(a: Array, b: Array) -> String: ## чому рука a не слабша за b
	var x := eval(a)
	var y := eval(b)
	if x == y: return "Руки рівні, банк навпіл"
	if kind(x) != kind(y): return "%s. Це сильніше, ніж %s" % [full(a), full(b).to_lower()]
	var p := ranks(x)
	var q := ranks(y)
	var i := 0
	while p[i] == q[i]: i += 1
	if i >= [1, 1, 2, 1, 1, 1, 2, 1, 1, 1][kind(x)]: return "%s в обох, вирішує старша з решти карт: %s проти %s" % [full(a), WHO[p[i] - 2], UPTO[q[i] - 2]]
	return "%s. Це сильніше, ніж %s" % [full(a), full(b).to_lower()]

# ---------- бот ----------
## Бачить лише свої карти та стіл. style: обережність, агресія, блеф; skill 0..2
## Третє в відповіді: чи це блеф (його може видати звичка)
func bot(i: int, style: Array, skill: int) -> Array:
	var l := legal(i)
	var p: Dictionary = ps[i]
	var foes := left().size() - 1
	var e := equity(p.cards, foes, [60, 120, 220][skill])
	e += rng.randf_range(-1, 1) * [.16, .07, .02][skill]
	var bank := pot()
	var fair := 1.0 / (foes + 1)
	var call: int = l.call
	if call > 0: # хто ставить, той рідко має випадкові карти
		var push := clampf(float(call) / maxf(1, bank - call), 0, 1.5)
		e -= [.02, .06, .09][skill] * push + (.05 if cur > bb * 6 and board.is_empty() else 0.0)
	var odds: float = float(call) / (bank + call)
	var x := rng.randf()
	var size: float = rng.randf_range(.45, .95)
	var want: int = cur + int((bank + call) * size)
	if board.is_empty(): want = int(cur * rng.randf_range(2.2, 3.2))
	want = maxi(l.min, int(round(want / 5.0)) * 5)
	if want > l.max * .6: want = l.max if e > .62 else l.min
	var strong: bool = e > fair + (1 - fair) * (.34 + style[0] * .12)
	if l.raise and strong and x < style[1] + (.25 if e > .8 else 0.0): return ["raise", want]
	if call == 0:
		if l.raise and x < style[2] * .6 and l.min < p.chips * .3: return ["raise", mini(want, maxi(l.min, int(p.chips * .3))), e < fair + .05]
		return ["call", 0]
	if e > odds + .02 + style[0] * .07: return ["call", 0]
	if l.raise and x < style[2] * .25 and want < p.chips * .35: return ["raise", want, e < fair + .05]
	if call <= bb / 2 and board.is_empty() and x < .6: return ["call", 0]
	return ["fold", 0]
## Шанси всіх, чиї карти відкрито. Після флопу перебирає все, до флопу пробує n роздач
static func chances(hands: Array, tbl: Array, n := 1500) -> Array:
	var used := tbl.duplicate()
	for h in hands: used += h
	var rest := range(52).filter(func(c): return not c in used)
	var runs := []
	match tbl.size():
		4: for a in rest: runs.append([a])
		3: for a in rest.size(): for b in range(a + 1, rest.size()): runs.append([rest[a], rest[b]])
		5: runs.append([])
		_: for q in n:
			for k in 5 - tbl.size():
				var j := randi_range(k, rest.size() - 1)
				var x: int = rest[k]
				rest[k] = rest[j]
				rest[j] = x
			runs.append(rest.slice(0, 5 - tbl.size()))
	var won := hands.map(func(_h): return 0.0)
	for q in runs:
		var sc := hands.map(func(h): return eval(h + tbl + q))
		var top: int = sc.max()
		var k := sc.count(top)
		for i in sc.size(): if sc[i] == top: won[i] += 1.0 / k
	return won.map(func(x): return x / runs.size())
func equity(mine: Array, foes: int, n: int) -> float:
	var rest := range(52).filter(func(c): return not c in mine and not c in board)
	var need := 5 - board.size()
	var take := need + foes * 2
	var win := 0.0
	for g in n:
		for k in take:
			var j := rng.randi_range(k, rest.size() - 1)
			var x: int = rest[k]
			rest[k] = rest[j]
			rest[j] = x
		var b: Array = board + rest.slice(0, need)
		var my := eval(mine + b)
		var tie := 1
		var ok := true
		for f in foes:
			var v := eval([rest[need + f * 2], rest[need + f * 2 + 1]] + b)
			if v > my:
				ok = false
				break
			if v == my: tie += 1
		if ok: win += 1.0 / tie
	return win / n
