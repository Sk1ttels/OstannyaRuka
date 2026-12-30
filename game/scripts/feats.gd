extends RefCounted
## Досягнення: ключ -> [назва, за що]. Рахує лише те, що гравець і так бачить на екрані
const H = preload("res://scripts/holdem.gd")
const ALL := {
	"first": ["Перший банк", "Виграй роздачу"],
	"bluff": ["Чисте нахабство", "Забери банк без розкриття зі старшою картою"],
	"flush": ["Масть пішла", "Виграй на розкритті з флешем або кращим"],
	"full": ["Повна хата", "Виграй на розкритті з фул-хаузом або кращим"],
	"quads": ["Четверо на одного", "Виграй на розкритті з каре або кращим"],
	"allin": ["Усе або нічого", "Виграй роздачу, поставивши олл-ін"],
	"pot": ["Великий куш", "Забери щонайменше 3 000 фішок за раз"],
	"streak": ["Гаряча рука", "Виграй три роздачі поспіль"],
	"kick": ["Люк відчинено", "Забери останні фішки суперника"],
	"devil": ["Угоду скасовано", "Забери останні фішки Диявола"],
	"ash": ["З попелу", "Виграй стіл, коли лишалося не більше 150 фішок"],
	"win": ["Остання рука", "Виграй стіл"],
	"crowd": ["Проти всіх", "Виграй стіл проти п'ятьох"],
	"sly": ["Хитріше за хитрих", "Виграй стіл проти хитрих ботів"],
	"read": ["Бачу наскрізь", "Виграй на розкритті в того, хто блефував"],
	"notes": ["Нотатник", "Розгадай звички п'ятьох суперників"],
	"river": ["Рівер милостивий", "Виграй олл-ін із шансом до 20% на терні"],
	"friends": ["Своя компанія", "Зіграй 10 роздач із друзями"],
}
var st: Dictionary     # статистика гравця, спільна з main.stats
var shoved := false
var streak := 0
var low := false
var last_win := false
var hope := 1.0        # мій шанс перед останньою картою, коли всі карти відкрито
func sit() -> void:
	streak = 0
	low = false
	last_win = false
## Повертає ключі щойно здобутого
func see(v: Dictionary, e: Array, online: bool, skill: int) -> Array:
	var got := []
	var me: Dictionary = v.ps[v.me]
	match e[0]:
		"deal":
			shoved = false
			hope = 1.0
			last_win = false
			if me.out: return []
			st.hands += 1
			if me.chips + me.bet <= 150: low = true
			if online:
				st.online += 1
				if st.online >= 10: got.append("friends")
		"act": if e[1] == v.me and me.last == "олл-ін": shoved = true
		"win":
			if me.out: return []
			var sum := 0
			var open: bool = e[1][0].name != ""
			for q in e[1]: if v.me in q.who: sum += q.sum / q.who.size()
			last_win = v.me in e[1][0].who
			var k := H.kind(H.eval(me.cards + v.board)) if me.cards.size() == 2 else 0
			if not last_win:
				streak = 0
				return []
			streak += 1
			st.won += 1
			st.pot = maxi(st.pot, sum)
			got.append("first")
			if streak >= 3: got.append("streak")
			if shoved: got.append("allin")
			if hope <= .2 and v.board.size() == 5: got.append("river")
			if sum >= 3000: got.append("pot")
			if open:
				st.best = maxi(st.best, k)
				for q in [["flush", 5], ["full", 6], ["quads", 7]]: if k >= q[1]: got.append(q[0])
			elif v.board.size() >= 3 and k == 0: got.append("bluff")
		"out": if last_win and e[1] != v.me:
			got.append("kick")
			if v.ps[e[1]].mask == "Диявол": got.append("devil")
		"note": # карти показано, і видно, що ставка була блефом
			if last_win and e[1] != v.me: got.append("read")
			if not v.ps[e[1]].mask in st.notes: st.notes = st.notes + [v.ps[e[1]].mask]
			if st.notes.size() >= 5: got.append("notes")
		"over": if e[1] == v.me:
			got.append("win")
			if low: got.append("ash")
			if v.ps.size() == 6: got.append("crowd")
			if not online and skill == 2: got.append("sly")
	got = got.filter(func(k): return not k in st.done)
	st.done.append_array(got)
	return got
