extends SubViewport
## Освітлена комірка з одним персонажем: екран вибору й зйомка портретів
const Figure = preload("res://scripts/figure.gd")
var cam := Camera3D.new()
var man: Node3D
var spin := .35
func _init() -> void:
	own_world_3d = true
	transparent_bg = true
	msaa_3d = Viewport.MSAA_4X
	positional_shadow_atlas_size = 2048
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color(.05, .03, .03, 0)
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("a08a88")
	e.ambient_light_energy = .3
	e.tonemap_mode = Environment.TONE_MAPPER_ACES
	e.ssao_enabled = true
	e.ssao_radius = .12
	cam.environment = e
	cam.fov = 30
	add_child(cam)
	for q in [[Vector3(.9, 2.5, 1.9), "ffdcb4", 2.6, true], [Vector3(-1.9, 1.5, 1.6), "c89a80", .8, false], [Vector3(-1.4, 2.2, -1.6), "7a9ad8", 4.0, false], [Vector3(1.6, 1.8, -1.5), "d88850", 3.0, false]]:
		var l := SpotLight3D.new()
		add_child(l)
		l.look_at_from_position(q[0], Vector3(0, 1.15, 0))
		l.light_color = Color(q[1])
		l.light_energy = q[2]
		l.spot_range = 6
		l.spot_angle = 32
		l.shadow_enabled = q[3]
		l.shadow_blur = 1.5
	shot(true)
func shot(full: bool) -> void:
	cam.look_at_from_position(Vector3(0, 1.32, 2.6) if full else Vector3(0, 1.42, 2.1), Vector3(0, 1.12, 0) if full else Vector3(0, 1.425, 0))
	cam.fov = 30.0 if full else 18.0
func wear(who: String, calm := false) -> void:
	if man: man.free()
	man = Figure.new()
	add_child(man)
	man.dress(who)
	man.calm = calm
	man.rotation.y = spin
func _process(_dt: float) -> void: if man and not man.calm: man.rotation.y = lerp_angle(man.rotation.y, spin, .15)
