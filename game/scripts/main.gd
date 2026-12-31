extends Node
## Вікно, камера, звук і налаштування. Сама гра в room.gd

const CONF := "user://settings.cfg"
var ui: CanvasLayer
var room: Node
var box: TextureRect
var view: SubViewport
var post: ShaderMaterial
var cam: Camera3D
var font: FontVariation
var snd := {}
var music: AudioStreamPlayer
var mode := "title"    # title, table
var shake := 0.0
var stats := {"games": 0, "wins": 0, "hands": 0, "won": 0, "pot": 0, "best": 0, "online": 0, "done": [], "notes": []}
var saving := true     # тест вимикає, щоб не чіпати налаштування гравця
var mpos := Vector2(800, 450)
var t := 0.0

func _ready() -> void:
	get_tree().auto_accept_quit = false
	font = FontVariation.new()
	font.base_font = load("res://fonts/Handjet.ttf")
	font.variation_opentype = {"wght": 560}
	box = TextureRect.new()
	box.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	post = ShaderMaterial.new()
	post.shader = load("res://shaders/post.gdshader")
	box.material = post
	add_child(box)
	view = SubViewport.new()
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	view.positional_shadow_atlas_size = 4096
	view.audio_listener_enable_3d = true # голоси друзів чути з їхніх місць
	add_child(view)
	box.texture = view.get_texture()
	cam = Camera3D.new()
	cam.fov = 62
	cam.near = .03
	view.add_child(cam)
	ui = load("res://scripts/ui.gd").new()
	ui.font = font
	add_child(ui)
	ui.build()
	ui.changed.connect(func(): conf(true))
	for f in ["card", "hold", "press", "tick", "coin", "win", "big", "evil", "hatch", "fall", "talk", "beat"]: snd[f] = load("res://audio/%s.wav" % f)
	music = looped("music", -13)
	looped("hum", -10)
	conf(false)
	room = load("res://scripts/room.gd").new()
	room.name = "Room" # однакове ім'я в усіх, інакше мережеві виклики не дійдуть
	room.m = self
	get_window().size_changed.connect(resize)
	resize()
	await room.setup()
	room.lobby()
	cam.transform = goal()
	if OS.get_cmdline_user_args().size() and ResourceLoader.exists("res://scripts/test.gd"): add_child(load("res://scripts/test.gd").new())

func resize() -> void: ## малюємо в справжніх пікселях екрана, а в піксельному режимі навмисно грубо
	var w := Vector2(get_window().size)
	var px: bool = ui.opts.pixel
	var k := 450.0 / w.y if px else minf(1, 1200.0 / w.y)
	view.size = Vector2i((w * k).max(Vector2(64, 36)))
	view.msaa_3d = Viewport.MSAA_DISABLED if px else Viewport.MSAA_2X
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if px else Viewport.SCREEN_SPACE_AA_FXAA
	box.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST if px else CanvasItem.TEXTURE_FILTER_LINEAR
	post.set_shader_parameter("pixel", 1.0 if px else 0.0)
func looped(n: String, db: float) -> AudioStreamPlayer:
	var s: AudioStreamWAV = load("res://audio/%s.wav" % n)
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = int(s.get_length() * s.mix_rate)
	var p := AudioStreamPlayer.new()
	p.stream = s
	p.volume_db = db
	add_child(p)
	p.play()
	return p
func sfx(n: String, pit := 1.0, db := 0.0) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = snd[n]
	p.pitch_scale = pit
	p.volume_db = db
	add_child(p)
	p.finished.connect(p.queue_free)
	p.play()

func conf(write: bool) -> void:
	var c := ConfigFile.new()
	c.load(CONF)
	for q in [["o", ui.opts], ["table", stats]]: for k in q[1]:
		if write: c.set_value(q[0], k, q[1][k])
		else: q[1][k] = c.get_value(q[0], k, q[1][k])
	if write and saving: c.save(CONF)
	resize()
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(ui.opts.vol, .0001)))
	if DisplayServer.get_name() != "headless":
		if (DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN) != ui.opts.full: DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if ui.opts.full else DisplayServer.WINDOW_MODE_WINDOWED)
func quit() -> void:
	conf(true)
	if room.tab: room.stop()
	get_tree().quit()
func _notification(w: int) -> void: if w == NOTIFICATION_WM_CLOSE_REQUEST: quit()

func _input(e: InputEvent) -> void: if e is InputEventMouse: mpos = e.position
func goal() -> Transform3D:
	if mode == "title": # стіл праворуч від меню, камера повільно пливе
		return Transform3D(Basis.IDENTITY, Vector3(-.35 + sin(t * .11) * .25, 1.75 + sin(t * .17) * .05, 2.45)).looking_at(Vector3(-.95, .95, -.1))
	var f: Array = room.tab.focus["table"]
	var o := Transform3D(Basis.IDENTITY, f[1] + Vector3(0, -.1, -.22) * room.tense).looking_at(f[2])
	var d := mpos / box.size - Vector2(.5, .5)
	if saving: o.basis = o.basis * Basis.from_euler(Vector3(-d.y * .05, -d.x * .07, 0))
	return o
func _process(dt: float) -> void:
	t += dt
	shake = maxf(0, shake - dt * 1.6)
	if room == null or room.tab == null or room.tab.focus.is_empty(): return
	var g := goal()
	var k := 1.0 - exp(-dt * (2.5 if mode == "title" else 6.0))
	cam.transform = Transform3D(Basis(cam.quaternion.slerp(g.basis.get_rotation_quaternion(), k)), cam.position.lerp(g.origin, k))
	cam.fov = 62 - 5 * (room.tense if mode == "table" else 0.0)
	music.volume_db = -13 - 14 * room.tense # серце чути, музика відступає
	cam.h_offset = randf_range(-1, 1) * shake * .025
	cam.v_offset = randf_range(-1, 1) * shake * .025
