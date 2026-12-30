extends Node3D
## Інструменти, з яких збирається кімната: матеріали, фігури, написи, світло

const GRIME := preload("res://shaders/grime.gdshader")
enum {WALL, WOOD, CLOTH, FELT, PAPER, LEATHER, FUR, SMOOTH}
var focus := {}       # назва -> [вузол, звідки дивитись, куди]
var font: Font
var mats := {}
var lamp: Node3D
var bulb: SpotLight3D
var fill: OmniLight3D
var t := 0.0
var air_env: Environment

## o: rust, amount, tile, metal, rough, glow, local
func mat(kind: int, col: String, o := {}) -> ShaderMaterial:
	var k := [kind, col, o]
	if mats.has(k): return mats[k]
	var m := ShaderMaterial.new()
	m.shader = GRIME
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("col", Color(col))
	for q in o: m.set_shader_parameter(q, Color(o[q]) if o[q] is String else o[q])
	mats[k] = m
	return m
func shiny(col: String, rough := .08, glow := 0.0, metal := 0.0, alpha := 1.0) -> StandardMaterial3D:
	var k := [col, rough, glow, metal, alpha]
	if mats.has(k): return mats[k]
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(col, alpha)
	m.roughness = rough
	m.metallic = metal
	if alpha < 1: m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0:
		m.emission_enabled = true
		m.emission = Color(col)
		m.emission_energy_multiplier = glow
	mats[k] = m
	return m
func mesh(p: Node3D, me: Mesh, pos: Vector3, m: Material, rot := Vector3.ZERO, sc := Vector3.ONE) -> MeshInstance3D:
	var i := MeshInstance3D.new()
	i.mesh = me
	i.position = pos
	i.rotation_degrees = rot
	i.scale = sc
	i.material_override = m
	p.add_child(i)
	return i
func box(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var b := BoxMesh.new()
	b.size = size
	return mesh(p, b, pos, m, rot)
func cyl(p: Node3D, r: float, h: float, pos: Vector3, m: Material, rot := Vector3.ZERO, r2 := -1.0, seg := 32) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r if r2 < 0 else r2
	c.height = h
	c.radial_segments = seg
	c.rings = 1
	return mesh(p, c, pos, m, rot)
func ball(p: Node3D, size: Vector3, pos: Vector3, m: Material, rot := Vector3.ZERO) -> MeshInstance3D:
	var s := SphereMesh.new()
	s.radius = .5
	s.height = 1
	s.radial_segments = 32
	s.rings = 16
	return mesh(p, s, pos, m, rot, size)
func ring(p: Node3D, r: float, thick: float, pos: Vector3, m: Material, sc := Vector3.ONE, rot := Vector3.ZERO) -> MeshInstance3D:
	var s := TorusMesh.new()
	s.inner_radius = r - thick
	s.outer_radius = r + thick
	s.rings = 72
	s.ring_segments = 14
	return mesh(p, s, pos, m, rot, sc)
## Тіло обертання: pts = [радіус, висота] знизу вгору
func lathe(p: Node3D, pts: Array, pos: Vector3, m: Material, sc := Vector3.ONE, seg := 32) -> MeshInstance3D:
	var c := Curve2D.new()
	for i in pts.size():
		var a: Vector2 = pts[maxi(i - 1, 0)]
		var b: Vector2 = pts[mini(i + 1, pts.size() - 1)]
		c.add_point(pts[i], (a - b) / 6, (b - a) / 6)
	var pr := c.tessellate(4, 3)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in pr.size(): for j in seg + 1:
		var a := TAU * j / seg
		st.set_smooth_group(0)
		st.add_vertex(Vector3(cos(a) * pr[i].x, pr[i].y, sin(a) * pr[i].x))
	for i in pr.size() - 1: for j in seg:
		var q := i * (seg + 1) + j
		for k in [q, q + 1, q + seg + 1, q + 1, q + seg + 2, q + seg + 1]: st.add_index(k)
	st.generate_normals()
	return mesh(p, st.commit(), pos, m, Vector3.ZERO, sc)
## Кінцівка між двома точками; aim() переставляє її на льоту
func limb(p: Node3D, a: Vector3, b: Vector3, r1: float, r2: float, m: Material) -> MeshInstance3D:
	var i := cyl(p, r1, 1, Vector3.ZERO, m, Vector3.ZERO, r2, 20)
	aim(i, a, b)
	return i
func aim(i: Node3D, a: Vector3, b: Vector3) -> void:
	var y := (b - a).normalized()
	var x := y.cross(Vector3.FORWARD).normalized()
	i.transform = Transform3D(Basis(x, y * a.distance_to(b), x.cross(y)), (a + b) / 2)
func label(p: Node3D, s: String, pos: Vector3, size: float, col: Color, rot := Vector3.ZERO, lit := true) -> Label3D:
	var l := Label3D.new()
	l.text = s
	l.font = font
	l.font_size = 96
	l.outline_size = 0
	l.pixel_size = size * 1.25 / 96.0
	l.modulate = col
	l.shaded = not lit
	l.position = pos
	l.rotation_degrees = rot
	p.add_child(l)
	return l
func omni(p: Node3D, pos: Vector3, col: Color, e: float, r: float) -> OmniLight3D:
	var o := OmniLight3D.new()
	o.position = pos
	o.light_color = col
	o.light_energy = e
	o.omni_range = r
	p.add_child(o)
	return o
func node(pos: Vector3, yaw := 0.0, p: Node3D = self) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees.y = yaw
	p.add_child(n)
	return n

func env() -> void:
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color.BLACK
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("8a7078")
	e.ambient_light_energy = .22
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.tonemap_exposure = 1.05
	e.glow_enabled = true
	e.glow_intensity = .55
	e.glow_bloom = .05
	e.ssao_enabled = true
	e.ssao_radius = .35
	e.ssao_intensity = 2.2
	e.volumetric_fog_enabled = true
	e.volumetric_fog_density = .028
	e.volumetric_fog_albedo = Color("d8b898")
	e.volumetric_fog_length = 10
	air_env = e
	var w := WorldEnvironment.new()
	w.environment = e
	add_child(w)
