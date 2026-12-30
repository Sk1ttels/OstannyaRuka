extends SceneTree
## Перевірка холдему: godot --headless -s res://scripts/sim_holdem.gd -- n=20 seed=1
const H = preload("res://scripts/holdem.gd")
var bad := 0
func c(t: String) -> Array: return Array(t.split(" ")).map(func(p): return ("23456789TJQKA".find(p[0])) * 4 + "hdcs".find(p[1]))
func eq(n: String, a: Variant, b: Variant) -> void:
	if a != b:
		bad += 1
		print("FAIL ", n, ": ", a, " != ", b)
func table(chips: Array) -> RefCounted:
	var g := H.new()
	g.setup(chips.map(func(_x): return {"name": "", "bot": true}), 3)
	for i in chips.size(): g.ps[i].chips = chips[i]
	g.button = chips.size() - 1 # після start_hand дилер = 0
	return g
func _init() -> void:
	for t in [["Ah Kh Qh Jh Th 2c 3d", 9], ["Ah 2h 3h 4h 5h Kc Kd", 8], ["9h 9d 9c 9s Kh Kd Kc", 7], ["9h 9d 9c 2s 2h 2d Kc", 6], ["2h 9h 4h Kh 6h 6c 6d", 5], ["Ah 2d 3c 4s 5h 9c 9d", 4],
		["2h 2d 2c 5s 9h Kd Jc", 3], ["2h 2d 5c 5s 9h 9d Jc", 2], ["2h 2d 5c 7s 9h Kd Jc", 1], ["2h 4d 5c 7s 9h Kd Jc", 0], ["Qh Kd Ac 2s 3h 7c 8c", 0]]: eq(t[0], H.kind(H.eval(c(t[0]))), t[1])
	eq("кікер", H.eval(c("Ah Ad Kc 7s 5h 3d 2c")) > H.eval(c("As Ac Qc 7s 5h 3d 2c")), true)
	eq("нічия", H.eval(c("Ah 2d Kc Qs Jh 9d 8c")) == H.eval(c("Ad 3d Kc Qs Jh 9d 8c")), true)
	eq("колесо слабше", H.eval(c("Ah 2d 3c 4s 5h")) < H.eval(c("2h 3d 4c 5s 6h")), true)
	eq("третя пара як кікер", H.eval(c("Kh Kd Qh Qd 9h 9d 2c")) == H.eval(c("Kh Kd Qh Qd 9h 3d 2c")), true)
	# бічні банки: 100 / 300 / 1000
	var g := table([100, 300, 1000])
	g.start_hand()
	eq("перший хід утрьох у дилера", g.turn, 0)
	g.act(0, "raise", 100); g.act(1, "raise", 300); 
	eq("проти олл-інів рейзу немає", g.legal(2).raise, false)
	g.act(2, "call")
	eq("торги скінчено", g.turn, -1)
	g.board = c("2h 7d 9c Js 3h")
	g.ps[0].cards = c("Ah Ad"); g.ps[1].cards = c("Kh Kd"); g.ps[2].cards = c("4h 5d")
	g.award()
	eq("бічні банки", g.ps.map(func(p): return p.chips), [300, 400, 700])
	eq("вибулих немає", g.bust(), [])
	# удвох: дилер ставить малий блайнд і ходить першим, далі навпаки
	g = table([500, 500])
	g.start_hand()
	eq("удвох", [g.ps[0].bet, g.ps[1].bet, g.turn], [10, 20, 0])
	g.act(0, "call")
	eq("великий блайнд має слово", g.turn, 1)
	g.act(1, "call")
	g.street()
	eq("після флопу перший не дилер", [g.turn, g.board.size()], [1, 3])
	# короткий олл-ін не відкриває торги знову
	g = table([1000, 1000, 130])
	g.start_hand()
	g.act(0, "raise", 100); g.act(1, "call"); g.act(2, "raise", 130)
	eq("без повторного рейзу", [g.turn, g.legal(0).raise, g.legal(0).call], [0, false, 30])
	eq("рейз відхилено", g.act(0, "raise", 500), false)
	eq("чужий хід відхилено", g.act(1, "call"), false)
	# порівну з зайвою фішкою
	g = table([1000, 1000, 1000])
	g.start_hand()
	g.act(0, "raise", 65); g.act(1, "fold"); g.act(2, "call")
	g.board = c("Ah Kh Qd Jd Tc")
	g.ps[0].cards = c("2h 3d"); g.ps[2].cards = c("2d 3c")
	g.award()
	eq("поділ", g.ps.map(func(p): return p.chips), [1005, 990, 1005])
	# п'ять підсвічених карт завжди складають саме ту руку
	var rg := RandomNumberGenerator.new()
	rg.seed = 5
	for q in 1500:
		var d := []
		while d.size() < 7:
			var x := rg.randi() % 52
			if not x in d: d.append(x)
		var b: Array = H.best(d)
		if b.size() != 5 or H.eval(b) != H.eval(d) or b.any(func(x): return not x in d): eq("найкраща п'ятірка", b, d)
	# пояснення словами
	for t in [["2h 2d 5c 5s 9h Kd Jc", "Дві пари: п'ятірки й двійки"], ["Kh Kd 5c 7s 9h 3d Jc", "Пара королів"], ["Ah 2d 3c 4s 5h 9c 9d", "Стрейт до п'ятірки"], ["9h 9d 9c 2s 2h 4d Kc", "Фул-хауз: дев'ятки й двійки"], ["2h 4d 5c 7s 9h Kd Jc", "Старша карта: король"], ["2h 9h 4h Ah 6h 6c 6d", "Флеш до туза"], ["Qh Qd Qc 2s 3h 7c 8c", "Трійка дам"]]: eq(t[0], H.full(c(t[0])), t[1])
	var bd := " 9c 9d 5h 2s 8c"
	eq("дві пари проти старшої пари", H.why(c("3h 3d" + bd), c("Ah Jc" + bd)), "Дві пари: дев'ятки й трійки. Це сильніше, ніж пара дев'яток")
	eq("старша пара", H.why(c("Ah Ad 9c 7d 5h 2s 8c"), c("Kh Kd 9c 7d 5h 2s 8c")), "Пара тузів. Це сильніше, ніж пара королів")
	eq("кікер", H.why(c("Ah 4d" + bd), c("Kh 3d" + bd)), "Пара дев'яток в обох, вирішує старша з решти карт: туз проти короля")
	eq("рівно", H.why(c("Ah 4d" + bd), c("Ac 3d" + bd)), "Руки рівні, банк навпіл")
	for q in 3000: # пояснення є для будь-яких рук і завжди на боці сильнішої
		var d := []
		while d.size() < 9:
			var x := rg.randi() % 52
			if not x in d: d.append(x)
		var a: Array = d.slice(0, 7)
		var b: Array = d.slice(2, 9)
		if H.eval(a) < H.eval(b): eq("чому", H.why(b, a) != "", true)
		else: eq("чому", H.why(a, b) != "", true)
	# внески тих, хто спасував, не зникають
	g = table([0, 0, 0, 0])
	g.board = c("2h 7d 9c Js 3h")
	for i in 4:
		g.ps[i].cards = c(["Ah Ad", "Kh Kd", "4h 5d", "4c 5c"][i])
		g.ps[i].total = [100, 100, 400, 400][i]
		g.ps[i].folded = i > 1
	g.award()
	eq("весь банк роздано", g.ps.map(func(p): return p.chips), [1000, 0, 0, 0])
	# повні турніри ботів: фішки не з'являються й не зникають
	var n := 12
	var sd := 1
	for a in OS.get_cmdline_user_args():
		if a.begins_with("n="): n = int(a.substr(2))
		if a.begins_with("seed="): sd = int(a.substr(5))
	var wins := [0, 0, 0]
	var hands := 0
	var kinds := {}
	for q in n:
		g = H.new()
		var k := 3 + q % 4
		var l := []
		for i in k: l.append({"name": str(i), "bot": true})
		g.setup(l, sd * 1000 + q)
		while g.alive().size() > 1 and g.hand_no < 400:
			g.start_hand()
			while true:
				var guard := 0
				while g.turn >= 0:
					guard += 1
					var i: int = g.turn
					var a: Array = g.bot(i, [.5, .5, .2], i % 3)
					if not g.act(i, a[0], a[1]) or guard > 200:
						eq("бот зробив заборонений хід", a, 0)
						g.act(i, "fold")
					kinds[g.ps[i].last] = kinds.get(g.ps[i].last, 0) + 1
				if g.left().size() == 1 or g.board.size() == 5: break
				g.street()
			g.award()
			g.bust()
			var sum := 0
			for p in g.ps: sum += p.chips
			eq("сума фішок", sum, k * H.CHIPS)
		eq("є переможець", g.alive().size(), 1)
		wins[g.alive()[0] % 3] += 1
		hands += g.hand_no
	print("перемоги за рівнем ботів ", wins, ", роздач на турнір ", hands / n, ", ходи ", kinds)
	print("HOLDEM помилок: ", bad)
	quit(1 if bad else 0)
