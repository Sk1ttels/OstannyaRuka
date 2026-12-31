extends Node3D
## Персонаж: зліплені наперед сітки з chars/, збирає їх докупи й оживляє: дихання, кліпання, погляд, руки
const CAST = preload("res://scripts/cast.gd")
const SH := preload("res://shaders/chara.gdshader")
const EYE := preload("res://shaders/eye.gdshader")
const SHELLS := 7          # шари хутра
static var fluffy := true
const TOP := .78
const ELBOW := Vector3(.335, .862, .17)
static var kept := {}      # ім'я -> {сітки, матеріали}
var head: Node3D
var face: Node3D
var hands: Node3D
var torso: MeshInstance3D
var arms := []
var t := randf() * 20
var look_at_x := 0.0       # куди повернути голову, радіани
var nod := 0.0
var gaze := Vector2.ZERO
var gaze_to := Vector2.ZERO
var gaze_t := 0.0
var eyes := []
var lids := []
var blink_t := randf() * 4
var feeling := ""         # glad, sad, talk
var feel_t := 0.0
var loud := 0.0            # гучність голосу живого гравця, 0..1
var open := 0.0
var lean := 0.0
var face_size := Vector3.ONE
var tic := ""             # звичка, що видає блеф: повторюється, доки не приберуть
var tic_t := 0.0
var calm := false          # для фото: без рухів

static func fetch(who: String) -> Dictionary:
	if kept.has(who): return kept[who]
	var c: Dictionary = CAST.ALL[who]
	var r: Resource = load("res://chars/%s.res" % c.id)
	var o := {}
	for k in ["head", "body", "arm", "handR", "handL"]: o[k] = r.get_meta(k)
	for q in [["m", 1.0], ["b", .42]]:
		var m := ShaderMaterial.new()
		m.shader = SH
		m.set_shader_parameter("fine", q[1])
		o[q[0] + "s"] = []
		for i in SHELLS:
			var h := ShaderMaterial.new()
			h.shader = SH
			h.set_shader_parameter("fine", q[1])
			h.set_shader_parameter("shell", (i + 1.0) / SHELLS)
			o[q[0] + "s"].append(h)
		o[q[0]] = m
	var e := ShaderMaterial.new()
	e.shader = EYE
	e.set_shader_parameter("iris", Color(c.iris))
	for k in ["pupil", "size", "big", "glow"]: e.set_shader_parameter(k, c[k])
	o.eye = e
	var d := StandardMaterial3D.new()
	d.albedo_color = Color(c.lid)
	d.roughness = .6
	d.cull_mode = BaseMaterial3D.CULL_DISABLED
	o.lid = d
	kept[who] = o
	return o
static func put(p: Node3D, me: Mesh, m: Material) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = me
	i.material_override = m
	p.add_child(i)
	return i
static func orb(half: bool) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = 1
	s.height = 1 if half else 2
	s.is_hemisphere = half
	return s
static func fuzz(p: Node3D, me: Mesh, l: Array) -> void: # м'який ворс поверх сітки
	if fluffy: for m in l:
		var i := put(p, me, m)
		i.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		i.lod_bias = .4
static func bust(who: String, k: float) -> Node3D: # голова з очима; повіки й очі в метаданих
	var o := fetch(who)
	var n := Node3D.new()
	n.scale = Vector3.ONE * k
	put(n, o.head, o.m)
	if CAST.ALL[who].fur: fuzz(n, o.head, o.ms)
	var a := []
	var b := []
	for q in CAST.ALL[who].eyes: for x in ([1, -1] if q[4] else [1]):
		var at := Vector3(q[0] * x, q[1], q[2])
		var e := put(n, orb(false), o.eye)
		e.position = at
		e.scale = Vector3.ONE * q[3]
		a.append(e)
		var l := put(n, orb(true), o.lid) # півкуля, що накриває око
		l.position = at
		l.scale = Vector3.ONE * q[3] * 1.06
		l.visible = false
		b.append(l)
	n.set_meta("eyes", a)
	n.set_meta("lids", b)
	return n
func dress(who: String) -> void:
	var o := fetch(who)
	torso = put(self, o.body, o.b)
	head = Node3D.new()
	head.position = Vector3(0, 1.13, .03)
	add_child(head)
	face = bust(who, .42)
	head.add_child(face)
	face_size = face.scale
	eyes = face.get_meta("eyes")
	lids = face.get_meta("lids")
	if CAST.ALL[who].coat: fuzz(torso, o.body, o.bs)
	if CAST.ALL[who].glow > 1.4 or who == "Вудильник": # очі, що світяться, трохи підсвічують одяг
		var l := OmniLight3D.new()
		l.light_color = Color(CAST.ALL[who].iris)
		l.light_energy = .25
		l.omni_range = .7
		l.position = Vector3(0, .24, .32) if who != "Вудильник" else Vector3(0, .37, .24)
		head.add_child(l)
	hands = Node3D.new()
	hands.position = Vector3(0, TOP + .055, .45)
	add_child(hands)
	for x in [1, -1]:
		var h := put(hands, o.handR if x > 0 else o.handL, o.b)
		h.position.x = x * .2
		h.rotation_degrees.y = -x * 14
		arms.append([put(self, o.arm, o.b), x])
	pose()
static func mitts(who: String) -> Node3D: # власні руки гравця біля краю столу; пальці до +z
	var o := fetch(who)
	var n := Node3D.new()
	for x in [1, -1]:
		var h := put(n, o.handR if x > 0 else o.handL, o.b)
		h.position = Vector3(x * .37, 0, 0)
		h.rotation_degrees = Vector3(4, -x * 20, 0)
		var w: Vector3 = h.transform * Vector3(0, .004, -.045)
		var e := Vector3(x * .5, -.09, -.33)
		var y := (w - e) / .315
		var k := y.normalized().cross(Vector3.FORWARD).normalized()
		put(n, o.arm, o.b).transform = Transform3D(Basis(k, y, k.cross(y.normalized())), e)
	return n
func feel(kind: String, sec := 2.6) -> void:
	feeling = kind
	feel_t = sec
	if not kind in ["glad", "shout"]: return
	var tw := create_tween()
	for i in 3 if kind == "glad" else 1: # плеще по столу з радощів
		tw.tween_property(hands, "position:y", TOP + .17, .13)
		tw.tween_property(hands, "position:y", TOP + .055, .1)
func fidget(kind: String) -> void: # перший раз невдовзі після ставки, далі раз на дві-три секунди
	tic = kind
	if kind == "":
		tic_t = 0.0
		return
	tic_t = randf_range(-3.2, -2.4)
func pose() -> void:
	for a in arms:
		var e := Vector3(ELBOW.x * a[1], ELBOW.y, ELBOW.z)
		var w: Vector3 = hands.position + Basis(Vector3.UP, deg_to_rad(-a[1] * 14)) * Vector3(0, .004, -.045) + Vector3(a[1] * .2, 0, 0)
		var y := (w - e) / .315
		var x := y.normalized().cross(Vector3.FORWARD).normalized()
		a[0].transform = Transform3D(Basis(x, y, x.cross(y.normalized())), e)
func _process(dt: float) -> void:
	if head == null: return
	pose()
	if calm: return
	t += dt
	var k := 1 - exp(-dt * 4)
	var br := sin(t * 1.5)
	var run := 0.0 # 0..1 під час посмикування
	if tic != "" or tic_t > 0:
		tic_t -= dt
		if tic_t < -3.4: tic_t = 1.0 if tic != "" else 0.0
		run = clampf(tic_t, 0, 1)
	var tw := sin(PI * run)
	var kt := 1 - exp(-dt * 11) if run > 0 else k
	torso.scale = Vector3(1 + br * .004, 1, 1 + br * .012)
	head.position.y = 1.13 + br * .004 - (tw * .06 if tic == "sink" else 0.0)
	hands.get_child(0).rotation.x = -absf(sin(run * PI * 5)) * .45 * tw if tic == "drum" else 0.0
	head.rotation.y = lerp_angle(head.rotation.y, look_at_x + sin(t * .37) * .1 + (tw * .75 if tic == "away" else 0.0), kt)
	feel_t -= dt
	var f := feeling if feel_t > 0 else ""
	var tilt := nod + sin(t * .53) * .03
	if tic == "down": tilt += tw * .42
	if f == "sad": tilt += .3
	elif f == "glad": tilt += -.14 + sin(t * 13) * .09
	elif f == "shout": tilt += -.2 + sin(t * 31) * .04 # подається вперед і трясеться
	elif f == "whisper": tilt += .2
	elif f == "wow": tilt -= .34
	elif f == "scare": tilt -= .16
	elif f == "talk": tilt += sin(t * 17) * .05
	head.rotation.x = lerpf(head.rotation.x, tilt, minf(1, kt * (1.0 if not f in ["glad", "talk", "shout", "wow", "scare"] else 3.0)))
	head.rotation.z = lerpf(head.rotation.z, sin(t * .29) * .04 + (sin(t * 5) * .1 if f == "sad" else 0.0), k)
	open = lerpf(open, loud, 1 - exp(-dt * 22)) # голова відкидається в такт голосу
	face.rotation.x = -open * .34
	face.scale = face_size * Vector3(1 - open * .03, 1 + open * .09, 1 - open * .03)
	var to: float = {"shout": .1, "whisper": .12, "wow": -.06, "scare": -.09}.get(f, 0.0)
	if to != 0 or absf(lean) > .002: # усім тілом до столу або від нього
		lean = lerpf(lean, to, 1 - exp(-dt * 9))
		rotation.x = lean if absf(lean) > .002 or to != 0 else 0.0
	gaze_t -= dt
	if gaze_t < 0: # очі перескакують, а не плавають
		gaze_t = randf_range(.7, 3.0)
		gaze_to = Vector2(randf_range(-.6, .6), randf_range(-.35, .25))
	gaze = gaze.lerp(gaze_to, 1 - exp(-dt * 24))
	blink_t -= dt
	if blink_t < -.16: blink_t = randf_range(1.6, 5.5)
	for e in eyes: e.rotation = (Vector3(-gaze.y * .6, gaze.x * .6, 0))
	var b := 1 - absf(blink_t + .08) / .08 if blink_t < 0 else 0.0
	if feeling == "sad" and feel_t > 0: b = maxf(b, .62)
	if f in ["wow", "scare"]: b = 0.0 # очі розплющені
	if tic == "blink" and run > 0: b = maxf(b, absf(sin(run * PI * 4)))
	for l in lids:
		l.visible = b > .05
		l.rotation.x = lerpf(-.35, 1.5, b)
