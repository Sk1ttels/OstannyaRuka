extends "res://scripts/world.gd"
## Друга кімната: круглий стіл, гравці в масках, карти й фішки. Лише показує те, що каже room.gd

const TOP := .78
const CW := .19
const CH := .275
const DECK := Vector3(.62, TOP + .05, -.42)
const MITT := Vector3(0, TOP + .1, .9)
const EDGE := Vector3(0, TOP + .02, -.2)
const Figure = preload("res://scripts/figure.gd")
const CHIPM := preload("res://shaders/chip.gdshader")
var atlas: Texture2D
var seats := []        # [{n: вузол, head, hands, spot}] за номером гравця
var cards := {}        # ключ -> {n, to: Transform3D, face, dead}
var chips := {}        # ключ -> {n, to: Vector3, sum, dead}
var disc: Node3D
var disc_to := EDGE
var me := 0
var active := -1
var shine := []        # карти переможної руки: піднято й обведено золотом, решта тьмяні
var face_mats := {}

## Кімнати: шпалери, візерунок, панелі, килим, сукно, борт, стільці, лінія, лампа, бра, повітря
const ROOMS := {
	"Червона": {"paper": "3e1518", "print": "6a3a22", "panel": "4a2a18", "rug": "4a1418", "felt": "124428", "edge": "4a2014", "seat": "5a1c16", "gold": "c09a48", "lamp": "ffd0a0", "wall": "ff9a48", "fog": "d8b898"},
	"Смарагдова": {"paper": "0f3026", "print": "8a7434", "panel": "3a2414", "rug": "16382c", "felt": "4a1220", "edge": "2a1a10", "seat": "14402e", "gold": "d0b060", "lamp": "ffe0b0", "wall": "ffc060", "fog": "b8c8a0"},
	"Глибина": {"paper": "0e2438", "print": "2a6470", "panel": "1c2a34", "rug": "10283c", "felt": "0c4658", "edge": "1a2630", "seat": "123648", "gold": "90b8b0", "lamp": "d8f0ff", "wall": "50d0e0", "fog": "80b0c8"},
	"Фіалкова": {"paper": "2a1640", "print": "7a4a8a", "panel": "2c1a24", "rug": "381a4c", "felt": "2c2060", "edge": "2a1220", "seat": "44205c", "gold": "d8a870", "lamp": "ffd8e0", "wall": "ff80b0", "fog": "c0a0d0"},
	"Чорна": {"paper": "17161a", "print": "7a5c24", "panel": "1a1614", "rug": "1c1a1e", "felt": "20222a", "edge": "141012", "seat": "241c1c", "gold": "e0b048", "lamp": "ffd8a8", "wall": "ffb040", "fog": "c8b080"},
}
var th: Dictionary = ROOMS["Червона"]
func build() -> void:
	env()
	air_env.volumetric_fog_albedo = Color(th.fog)
	var paper := mat(PAPER, th.paper, {"rust": th.print, "amount": .6})
	var panel := mat(WOOD, th.panel, {"rust": "180b06", "tile": .22, "rough": .5})
	var trim := mat(WOOD, "5a331c", {"rust": "1e0e07", "rough": .4})
	var brass := shiny("b08840", .28, 0, .9)
	for a in [0, 90, 180, 270]:
		var w := node(Vector3.ZERO, a)
		box(w, Vector3(7, 2.2, .1), Vector3(0, 2.1, -3.45), paper)
		box(w, Vector3(7, 1.1, .14), Vector3(0, .5, -3.45), panel)
		box(w, Vector3(7, .07, .2), Vector3(0, 1.07, -3.4), trim)
		box(w, Vector3(7, .16, .2), Vector3(0, .08, -3.4), trim)
		box(w, Vector3(7, .14, .2), Vector3(0, 3.0, -3.4), trim)
	box(self, Vector3(7, .1, 7), Vector3(0, -.05, 0), mat(WOOD, "4a2e1e", {"rust": "1a0d07", "tile": .19, "rough": .45}))
	box(self, Vector3(7, .1, 7), Vector3(0, 3.12, 0), mat(WALL, "3a322c", {"rust": "1c0e08"}))
	cyl(self, 2.3, .012, Vector3(0, .006, -.15), mat(CLOTH, th.rug), Vector3.ZERO, -1, 72) # килим
	ring(self, 2.15, .03, Vector3(0, .012, -.15), mat(CLOTH, th.gold), Vector3(1, .1, 1))
	build_table(trim, brass)
	build_walls(trim, brass)
	# лампа з абажуром
	lamp = node(Vector3(0, 3.1, -.15))
	cyl(lamp, .008, .75, Vector3(0, -.37, 0), shiny("101010", .5))
	lathe(lamp, [Vector2(.4, -.98), Vector2(.36, -.88), Vector2(.2, -.78), Vector2(.07, -.72), Vector2(.05, -.66)], Vector3.ZERO, mat(SMOOTH, "1c3a2c", {"rough": .25}))
	ring(lamp, .4, .008, Vector3(0, -.98, 0), brass)
	ball(lamp, Vector3(.13, .15, .13), Vector3(0, -.9, 0), shiny("ffd498", .5, 5))
	bulb = SpotLight3D.new()
	bulb.position.y = -.93
	bulb.rotation_degrees.x = -90
	bulb.spot_angle = 70
	bulb.spot_range = 5
	bulb.spot_attenuation = .8
	bulb.spot_angle_attenuation = .7
	bulb.light_color = Color(th.lamp)
	bulb.light_energy = 4.3
	bulb.light_size = .06
	bulb.shadow_enabled = true
	bulb.shadow_blur = 1.6
	lamp.add_child(bulb)
	fill = omni(self, Vector3(0, 1.9, 1.3), Color("ffc49a"), 1.6, 4.5)
	for x in [-1, 1]: # холодне світло ззаду обводить плечі й голови
		var o := SpotLight3D.new()
		add_child(o)
		o.look_at_from_position(Vector3(x * 2.7, 2.8, -2.9), Vector3(x * -.3, 1.0, -.6))
		o.light_color = Color("7a9ad0") if x < 0 else Color("c87848")
		o.light_energy = 5
		o.spot_range = 6
		o.spot_angle = 48
		o.light_volumetric_fog_energy = .25
	var probe := ReflectionProbe.new()
	probe.position = Vector3(0, 1.5, 0)
	probe.size = Vector3(7, 3.2, 7)
	probe.interior = true
	probe.ambient_mode = ReflectionProbe.AMBIENT_DISABLED
	add_child(probe)
	air()
	disc = node(EDGE)
	cyl(disc, .055, .016, Vector3.ZERO, shiny("e8dcb8", .3))
	ring(disc, .05, .004, Vector3(0, .008, 0), brass)
	label(disc, "Д", Vector3(0, .011, 0), .07, Color("401008"), Vector3(-90, 0, 0), false)
	focus["table"] = [self, Vector3(0, 1.72, 1.98), Vector3(0, .9, -.12)]

func build_table(trim: Material, brass: Material) -> void:
	var c := Vector3(0, TOP, -.15)
	var oval := Vector3(1.35, 1, .92)
	cyl(self, 1.0, .02, c + Vector3(0, -.002, 0), mat(FELT, th.felt, {"rust": Color(th.felt).darkened(.5).to_html(false), "amount": .8}), Vector3.ZERO, -1, 96).scale = Vector3(1.3, 1, .87)
	for q in [[.8, .0035], [.77, .0015]]: ring(self, q[0], q[1], c + Vector3(0, .008, 0), mat(FELT, th.gold), Vector3(1.3, .5, .87))
	ring(self, 1.0, .062, c + Vector3(0, .004, 0), mat(LEATHER, th.edge, {"rust": "1a0a06", "rough": .38}), Vector3(1.36, .85, .93)) # м'який борт
	cyl(self, .985, .11, c + Vector3(0, -.08, 0), trim, Vector3.ZERO, 1.02, 96).scale = oval
	for i in 60: # латунні цвяхи
		var a := TAU * i / 60
		ball(self, Vector3.ONE * .02, c + Vector3(cos(a) * 1.02 * 1.36, -.045, sin(a) * 1.02 * .925), brass)
	lathe(self, [Vector2(.62, 0), Vector2(.6, .06), Vector2(.3, .13), Vector2(.14, .25), Vector2(.2, .42), Vector2(.13, .55), Vector2(.34, .68)], Vector3(0, 0, -.15), trim)
	# попільничка з сигарою і келих біля бортів
	var p := Vector3(-.93, TOP + .01, .3)
	lathe(self, [Vector2(0, .008), Vector2(.06, .008), Vector2(.075, .035), Vector2(.09, .032), Vector2(.085, 0)], p, shiny("6a5a48", .12, 0, 0, .75))
	limb(self, p + Vector3(.02, .03, 0), p + Vector3(.13, .05, .03), .012, .013, mat(LEATHER, "4a2c18", {"rust": "24120a"}))
	ball(self, Vector3.ONE * .024, p + Vector3(.02, .03, 0), shiny("ff5a18", .8, 2.5))
	smoke(p + Vector3(.02, .05, 0))
	var g := Vector3(.95, TOP + .01, .3)
	lathe(self, [Vector2(.0, .004), Vector2(.036, .004), Vector2(.042, .1), Vector2(.039, .1), Vector2(.034, .014), Vector2(0, .012)], g, shiny("c8d0d8", .03, 0, 0, .28))
	cyl(self, .0335, .035, g + Vector3(0, .032, 0), shiny("a04a10", .05, .25, 0, .85), Vector3.ZERO, .036)

func build_walls(trim: Material, brass: Material) -> void:
	for x in [-1.75, 1.75]: # бра
		var s := node(Vector3(x, 2.0, -3.36))
		ball(s, Vector3(.12, .2, .04), Vector3.ZERO, brass)
		limb(s, Vector3(0, 0, .02), Vector3(0, -.03, .13), .012, .012, brass)
		cyl(s, .025, .12, Vector3(0, .04, .14), mat(SMOOTH, "e0d0a8"))
		ball(s, Vector3(.03, .075, .03), Vector3(0, .13, .14), shiny(th.wall, .5, 6))
		omni(s, Vector3(0, .16, .3), Color(th.wall), .9, 2.4)
	for q in [[0.0, 2.05, .62, .8, "Диявол"], [-2.65, 1.95, .5, .64, "Черниця"], [2.65, 1.95, .5, .64, "Сова"]]: # портрети
		var f := node(Vector3(q[0], q[1], -3.38))
		box(f, Vector3(q[2], q[3], .02), Vector3.ZERO, mat(WALL, "2a2018", {"rust": "0c0806", "amount": .8}))
		for x in [-1, 1]: box(f, Vector3(.06, q[3] + .1, .06), Vector3(x * q[2] / 2, 0, .01), shiny("8a6428", .4, 0, .7))
		for y in [-1, 1]: box(f, Vector3(q[2] + .1, .06, .06), Vector3(0, y * q[3] / 2, .01), shiny("8a6428", .4, 0, .7))
		var h := Figure.bust(q[4], q[2] * .72)
		h.scale.z = .05
		h.position = Vector3(0, -q[3] * .26, .02)
		f.add_child(h)
	for a in [90, -90]: # полиці з пляшками по боках
		var s := node(Vector3(-3.3 if a > 0 else 3.3, 0, -1.2), a)
		for y in [1.45, 1.95]:
			box(s, Vector3(1.5, .035, .2), Vector3(0, y, 0), trim)
			for i in 9:
				var r := fmod(sin(i * 12.9 + y * 7.0 + a) * 437.5, 1.0)
				lathe(s, [Vector2(.036, 0), Vector2(.038, .15), Vector2(.03, .19), Vector2(.012, .23), Vector2(.013, .29 + absf(r) * .05)], Vector3(-.62 + i * .155, y + .018, r * .03), shiny(["2a4a24", "5a2c10", "1c2c3a", "6a5a30"][posmod(i * 7 + int(y * 10), 4)], .06, 0, 0, .88), Vector3.ONE, 16)
	for q in [["ХТО ПРОГРАВ, ТОЙ ПАДАЄ", Vector3(0, 2.68, -3.39), .16, 0, 1], ["БЛЕФУЙ", Vector3(3.38, 2.45, -1.2), .2, -90, 5], ["НЕ ДИВИСЬ ЇМ У ВІЧІ", Vector3(-3.38, 2.45, -1.2), .14, 90, -4]]:
		label(self, q[0], q[1], q[2], Color(.72, .3, .16, .8), Vector3(0, q[3], q[4]), false)

func soft(col: Color) -> StandardMaterial3D:
	var g := GradientTexture2D.new()
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color.WHITE)
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(.5, .5)
	g.fill_to = Vector2(1, .5)
	var m := StandardMaterial3D.new()
	m.albedo_texture = g
	m.albedo_color = col
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.vertex_color_use_as_albedo = true
	return m
func puffs(pos: Vector3, n: int, life: float, size: float, col: Color, area: Vector3, up: float) -> void:
	var p := GPUParticles3D.new()
	var m := ParticleProcessMaterial.new()
	m.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	m.emission_box_extents = area
	m.direction = Vector3.UP
	m.spread = 25.0 if up > .05 else 180.0
	m.initial_velocity_min = up * .7
	m.initial_velocity_max = up
	m.gravity = Vector3.ZERO
	m.turbulence_enabled = true
	m.turbulence_noise_strength = .12
	m.turbulence_noise_scale = 2.5
	m.turbulence_influence_max = .08
	var sc := Curve.new()
	sc.max_value = 5
	sc.add_point(Vector2(0, 1))
	sc.add_point(Vector2(1, 5 if up > .05 else 1))
	var st := CurveTexture.new()
	st.curve = sc
	m.scale_curve = st
	var g := Gradient.new()
	g.set_color(0, Color(1, 1, 1, 0))
	g.set_color(1, Color(1, 1, 1, 0))
	g.add_point(.2, Color.WHITE)
	var gt := GradientTexture1D.new()
	gt.gradient = g
	m.color_ramp = gt
	p.process_material = m
	p.amount = n
	p.lifetime = life
	p.preprocess = life
	var q := QuadMesh.new()
	q.size = Vector2.ONE * size
	q.material = soft(col)
	p.draw_pass_1 = q
	p.position = pos
	add_child(p)
func smoke(pos: Vector3) -> void: puffs(pos, 40, 4.5, .025, Color(.75, .72, .7, .1), Vector3.ONE * .002, .14)
func air() -> void: puffs(Vector3(0, 1.5, 0), 90, 9, .007, Color(1, .85, .6, .45), Vector3(1.4, .6, 1.2), .03) # порох у світлі

func seat_all(ps: Array, mine: int) -> void:
	clear()
	me = mine
	for i in ps.size():
		var s := {"n": null, "man": null, "mitt": null, "gone": false}
		if i != me: person(s, ps[i].mask, spot(i, ps.size()))
		else:
			s.mitt = Figure.mitts(ps[i].mask)
			s.mitt.position = MITT
			s.mitt.rotation.y = PI
			s.mitt.visible = ps[i].get("name", "") != "" # у меню місце порожнє
			add_child(s.mitt)
		seats.append(s)
func person(s: Dictionary, mask: String, d: Vector2) -> void:
	var n := node(Vector3(d.x * 1.66, 0, d.y * 1.24 - .15))
	n.rotation.y = atan2(-d.x * 1.62, -d.y * 1.2)
	var wood := mat(WOOD, "4a2814", {"rust": "160a05", "rough": .4, "local": true})
	var hide := mat(LEATHER, th.seat, {"rust": "200806", "rough": .4, "local": true})
	# стілець
	for x in [-1, 1]:
		limb(n, Vector3(x * .29, 0, -.3), Vector3(x * .31, 1.32, -.36), .024, .022, wood)
		ball(n, Vector3.ONE * .06, Vector3(x * .31, 1.35, -.36), wood)
	box(n, Vector3(.56, .1, .05), Vector3(0, 1.26, -.355), wood)
	ball(n, Vector3(.54, .72, .1), Vector3(0, .87, -.33), hide)
	cyl(n, .29, .07, Vector3(0, .47, -.06), hide)
	s.man = Figure.new()
	n.add_child(s.man)
	s.man.dress(mask)
	s.n = n
func clear() -> void:
	for s in seats:
		if s.n: s.n.queue_free()
		if s.mitt: s.mitt.queue_free()
	seats = []
	for k in cards: cards[k].n.queue_free()
	for k in chips: chips[k].n.queue_free()
	cards = {}
	chips = {}
	shine = []
	active = -1

func spot(i: int, n: int) -> Vector2: ## місце навколо столу: я ближче до камери, решта дугою, за годинниковою
	var k := posmod(i - me, n)
	if k == 0: return Vector2(0, 1)
	var a := PI / 2 if n == 2 else lerpf(PI, 0, float(k - 1) / (n - 2))
	return Vector2(cos(a), -sin(a))
func on_table(i: int, n: int, k: float, side := 0.0, y := 0.0) -> Vector3:
	var d := spot(i, n)
	return Vector3(d.x * 1.28 * k - d.y * side, TOP + .015 + y, d.y * .85 * k - .15 + d.x * side)

# ---------- карти ----------
func dim(c: int) -> StandardMaterial3D:
	if not face_mats.has(c + 100):
		var d: StandardMaterial3D = cmat(c).duplicate()
		d.albedo_color = d.albedo_color.darkened(.6)
		d.emission = d.emission.darkened(.62)
		face_mats[c + 100] = d
	return face_mats[c + 100]
func cmat(c: int) -> StandardMaterial3D: # -1 = сорочка
	if not face_mats.has(c):
		var m := StandardMaterial3D.new()
		m.albedo_texture = atlas
		m.albedo_color = Color(.13, .12, .11) # лампа близько: більшу частину світла дає emission
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		m.roughness = 1
		m.metallic_specular = 0
		m.uv1_scale = Vector3(1 / 13.0, .2, 1)
		m.uv1_offset = Vector3((c / 4) / 13.0, (c % 4) * .2, 0) if c >= 0 else Vector3(0, .8, 0)
		m.emission_enabled = true
		m.emission_texture = atlas
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission = Color(.56, .52, .46)
		face_mats[c] = m
	return face_mats[c]
var card_mesh: ArrayMesh
func plate() -> ArrayMesh: # картка із заокругленими кутами
	if card_mesh: return card_mesh
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts := []
	var r := .013
	for q in 4:
		var o := Vector2(CW / 2 - r, CH / 2 - r) * Vector2(1 if q in [0, 3] else -1, 1 if q < 2 else -1)
		for k in 7:
			var a := PI / 2 * (q + k / 6.0)
			pts.append(o + Vector2(cos(a), sin(a)) * r)
	for i in pts.size():
		for p in [Vector2.ZERO, pts[(i + 1) % pts.size()], pts[i]]:
			st.set_normal(Vector3.BACK)
			st.set_uv(Vector2(p.x / CW + .5, .5 - p.y / CH))
			st.add_vertex(Vector3(p.x, p.y, 0))
	card_mesh = st.commit()
	return card_mesh
func lay(yaw := 0.0, up := true, tilt := 0.0) -> Basis: # лежить на столі; tilt піднімає до камери
	return Basis.from_euler(Vector3(-PI / 2 + tilt, yaw, 0)) * (Basis.IDENTITY if up else Basis(Vector3.UP, PI))
func put_card(k: String, c: int, p: Vector3, b: Basis, sc := 1.0) -> void:
	if not cards.has(k) or cards[k].dead > 0:
		if cards.has(k): cards[k].n.queue_free()
		var n := node(DECK)
		n.basis = lay(0, false)
		var f := mesh(n, plate(), Vector3(0, 0, .0012), cmat(-1))
		mesh(n, plate(), Vector3(0, 0, -.0012), cmat(-1), Vector3(0, 180, 0))
		cards[k] = {"n": n, "f": f, "gold": null, "to": p, "q": Quaternion.IDENTITY, "sc": 1.0, "dead": 0.0, "wait": cards.size() * .055}
	var o: Dictionary = cards[k]
	var on := c >= 0 and c in shine
	if c >= 0: o.f.material_override = cmat(c) if on or shine.is_empty() else dim(c)
	if on and o.gold == null: o.gold = mesh(o.n, plate(), Vector3.ZERO, shiny("ffb838", .4, 1.6), Vector3.ZERO, Vector3(1.09, 1.065, 1))
	if o.gold: o.gold.visible = on
	o.to = p + (Vector3(0, .035, .01) if on else Vector3.ZERO)
	o.q = b.orthonormalized().get_rotation_quaternion()
	o.sc = sc

# ---------- фішки ----------
const CHIP := [[500, "1a1a22"], [100, "8e1a16"], [25, "14522f"], [5, "3a5a8a"]]
var chip_mats := {}
func chip_mat(c: String) -> ShaderMaterial:
	if not chip_mats.has(c):
		chip_mats[c] = ShaderMaterial.new()
		chip_mats[c].shader = CHIPM
		chip_mats[c].set_shader_parameter("col", Color(c))
	return chip_mats[c]
func put_chips(k: String, sum: int, p: Vector3, from: Vector3) -> void:
	if sum <= 0:
		if chips.has(k) and chips[k].dead == 0: chips[k].dead = .001
		return
	if not chips.has(k) or chips[k].dead > 0:
		if chips.has(k): chips[k].n.queue_free()
		chips[k] = {"n": node(from), "to": p, "sum": 0, "dead": 0.0}
		chips[k].n.scale = Vector3.ONE * 1.35
	var o: Dictionary = chips[k]
	o.to = p
	if o.sum == sum: return
	o.sum = sum
	for c in o.n.get_children(): c.queue_free()
	var left := sum
	var col := 0
	for q in CHIP:
		var n: int = mini(left / q[0], 12)
		left -= n * q[0]
		if n == 0: continue
		for j in n: cyl(o.n, .034, .0125, Vector3((col % 2) * .075 - .035 + sin(j * 7.0 + col) * .0018, j * .0131, (col / 2) * .075 + cos(j * 5.0) * .0015), chip_mat(q[1]), Vector3(0, j * 47, 0))
		col += 1

# ---------- стан ----------
var peek := false       # гравець тримає свої карти піднятими
var shown := false      # розкриття: карти всіх догори
var mine_c := []
func own(j: int, c: int) -> void: # мої карти лежать сорочкою догори, доки їх не піднімуть
	if peek or shown: put_card("p%d_%d" % [me, j], c, Vector3(-.13 + j * .26, TOP + .13, .9), lay(.06 - j * .12, true, .75), 1.22)
	else: put_card("p%d_%d" % [me, j], c, Vector3(-.1 + j * .2, TOP + .016 + j * .004, .5), lay(.1 - j * .17, false), .95)
func lift(on: bool) -> void:
	if on == peek: return
	peek = on
	for j in mine_c.size(): own(j, mine_c[j])
	if me < seats.size() and seats[me].mitt and not shown: # руки тягнуться до карт
		create_tween().tween_property(seats[me].mitt, "position", MITT + (Vector3(0, .02, -.1) if on else Vector3.ZERO), .16)
func own_spot() -> Vector3: return to_global(Vector3(0, TOP + .02, .5))
func show_state(v: Dictionary) -> void: ## v складає room.gd: тільки те, що цьому гравцеві дозволено бачити
	var n: int = v.ps.size()
	var seen := {}
	mine_c = v.ps[me].cards if not v.ps[me].folded else []
	shown = range(n).any(func(i): return i != me and v.ps[i].cards.size() > 0 and v.ps[i].cards[0] >= 0)
	for i in v.board.size():
		put_card("b%d" % i, v.board[i], Vector3((i - 2) * .275, TOP + .158, -.1), lay(0, true, .8), 1.38)
		seen["b%d" % i] = true
	for i in n:
		var p: Dictionary = v.ps[i]
		var d := spot(i, n)
		for j in p.cards.size():
			if p.folded: continue
			var k := "p%d_%d" % [i, j]
			var c: int = p.cards[j]
			seen[k] = true
			if i == me: own(j, c)
			elif c >= 0: put_card(k, c, on_table(i, n, .9, 0, .235) + Vector3(-.12 + j * .24, 0, 0), lay(0, true, 1.1), 1.2)
			else: put_card(k, -1, on_table(i, n, .82, -.06 + j * .12, j * .004), lay(-d.x * .9 + j * .15, false), .72)
		if seats[i].mitt and p.get("out", false): seats[i].mitt.visible = false
		var mine := on_table(i, n, .8, .33 if i != me else .5)
		put_chips("s%d" % i, p.chips, mine, mine)
		put_chips("b%d" % i, p.bet, on_table(i, n, .66 if i != me else .72, .22 if i != me else -.48), mine)
	put_chips("pot", v.bank, Vector3(-.03, TOP + .012, .17), Vector3(0, TOP + .012, .17))
	for k in cards: if not seen.has(k) and cards[k].dead == 0:
		cards[k].dead = .001
		cards[k].to = DECK + Vector3(-1.24, -.03, 0)
		cards[k].q = lay(1.0, false).get_rotation_quaternion()
	disc_to = on_table(v.button, n, .62, -.3)
	active = v.turn
func fly(o: Dictionary, k: float, h: float) -> void: # летить дугою, а не ковзає крізь сукно
	if not o.has("at"):
		o.at = o.n.position
		o.goal = o.at
		o.way = 0.0
	if o.goal.distance_to(o.to) > .03: o.way = o.at.distance_to(o.to)
	o.goal = o.to
	o.at = o.at.lerp(o.to, k)
	var done := 1.0 - clampf(o.at.distance_to(o.to) / maxf(o.way, .001), 0, 1)
	o.n.position = o.at + Vector3(0, sin(PI * done) * h * minf(1, o.way), 0)
func sparks(i: int) -> void: # золоті іскри над переможцем
	var p := GPUParticles3D.new()
	var q := ParticleProcessMaterial.new()
	q.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	q.emission_sphere_radius = .12
	q.direction = Vector3.UP
	q.spread = 50
	q.initial_velocity_min = .8
	q.initial_velocity_max = 2.0
	q.gravity = Vector3(0, -2.6, 0)
	var g := Gradient.new()
	g.set_color(0, Color.WHITE)
	g.set_color(1, Color(1, 1, 1, 0))
	var gt := GradientTexture1D.new()
	gt.gradient = g
	q.color_ramp = gt
	p.process_material = q
	var d := QuadMesh.new()
	d.size = Vector2.ONE * .022
	d.material = soft(Color(2.2, 1.5, .5))
	p.draw_pass_1 = d
	p.amount = 70
	p.lifetime = 1.5
	p.one_shot = true
	p.explosiveness = .92
	p.position = on_table(i, seats.size(), .8, 0, .12)
	add_child(p)
	p.emitting = true
	p.finished.connect(p.queue_free)
func pay(i: int) -> void: # банк їде до переможця
	if chips.has("pot") and chips["pot"].dead == 0:
		chips["pot"].dead = .001
		chips["pot"].to = on_table(i, seats.size(), .8, .2)
func feel(i: int, kind: String, sec := 2.6) -> void:
	if i < seats.size() and seats[i].mitt and kind == "glad": gesture(i, "call")
	if i < seats.size() and seats[i].man and not seats[i].gone: seats[i].man.feel(kind, sec)
func fidget(i: int, kind: String) -> void:
	if i < seats.size() and seats[i].man: seats[i].man.fidget(kind)
func gesture(i: int, kind: String) -> void:
	if i < seats.size() and seats[i].mitt:
		var q := create_tween()
		var to: Vector3 = {"raise": Vector3(0, .02, -.16), "fold": Vector3(0, .06, .05)}.get(kind, Vector3(0, .05, 0))
		for j in 1 if kind in ["raise", "fold"] else 2:
			q.tween_property(seats[i].mitt, "position", MITT + to, .13)
			q.tween_property(seats[i].mitt, "position", MITT, .22 if kind in ["raise", "fold"] else .07)
		return
	if i >= seats.size() or seats[i].n == null: return
	var h: Node3D = seats[i].man.hands
	var b: Node3D = seats[i].man
	var tw := create_tween()
	if kind == "raise": # подається вперед і суне фішки
		tw.tween_property(h, "position:z", .56, .18)
		tw.parallel().tween_property(b, "rotation:x", .1, .2)
		tw.tween_property(h, "position:z", .45, .35)
		tw.parallel().tween_property(b, "rotation:x", 0.0, .5)
	elif kind == "fold":
		tw.tween_property(h, "position:y", TOP + .15, .12)
		tw.parallel().tween_property(b, "rotation:x", -.06, .25)
		tw.tween_property(h, "position:y", TOP + .055, .25)
		tw.parallel().tween_property(b, "rotation:x", 0.0, .8)
	else: for q in 2:
		tw.tween_property(h, "position:y", TOP + .11, .07)
		tw.tween_property(h, "position:y", TOP + .045, .06)
func drop(i: int) -> void: # хто вибув, летить крізь підлогу
	if i >= seats.size() or seats[i].n == null or seats[i].gone: return
	seats[i].gone = true
	var n: Node3D = seats[i].n
	var l := omni(self, Vector3(n.position.x, .3, n.position.z), Color("ff2010"), 7, 3)
	var tw := create_tween()
	tw.tween_interval(.25)
	tw.tween_property(n, "position:y", -3.5, .55).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	tw.parallel().tween_property(l, "light_energy", 0.0, 1.4)
	tw.tween_callback(l.queue_free)
func head_pos(i: int) -> Vector3:
	if i == me: return global_transform * Vector3(0, TOP, .95)
	return seats[i].n.global_transform * Vector3(0, 1.86, 0)

func _process(dt: float) -> void:
	t += dt
	if lamp == null or not visible: return
	lamp.rotation.z = sin(t * .9) * .03
	bulb.light_energy = 4.3 * (.4 if sin(t * .61) * sin(t * 3.1) > .9 else 1.0)
	var k := 1 - exp(-dt * 9)
	for s in cards.keys():
		var o: Dictionary = cards[s]
		o.wait -= dt
		if o.wait > 0: continue
		fly(o, k, .16)
		o.n.basis = Basis(o.n.basis.orthonormalized().get_rotation_quaternion().slerp(o.q, k)).scaled(Vector3.ONE * lerpf(o.n.scale.x, o.sc, k))
		if o.dead > 0:
			o.dead += dt
			if o.dead > .5:
				o.n.queue_free()
				cards.erase(s)
	for s in chips.keys():
		var o: Dictionary = chips[s]
		if o.dead > 0:
			o.dead += dt
			if s != "pot": o.to = Vector3(0, TOP + .012, .17)
			if o.dead > .45:
				o.n.queue_free()
				chips.erase(s)
				continue
		fly(o, k, .07)
	disc.position = disc.position.lerp(disc_to, k)
	for i in seats.size():
		var s: Dictionary = seats[i]
		if s.n == null or s.gone: continue
		if active < 0 or active >= seats.size():
			s.man.look_at_x = 0.0
			s.man.nod = 0.0
		elif active == i: # думає над своїми картами
			s.man.look_at_x = sin(t * .5) * .12
			s.man.nod = .2
		else: # усі дивляться на того, чий хід
			var to: Vector3 = Vector3(0, 0, 2.2) if active == me or seats[active].n == null else seats[active].n.position
			var d: Vector3 = s.n.to_local(to_global(to))
			s.man.look_at_x = clampf(atan2(d.x, d.z), -.75, .75)
			s.man.nod = 0.0
