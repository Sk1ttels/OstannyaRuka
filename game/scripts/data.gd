extends RefCounted
## Дрібні помічники

static func num(n: int) -> String:
	var t := str(absi(n))
	var o := ""
	while t.length() > 3:
		o = " " + t.right(3) + o
		t = t.left(-3)
	return ("-" if n < 0 else "") + t + o
