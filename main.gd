extends Node3D

const CELL := 4.0
const W := 35
const H := 41
const HEIGHT := 5.0
const TERRITORY := 78.0
const GIVE_UP := 8.0

var grid := []          # 0 tembok, 1 lantai, 2 halaman, 3 ruang aman
var astar := AStarGrid2D.new()
var mats := {}
var torches := []
var player: CharacterBody3D
var cam: Camera3D
var lamp: OmniLight3D
var lantern: Node3D
var env: Environment
var door_body: StaticBody3D
var cell_door: StaticBody3D
var guide := AStarGrid2D.new()
var items := []
var ghost: Node3D
var breath: AudioStreamPlayer3D
var ui: CanvasLayer
var hud: Control
var info: Label
var panel: Control
var playing := false
static var bright := 1.0
static var from_gate := false
static var quality := 1
var batches := {}
var moon_light: DirectionalLight3D
var cache := {}
var sfx := {}
var lockers := []
var near_locker = null
var hidden_in = null
var note_count := 0
var step_dist := 0.0
var beat := 0.0
var drip := 3.0
var scare_time := 20.0
var blackout := 0.0
var phantom: Node3D
var phantom_time := 0.0
var mist: MeshInstance3D
var clouds := []
var was_chasing := false
var has_lantern := false
var has_gate_key := false
var gate_open := false
var queen_awake := false
var gate_body: StaticBody3D
var braziers := []
var lit_order := 0
var ritual := 0.0
var ritual_on := false
var talk := []
var talk_time := 0.0
var talk_now := ""
var flags := {}
var checkpoint := Vector3.ZERO
const RITUAL_TIME := 40.0
var oil := 100.0
var hp := 100.0
var inv := {"ramuan": 0, "minyak": 0, "segel": 0, "kunci": 0}
var inside_castle := false
var cell_open := false
var raising := false
var raise_id := -1
var stun := 0.0
var hurt := 0.0
var wake := 0.0
var near_item = null
var hint := ""
var running := false
var move_id := -1
var look_id := -1
var run_id := -1
var move_origin := Vector2.ZERO
var move_vec := Vector2.ZERO
var yaw := 0.0
var pitch := 0.0
var t := 0.0
var msg_time := 0.0
var chasing := false
var lost := 0.0
var path := PackedVector2Array()
var path_timer := 0.0
var patrol := Vector2i(17, 17)
var exit_cell := Vector2i(17, 3)
var start_cell := Vector2i(17, 37)
const GATE_Z := 160.0
const SPAWN_Z := 395.0
var home := Vector2i(17, 17)

func _ready() -> void:
	get_tree().quit_on_go_back = false
	_build_map()
	_build_materials()
	_build_world()
	_build_outside()
	_build_props()
	_build_ruins()
	_build_extras()
	_build_audio()
	_build_items()
	_build_player()
	_build_ghost()
	_flush()
	_apply_quality()
	ui = CanvasLayer.new()
	add_child(ui)
	_show_menu()

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and playing:
		_pause()

# ---------- PETA ----------
func _carve(x: int, y: int, w: int, h: int, v: int = 1) -> void:
	for i in range(x, x + w):
		for j in range(y, y + h):
			grid[i][j] = v

func _build_map() -> void:
	for x in W:
		var col := []
		col.resize(H)
		col.fill(0)
		grid.append(col)
	_carve(8, 29, 19, 11, 2)   # halaman depan
	_carve(16, 26, 3, 3)       # gerbang
	_carve(10, 13, 15, 13)     # aula utama
	_carve(2, 16, 8, 2)        # lorong barat
	_carve(25, 16, 8, 2)       # lorong timur
	_carve(2, 3, 9, 11)        # perpustakaan
	_carve(4, 14, 2, 2)
	_carve(24, 3, 9, 11)       # kapel
	_carve(29, 14, 2, 2)
	_carve(2, 22, 5, 11)       # penjara
	_carve(4, 18, 2, 4)
	_carve(16, 8, 3, 5)        # lorong ratu
	_carve(12, 1, 11, 7)       # kamar ratu
	_carve(11, 5, 1, 1)
	_carve(16, 40, 3, 1, 2)   # gerbang luar
	for r in [[17, 33], [2, 3], [32, 3], [2, 32], [11, 25]]:
		_carve(r[0] - (1 if r[0] > 30 else 0), r[1] - (1 if r[1] > 31 else 0), 2, 2, 3)
	# pilar aula dan rak buku
	for x in [13, 17, 21]:
		for y in [16, 22]:
			grid[x][y] = 0
	for x in [4, 7]:
		for y in range(5, 11):
			grid[x][y] = 0
	for y in [25, 28]:
		for x in range(2, 6):
			grid[x][y] = 0
	astar.region = Rect2i(0, 0, W, H)
	astar.cell_size = Vector2(CELL, CELL)
	astar.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	astar.update()
	for x in W:
		for y in H:
			# hantu tidak bisa masuk tembok dan ruang aman
			if grid[x][y] == 0 or grid[x][y] == 3:
				astar.set_point_solid(Vector2i(x, y))
	guide.region = astar.region
	guide.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_NEVER
	guide.update()
	for x in W:
		for y in H:
			if grid[x][y] == 0:
				guide.set_point_solid(Vector2i(x, y))

func world_pos(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL, 0, c.y * CELL)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / CELL), 0, W - 1), clampi(roundi(p.z / CELL), 0, H - 1))

# ---------- TEKSTUR ----------
func _mat(name: String, scale: float, tint: Color = Color.WHITE) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load("res://aset/t/%s.jpg" % name)
	m.albedo_color = tint
	m.normal_enabled = true
	m.normal_texture = load("res://aset/t/%s_n.jpg" % name)
	m.normal_scale = 1.3
	m.roughness = 0.92
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m

func _build_materials() -> void:
	mats.wall = _mat("wall", 0.3, Color(0.82, 0.86, 0.9))
	mats.floor = _mat("floor", 0.33, Color(0.56, 0.61, 0.66))
	mats.ground = _mat("ground", 0.3, Color(0.7, 0.72, 0.75))
	mats.path = _mat("path", 0.35, Color(0.9, 0.88, 0.85))
	mats.wood = _mat("wood", 0.55)
	mats.bark = _mat("bark", 0.9, Color(0.6, 0.55, 0.52))

func _flat(c: Color, glow: float = 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if glow > 0.0:
		m.emission_enabled = true
		m.emission = Color(c.r, c.g, c.b)
		m.emission_energy_multiplier = glow
	return m

func _mesh(parent: Node, mesh: Mesh, mat: Material, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

func _box(size: Vector3) -> BoxMesh:
	var b := BoxMesh.new()
	b.size = size
	return b

func _cyl(top: float, bottom: float, h: float, sides: int = 10) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.radial_segments = sides
	c.rings = 1
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c

func _sphere(r: float, sides: int = 16) -> SphereMesh:
	var s := SphereMesh.new()
	s.radial_segments = sides
	s.rings = maxi(3, sides / 2)
	s.radius = r
	s.height = r * 2.0
	return s

# ---------- DUNIA ----------
func _build_world() -> void:
	env = Environment.new()
	var sky_shader := Shader.new()
	sky_shader.code = """shader_type sky;
float h(vec3 p) { return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453); }
void sky() {
	float up = clamp(EYEDIR.y, 0.0, 1.0);
	vec3 col = mix(vec3(0.075, 0.085, 0.13), vec3(0.006, 0.01, 0.03), pow(up, 0.45));
	vec3 cell = floor(EYEDIR * 220.0);
	float star = step(0.9965, h(cell)) * smoothstep(0.5, 0.0, length(fract(EYEDIR * 220.0) - 0.5));
	COLOR = col + vec3(star * (0.3 + 0.7 * h(cell + 3.0))) * smoothstep(0.02, 0.2, up);
}"""
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = sky_shader
	var sky := Sky.new()
	sky.sky_material = sky_mat
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 0.92
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.45, 0.5, 0.7)
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.13, 0.12, 0.15)
	env.fog_sky_affect = 0.0
	_apply_brightness()
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon_light = moon
	moon.light_color = Color(0.55, 0.66, 1.0)
	moon.light_energy = 0.7
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	moon.rotation_degrees = Vector3(-42, 25, 0)
	add_child(moon)

	var body := StaticBody3D.new()
	add_child(body)
	var floor_mesh := _box(Vector3(CELL, 0.2, CELL))
	var wall_mesh := _box(Vector3(CELL, HEIGHT, CELL))
	var wall_shape := BoxShape3D.new()
	wall_shape.size = wall_mesh.size
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for x in W:
		for y in H:
			var c := Vector2i(x, y)
			var p := world_pos(c)
			var v: int = grid[x][y]
			if v == 0:
				if x in [13, 17, 21] and y in [16, 22]:
					for h in [0.25, HEIGHT - 0.3]:
						_batch(_shared("cap", _box(Vector3(CELL + 0.5, 0.5, CELL + 0.5))), mats.floor, p + Vector3(0, h, 0))
				if _near_floor(c):
					_batch(wall_mesh, mats.wall, p + Vector3(0, HEIGHT / 2, 0))
					var cs := CollisionShape3D.new()
					cs.shape = wall_shape
					cs.position = p + Vector3(0, HEIGHT / 2, 0)
					body.add_child(cs)
				continue
			var yard := y >= 29 and x >= 8 and x <= 26
			_batch(floor_mesh, mats.ground if yard else mats.floor, p + Vector3(0, -0.1, 0))
			if not yard:
				if _is_hole(x, y):
					_shaft(p)
				else:
					_batch(floor_mesh, mats.wood, p + Vector3(0, HEIGHT + 0.1, 0))
				if y % 2 == 0:
					_batch(_shared("beam", _box(Vector3(CELL, 0.35, 0.4))), mats.wood, p + Vector3(0, HEIGHT - 0.17, 0), Basis(), 45.0)
			elif v == 2 and rng.randf() < 0.08 and c != start_cell:
				_dead_tree(p + Vector3(rng.randf_range(-1, 1), 0, rng.randf_range(-1, 1)), rng)
			if v == 1 and not yard and (x * 3 + y * 5) % 11 == 0:
				_torch(p, c)

	for c in [Vector2i(17, 33), Vector2i(2, 3), Vector2i(31, 3), Vector2i(2, 31), Vector2i(11, 25)]:
		var p := world_pos(c) + Vector3(CELL / 2, 0, CELL / 2)
		_mesh(self, _cyl(0.08, 0.1, 0.8), _flat(Color(0.8, 0.8, 0.75)), p + Vector3(0, 0.4, 0))
		_mesh(self, _sphere(0.1), _flat(Color(0.3, 0.6, 1.0), 4.0), p + Vector3(0, 0.9, 0))
		var l := OmniLight3D.new()
		l.light_color = Color(0.3, 0.55, 1.0)
		l.omni_range = 7.0
		l.position = p + Vector3(0, 1.4, 0)
		add_child(l)

	# altar matahari di kamar ratu
	var a := world_pos(exit_cell)
	_mesh(self, _box(Vector3(2.4, 1.0, 1.4)), mats.wood, a + Vector3(0, 0.5, 0))
	_mesh(self, _sphere(0.45), _flat(Color(0.25, 0.08, 0.05), 0.6), a + Vector3(0, 1.6, 0))

func _near_floor(c: Vector2i) -> bool:
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			var x: int = c.x + dx
			var y: int = c.y + dy
			if x >= 0 and y >= 0 and x < W and y < H and grid[x][y] != 0:
				return true
	return false

func _dead_tree(p: Vector3, rng: RandomNumberGenerator) -> void:
	_mesh(self, _cyl(0.08, 0.28, 3.6), mats.wood, p + Vector3(0, 1.8, 0))
	for i in 5:
		var pivot := Node3D.new()
		pivot.position = p + Vector3(0, rng.randf_range(1.8, 3.4), 0)
		pivot.rotation = Vector3(0, rng.randf() * TAU, rng.randf_range(0.6, 1.2))
		add_child(pivot)
		_mesh(pivot, _cyl(0.02, 0.09, 1.6), mats.wood, Vector3(0, 0.8, 0))

func _torch(p: Vector3, c: Vector2i) -> void:
	for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
		var n: Vector2i = c + d
		if grid[n.x][n.y] == 0:
			var pos := p + Vector3(d.x, 0, d.y) * (CELL / 2 - 0.3) + Vector3(0, 2.6, 0)
			_mesh(self, _cyl(0.09, 0.04, 0.55), mats.wood, pos + Vector3(0, -0.4, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var flame := _flame(pos, 1.0)
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.6, 0.28)
			l.omni_range = 11.0
			l.position = pos - Vector3(d.x, 0, d.y) * 0.45 + Vector3(0, 0.2, 0)
			add_child(l)
			torches.append({"light": l, "flame": flame, "phase": randf() * 10.0})
			return

func _flame(pos: Vector3, size: float, parent: Node = null) -> CPUParticles3D:
	var f := CPUParticles3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(0.16, 0.24) * size
	var m := _flat(Color(1.0, 0.45, 0.08, 0.8), 3.0)
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	var g := GradientTexture2D.new()
	g.fill = GradientTexture2D.FILL_RADIAL
	g.fill_from = Vector2(0.5, 0.5)
	g.fill_to = Vector2(0.5, 0.0)
	g.gradient = Gradient.new()
	g.gradient.set_color(0, Color(1, 1, 1, 1))
	g.gradient.set_color(1, Color(1, 1, 1, 0))
	m.albedo_texture = g
	q.material = m
	f.mesh = q
	f.amount = 9
	f.lifetime = 0.5
	f.direction = Vector3.UP
	f.spread = 12.0
	f.gravity = Vector3(0, 1.2 * size, 0)
	f.initial_velocity_min = 0.1 * size
	f.initial_velocity_max = 0.35 * size
	f.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	f.emission_sphere_radius = 0.04 * size
	var curve := Curve.new()
	curve.add_point(Vector2(0, 1))
	curve.add_point(Vector2(1, 0.1))
	f.scale_amount_curve = curve
	f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	f.position = pos
	(parent if parent else self).add_child(f)
	return f

# ---------- LUAR KASTIL ----------
func ground_y(z: float) -> float:
	return -18.0 * smoothstep(168.0, 340.0, z)

func path_x(z: float) -> float:
	return 68.0 + sin((z - GATE_Z) * 0.04) * 16.0 * clampf((z - 175.0) / 40.0, 0.0, 1.0)

func _strip(x0: Callable, x1: Callable, lift: float, mat: Material, cols: int) -> void:
	var z := GATE_Z + 1.8
	while z < 430.0:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for row in 5:
			var z2 := z + 4.0
			for i in cols:
				var f0 := float(i) / cols
				var f1 := float(i + 1) / cols
				var a := Vector3(lerpf(x0.call(z), x1.call(z), f0), ground_y(z) + lift, z)
				var b := Vector3(lerpf(x0.call(z), x1.call(z), f1), ground_y(z) + lift, z)
				var c := Vector3(lerpf(x0.call(z2), x1.call(z2), f1), ground_y(z2) + lift, z2)
				var d := Vector3(lerpf(x0.call(z2), x1.call(z2), f0), ground_y(z2) + lift, z2)
				for v in [a, b, c, a, c, d]:
					st.add_vertex(v)
			z = z2
		st.index()
		st.generate_normals()
		_mesh(self, st.commit(), mat, Vector3.ZERO)

func _build_outside() -> void:
	_strip(func(_z): return -40.0, func(_z): return 180.0, 0.0, mats.ground, 11)
	_strip(func(z): return path_x(z) - 2.2, func(z): return path_x(z) + 2.2, 0.06, mats.path, 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 21
	var trees := [_tree_mesh(3), _tree_mesh(8), _tree_mesh(15)]
	var bark: Material = mats.bark
	for i in 620:
		var z := rng.randf_range(172, 428)
		var x := rng.randf_range(-30, 170)
		if absf(x - path_x(z)) < 8.0 or absf(x - 68.0) < 17.0:
			continue
		var k := rng.randf_range(0.8, 1.7)
		var b := Basis(Vector3.UP, rng.randf() * TAU).scaled(Vector3.ONE * k)
		_batch(trees[i % 3], bark, Vector3(x, ground_y(z), z), b, 90.0)
	_forest_models()
	# kuburan, tiang gantungan, gagak
	for i in 70:
		var z := rng.randf_range(175, 375)
		var x := path_x(z) + rng.randf_range(4.0, 8.0) * (1 if i % 2 == 0 else -1)
		_grave(Vector3(x, ground_y(z), z), rng)
	for z in [205.0, 262.0, 330.0]:
		_gallows(Vector3(path_x(z) - 5.5, ground_y(z), z))

	var z := 182.0
	var side := 1.0
	while z < 390.0:
		var p := Vector3(path_x(z) + 3.0 * side, ground_y(z), z)
		_mesh(self, _cyl(0.07, 0.1, 2.0), mats.wood, p + Vector3(0, 1.0, 0))
		_model("Lantern_01", p + Vector3(0, 2.0, 0), 1.8, 0.0, 70.0)
		_mesh(self, _sphere(0.05, 6), _mat_cached("glowdot", Color(1.0, 0.65, 0.2), 6.0), p + Vector3(0, 2.25, 0))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.65, 0.3)
		l.light_energy = 1.6
		l.omni_range = 10.0
		l.position = p + Vector3(0, 2.5, 0)
		l.distance_fade_enabled = true
		l.distance_fade_begin = 30.0
		l.distance_fade_length = 8.0
		add_child(l)
		z += 28.0
		side = -side

	# gerbang, menara, dan bulan
	var stone: Material = mats.wall
	var window := _flat(Color(0.008, 0.008, 0.012))
	var lit := _flat(Color(0.55, 0.75, 0.5), 2.5)
	lit.disable_fog = true
	for t_def in [[60.0, 160.0, 24.0, 0.0], [76.0, 160.0, 24.0, 0.0], [30.0, 160.0, 13.0, 0.0], [106.0, 160.0, 13.0, 0.0],
			[68.0, 40.0, 52.0, HEIGHT + 0.3], [46.0, 56.0, 38.0, HEIGHT + 0.3], [90.0, 56.0, 38.0, HEIGHT + 0.3]]:
		var h: float = t_def[2]
		var base: float = t_def[3]
		var p := Vector3(t_def[0], base, t_def[1])
		_mesh(self, _cyl(2.3, 2.8, h), stone, p + Vector3(0, h / 2, 0))
		if int(t_def[0]) in [30, 76, 46]:
			# puncak runtuh
			for n in 9:
				var a := TAU * n / 9.0
				var tall := rng.randf_range(0.5, 3.2)
				_mesh(self, _box(Vector3(1.3, tall, 0.7)), stone, p + Vector3(sin(a) * 2.0, h + tall / 2, cos(a) * 2.0)).rotation.y = a
		else:
			_mesh(self, _cyl(0.0, 3.4, 7.0), _flat(Color(0.05, 0.06, 0.07)), p + Vector3(0, h + 3.5, 0))
		for n in 2:
			_mesh(self, _box(Vector3(0.5, 1.1, 0.2)), lit if int(t_def[0]) == 68 and n == 0 else window, p + Vector3(0, h - 3.0 - n * 4.0, 2.6))
	_mesh(self, _box(Vector3(12.0, 3.0, 2.0)), stone, Vector3(68, HEIGHT + 1.5, GATE_Z))
	_mesh(self, _box(Vector3(34.0, 16.0, 16.0)), stone, Vector3(68, HEIGHT + 8.3, 46))
	_build_moon()

# ---------- MODEL 3D ----------
func _model(name: String, pos: Vector3, size: float, turn: float = 0.0, far: float = 40.0, parent: Node = null) -> Node3D:
	var key := "scene_" + name
	if not cache.has(key):
		cache[key] = load("res://aset/m/%s/%s_1k.gltf" % [name, name])
	var n: Node3D = cache[key].instantiate()
	n.position = pos
	n.rotation.y = turn
	n.scale = Vector3.ONE * size
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if far > 0.0:
			mi.visibility_range_end = far
		if far < 30.0:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(parent if parent else self).add_child(n)
	return n

func _ground_at(x: float, z: float) -> Vector3:
	return Vector3(x, ground_y(z), z)

func _lamp_light(pos: Vector3, color: Color, energy: float, reach: float) -> OmniLight3D:
	var l := OmniLight3D.new()
	l.light_color = color
	l.light_energy = energy
	l.omni_range = reach
	l.position = pos
	l.distance_fade_enabled = true
	l.distance_fade_begin = 28.0
	l.distance_fade_length = 8.0
	add_child(l)
	return l

func _forest_models() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var kinds := [["dead_tree_trunk", 10, 1.0, 1.5, 34.0], ["dead_tree_trunk_02", 9, 0.9, 1.3, 36.0], ["boulder_01", 26, 0.8, 2.4, 45.0],
		["dry_branches_medium_01", 30, 1.0, 1.8, 24.0], ["fern_02", 130, 0.9, 1.8, 24.0]]
	for k in kinds:
		for i in k[1]:
			var z := rng.randf_range(170, 405)
			var x := path_x(z) + rng.randf_range(3.6, 14.0) * (1 if rng.randf() < 0.5 else -1)
			_model(k[0], _ground_at(x, z), rng.randf_range(k[2], k[3]), rng.randf() * TAU, k[4])
	for x in [59.5, 76.5]:
		var at := _ground_at(x, 164.0)
		_model("stone_fire_pit", at + Vector3(0, 0.2, 0), 1.1, 0.0, 120.0)
		_flame(at + Vector3(0, 0.6, 0), 3.0)
		_lamp_light(at + Vector3(0, 2.0, 0), Color(1.0, 0.5, 0.18), 3.5, 18.0).distance_fade_begin = 60.0
	# perkemahan tempat terbangun
	var camp := _ground_at(path_x(384) + 3.2, 384)
	_model("stone_fire_pit", camp + Vector3(0, 0.1, 0), 1.2, 0.0, 60.0)
	_flame(camp + Vector3(0, 0.35, 0), 1.6)
	_lamp_light(camp + Vector3(0, 1.0, 0), Color(1.0, 0.55, 0.2), 2.2, 9.0)
	_model("wooden_crate_02", camp + Vector3(1.6, 0, -1.2), 1.3, 0.6)
	_model("wine_barrel_01", camp + Vector3(1.8, 0, 0.6), 1.1)
	_model("dead_tree_trunk", camp + Vector3(0.2, 0.15, 2.0), 1.0, 0.2)
	# kuburan tua tempat kunci gerbang
	var gz := 232.0
	var gx := path_x(gz) - 7.0
	for row in 3:
		for col in 3:
			if row == 1 and col == 1:
				continue
			_grave(_ground_at(gx + (col - 1) * 2.0, gz + (row - 1) * 2.6), rng)
	_lamp_light(_ground_at(gx, gz) + Vector3(0, 2.0, 0), Color(0.4, 0.9, 0.6), 1.5, 9.0)

func _castle_models() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	# lampu gantung
	for p in [Vector3(54, 0, 64), Vector3(82, 0, 64), Vector3(54, 0, 90), Vector3(82, 0, 90), Vector3(24, 0, 30), Vector3(112, 0, 30)]:
		_model("lantern_chandelier_01", p + Vector3(0, HEIGHT, 0), 1.8, rng.randf() * TAU, 40.0)
		_lamp_light(p + Vector3(0, HEIGHT - 1.3, 0), Color(1.0, 0.68, 0.36), 1.4, 11.0)
	_model("Chandelier_02", Vector3(68, HEIGHT - 1.8, 14), 2.0, 0.0, 45.0)
	_lamp_light(Vector3(68, 2.8, 14), Color(0.75, 0.55, 1.0), 1.6, 14.0)
	# meja perjamuan
	for x in [50.0, 86.0]:
		for i in 3:
			_model("WoodenTable_01", Vector3(x, 0, 71.0 + i * 3.1), 1.7, PI / 2, 40.0)
		_solid(Vector3(x, 0, 74.1), Vector3(1.2, 1.0, 9.2))
		for i in 4:
			for side in [-1.0, 1.0]:
				_model("WoodenChair_01", Vector3(x + side * 1.15, 0, 70.5 + i * 2.4), 0.65, -side * PI / 2 + rng.randf_range(-0.5, 0.5), 24.0)
	# perisai dan pedang di dinding
	for x in [38.2, 97.8]:
		for z in [56.0, 80.0, 92.0]:
			var turn := PI / 2 if x < 68.0 else -PI / 2
			_model("kite_shield", Vector3(x, 2.7, z), 1.2, turn, 28.0)
			for lean in [-0.7, 0.7]:
				var sword := _model("antique_estoc", Vector3(x, 2.3, z - lean), 1.2, turn, 28.0)
				sword.rotate_object_local(Vector3.FORWARD, lean)
	# tong, peti, rak
	for p in [Vector3(39.5, 0, 100), Vector3(39.6, 0, 98.8), Vector3(96.5, 0, 52), Vector3(7, 0, 89), Vector3(7, 0, 90.4), Vector3(24.5, 0, 127), Vector3(24.6, 0, 125.6), Vector3(10, 0, 65), Vector3(126, 0, 70)]:
		_model("wine_barrel_01", p, 1.3, rng.randf() * TAU, 30.0)
		_solid(p, Vector3(0.9, 1.1, 0.9))
	for p in [Vector3(40.6, 0, 99.6), Vector3(95, 0, 51.5), Vector3(8.5, 0, 127), Vector3(40, 0, 51.5), Vector3(128, 0, 8)]:
		_model("wooden_crate_02", p, 1.6, rng.randf() * TAU, 30.0)
		_solid(p, Vector3(1.1, 0.8, 1.6))
	for p in [[Vector3(10, 0, 6.6), 0.0], [Vector3(20, 0, 6.6), 0.0], [Vector3(34, 0, 6.6), 0.0], [Vector3(6.6, 0, 46), PI / 2], [Vector3(41.6, 0, 34), -PI / 2]]:
		_model("wooden_bookshelf_worn", p[0], 1.6, p[1], 30.0)
		_solid(p[0], Vector3(1.2, 2.5, 1.2))
	# kamar Ratu
	_model("GothicBed_01", Vector3(52, 0, 6.5), 1.7, 0.0, 45.0)
	_solid(Vector3(52, 0, 6.5), Vector3(2.5, 1.2, 3.4))
	_model("treasure_chest", Vector3(60, 0, 3.4), 1.5, 0.0, 30.0)
	_model("treasure_chest", Vector3(77, 0, 3.4), 1.5, 0.0, 30.0)
	# tungku teka-teki
	for b in [["Timur", Vector3(92, 0, 66)], ["Barat", Vector3(46, 0, 58)], ["Utara", Vector3(68, 0, 54)], ["Selatan", Vector3(68, 0, 97)]]:
		var p: Vector3 = b[1]
		_model("stone_fire_pit", p + Vector3(0, 0.2, 0), 1.3, 0.0, 45.0)
		_solid(p, Vector3(1.4, 0.6, 1.4))
		var flame := _flame(p + Vector3(0, 0.6, 0), 2.2)
		flame.visible = false
		var light := _lamp_light(p + Vector3(0, 1.5, 0), Color(1.0, 0.5, 0.15), 3.0, 14.0)
		light.visible = false
		var marker := Node3D.new()
		marker.position = p + Vector3(0, 0.6, 0)
		add_child(marker)
		var br := {"name": b[0], "flame": flame, "light": light, "pos": p, "lit": false}
		braziers.append(br)
		items.append({"type": "tungku", "node": marker, "brazier": br})

func _light_brazier(br: Dictionary) -> void:
	var order := ["Timur", "Barat", "Utara", "Selatan"]
	if br.lit or queen_awake:
		return
	if br.name != order[lit_order]:
		lit_order = 0
		for b in braziers:
			b.lit = false
			b.flame.visible = false
			b.light.visible = false
		blackout = 2.5
		_play("scream", 0.6)
		_say(["Semua api padam. Urutannya salah.", "Catatan di meja mungkin berisi petunjuk."])
		return
	br.lit = true
	br.flame.visible = true
	br.light.visible = true
	lit_order += 1
	_play("pickup", 0.6 + lit_order * 0.15)
	if lit_order == 4:
		queen_awake = true
		wake = 9.0
		checkpoint = Vector3(68, 0, 92)
		_spawn_item("kunci", Vector2i(9, 4))
		_play("creak", 0.4)
		_play("scream", 0.7)
		_say(["Lantai bergetar. Sesuatu terbangun di dalam kastil.", "Suara perempuan: \"Siapa... yang menyalakan apiku?\"", "Kunci penjara ada di perpustakaan. Sembunyilah di lemari kalau dia datang."])

func _say(lines: Array) -> void:
	talk = lines.duplicate()
	talk_time = 0.0

func _once(key: String, lines: Array) -> void:
	if not flags.has(key):
		flags[key] = true
		_say(lines)

# ---------- HIASAN ----------
func _shared(key: String, mesh: Mesh) -> Mesh:
	if not cache.has(key):
		cache[key] = mesh
	return cache[key]

func _batch(mesh: Mesh, mat: Material, pos: Vector3, basis: Basis = Basis(), far: float = 0.0) -> void:
	var size := 48.0 if pos.z > 170.0 else 12.0
	var chunk := Vector2i(floori(pos.x / size), floori(pos.z / size))
	var key := [mesh, mat, chunk, far]
	if not batches.has(key):
		batches[key] = {"center": Vector3((chunk.x + 0.5) * size, pos.y, (chunk.y + 0.5) * size), "list": []}
	batches[key].list.append(Transform3D(basis, pos - batches[key].center))

func _flush() -> void:
	for key in batches:
		var e: Dictionary = batches[key]
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = key[0]
		mm.instance_count = e.list.size()
		for i in e.list.size():
			mm.set_instance_transform(i, e.list[i])
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = key[1]
		mi.position = e.center
		if key[3] > 0.0:
			mi.visibility_range_end = key[3]
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	batches.clear()

func _tree_mesh(seed_value: int) -> Mesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var st := SurfaceTool.new()
	var limb := func(from: Vector3, to: Vector3, r0: float, r1: float):
		var c := _cyl(r1, r0, from.distance_to(to), 5)
		var up := (to - from).normalized()
		var side := up.cross(Vector3.FORWARD).normalized()
		st.append_from(c, 0, Transform3D(Basis(side, up, side.cross(up)), (from + to) / 2))
	var p := Vector3.ZERO
	for i in 4:
		var next := p + Vector3(rng.randf_range(-0.45, 0.45), 1.4, rng.randf_range(-0.45, 0.45))
		limb.call(p, next, 0.34 - i * 0.065, 0.28 - i * 0.065)
		if i > 0:
			for n in 2:
				var a := rng.randf() * TAU
				var elbow := next + Vector3(cos(a), rng.randf_range(0.2, 0.8), sin(a)) * rng.randf_range(0.8, 1.6)
				limb.call(next, elbow, 0.11, 0.05)
				for claw in 2:
					limb.call(elbow, elbow + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.5, 0.6), rng.randf_range(-0.7, 0.7)), 0.05, 0.0)
		p = next
	return st.commit()

func _part(key: String, mesh: Mesh, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, far: float = 34.0) -> void:
	_batch(_shared(key, mesh), mat, pos, Basis.from_euler(rot), far)

func _box_part(size: Vector3, mat: Material, pos: Vector3, rot: Vector3 = Vector3.ZERO, far: float = 34.0) -> void:
	_part("b" + str(size), _box(size), mat, pos, rot, far)

func _solid(pos: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	cs.shape = shape
	body.add_child(cs)
	body.position = pos + Vector3(0, size.y / 2, 0)
	add_child(body)

func _mat_cached(key: String, color: Color, glow: float = 0.0) -> Material:
	if not cache.has(key):
		cache[key] = _flat(color, glow)
	return cache[key]

func _grave(p: Vector3, rng: RandomNumberGenerator) -> void:
	var tilt := Vector3(rng.randf_range(-0.25, 0.1), rng.randf_range(-0.4, 0.4), rng.randf_range(-0.25, 0.25))
	if rng.randf() < 0.5:
		_box_part(Vector3(0.7, 1.0, 0.18), mats.wall, p + Vector3(0, 0.45, 0), tilt, 50.0)
	else:
		_box_part(Vector3(0.14, 1.3, 0.12), mats.wood, p + Vector3(0, 0.6, 0), tilt, 50.0)
		_box_part(Vector3(0.75, 0.13, 0.12), mats.wood, p + Vector3(0, 0.9, 0), tilt, 50.0)

func _gallows(p: Vector3) -> void:
	_box_part(Vector3(0.25, 4.5, 0.25), mats.wood, p + Vector3(0, 2.25, 0), Vector3.ZERO, 70.0)
	_box_part(Vector3(2.0, 0.22, 0.22), mats.wood, p + Vector3(0.9, 4.4, 0), Vector3.ZERO, 70.0)
	_box_part(Vector3(0.04, 1.3, 0.04), _mat_cached("rope", Color(0.3, 0.24, 0.14)), p + Vector3(1.75, 3.7, 0), Vector3.ZERO, 50.0)
	_part("noose", _torus(0.12, 0.17), cache.rope, p + Vector3(1.75, 2.95, 0), Vector3(PI / 2, 0, 0), 50.0)
	var black := _mat_cached("raven", Color(0.01, 0.01, 0.015))
	_part("crow", _sphere(0.18, 6), black, p + Vector3(0.6, 4.68, 0), Vector3.ZERO, 45.0)
	_part("crowhead", _sphere(0.09, 6), black, p + Vector3(0.6, 4.86, 0.14), Vector3.ZERO, 45.0)

func _torus(inner: float, outer: float) -> TorusMesh:
	var t_mesh := TorusMesh.new()
	t_mesh.inner_radius = inner
	t_mesh.outer_radius = outer
	t_mesh.rings = 12
	t_mesh.ring_segments = 6
	return t_mesh

func _build_props() -> void:
	var red := _mat_cached("red", Color(0.28, 0.02, 0.03))
	var iron := _mat_cached("iron", Color(0.17, 0.17, 0.19))
	var steel := _mat_cached("steel", Color(0.38, 0.4, 0.45))
	var bone := _mat_cached("bone", Color(0.62, 0.58, 0.47))
	var gold := _mat_cached("gold", Color(0.55, 0.4, 0.12))
	var candle := _mat_cached("candle", Color(1.0, 0.65, 0.25), 4.0)
	var black := _mat_cached("black", Color(0.02, 0.015, 0.02))
	var web := _mat_cached("web", Color(0.8, 0.82, 0.85, 0.14))
	web.cull_mode = BaseMaterial3D.CULL_DISABLED
	var rng := RandomNumberGenerator.new()
	rng.seed = 99
	_castle_models()
	# karpet merah menuju Ratu
	var z := 33.0
	while z < 110.0:
		_box_part(Vector3(3.0, 0.03, 4.0), red, Vector3(68, 0.02, z + 2.0), Vector3.ZERO, 40.0)
		for x in [-1.5, 1.5]:
			_box_part(Vector3(0.1, 0.04, 4.0), gold, Vector3(68 + x, 0.025, z + 2.0))
		z += 4.0
	# spanduk robek dan lukisan
	for x in [38.1, 97.9]:
		for zz in [58.0, 86.0, 96.0]:
			for i in 4:
				var drop := rng.randf_range(1.6, 2.8)
				_box_part(Vector3(0.05, snappedf(drop, 0.2), 0.34), red, Vector3(x, 4.4 - drop / 2, zz + i * 0.36))
			_box_part(Vector3(0.08, 0.1, 1.7), gold, Vector3(x, 4.45, zz + 0.54))
	# perpustakaan: buku di rak
	var books := [red, _mat_cached("bk1", Color(0.06, 0.14, 0.1)), _mat_cached("bk2", Color(0.2, 0.13, 0.05)), _mat_cached("bk3", Color(0.08, 0.08, 0.2))]
	for cx in [4, 7]:
		for side in [-2.04, 2.04]:
			var x: float = cx * CELL + side
			for level in [0.6, 1.7, 2.8]:
				var zz := 18.3
				while zz < 41.5:
					var h := snappedf(rng.randf_range(0.5, 0.85), 0.1)
					_box_part(Vector3(0.14, h, 0.24), books[rng.randi() % 4], Vector3(x, level + h / 2, zz), Vector3.ZERO, 26.0)
					zz += rng.randf_range(0.27, 0.5)
				_box_part(Vector3(0.3, 0.1, 23.8), mats.wood, Vector3(x, level - 0.05, 29.9))
	for i in 40:
		_box_part(Vector3(0.4, 0.08, 0.3), books[i % 4], Vector3(rng.randf_range(9, 39), 0.06, rng.randf_range(11, 51)), Vector3(0, rng.randf() * TAU, 0), 26.0)
	# kapel: bangku dan salib
	for zz in [23.0, 29.0, 35.0, 41.0]:
		for x in [104.0, 116.0]:
			var turn := Vector3(0, rng.randf_range(-0.15, 0.15), 0)
			_box_part(Vector3(4.0, 0.12, 0.6), mats.wood, Vector3(x, 0.55, zz), turn)
			_box_part(Vector3(4.0, 0.8, 0.12), mats.wood, Vector3(x, 0.8, zz + 0.35), turn)
			_solid(Vector3(x, 0, zz + 0.1), Vector3(4.0, 1.1, 0.7))
	_box_part(Vector3(0.35, 3.6, 0.25), mats.wood, Vector3(110, 2.2, 10.4))
	_box_part(Vector3(1.9, 0.35, 0.25), mats.wood, Vector3(110, 3.0, 10.4))
	# penjara: jeruji, rantai, tulang
	for zz in [100.0, 112.0]:
		for i in 38:
			for side in [-2.08, 2.08]:
				_part("bar", _cyl(0.035, 0.035, 3.4, 5), iron, Vector3(6.3 + i * 0.42, 1.7, zz + side))
	for i in 18:
		var p := Vector3(rng.randf_range(8, 25), 0, rng.randf_range(88, 128))
		for n in 8:
			_part("link", _torus(0.05, 0.09), iron, p + Vector3(0, HEIGHT - 0.1 - n * 0.15, 0), Vector3(PI / 2, (n % 2) * PI / 2, 0))
	for i in 14:
		var p := Vector3(rng.randf_range(7, 25), 0.14, rng.randf_range(87, 129))
		_part("skull", _sphere(0.16, 8), bone, p)
		for x in [-0.06, 0.06]:
			_part("eye", _sphere(0.035, 5), black, p + Vector3(x, 0.02, 0.14))
		for n in 3:
			_box_part(Vector3(0.6, 0.06, 0.06), bone, p + Vector3(rng.randf_range(-0.7, 0.7), -0.08, rng.randf_range(-0.7, 0.7)), Vector3(0, rng.randf() * TAU, 0))
	# kamar Ratu: takhta dan peti mati
	_box_part(Vector3(4.0, 0.3, 2.4), mats.floor, Vector3(68, 0.15, 4.0))
	_box_part(Vector3(1.6, 1.0, 1.0), mats.wood, Vector3(68, 0.8, 3.6))
	_box_part(Vector3(1.8, 3.4, 0.3), mats.wood, Vector3(68, 2.0, 2.9))
	_box_part(Vector3(1.2, 2.4, 0.05), red, Vector3(68, 2.2, 3.08))
	_solid(Vector3(68, 0, 3.8), Vector3(2.0, 2.0, 1.6))
	for p in [Vector3(51, 0, 10), Vector3(85, 0, 10), Vector3(51, 0, 22), Vector3(85, 0, 22), Vector3(40, 0, 118), Vector3(98, 0, 122)]:
		_box_part(Vector3(1.1, 0.7, 2.4), black, p + Vector3(0, 0.35, 0), Vector3(0, rng.randf_range(-0.2, 0.2), 0))
		_box_part(Vector3(0.1, 0.03, 1.1), gold, p + Vector3(0, 0.72, 0))
		_box_part(Vector3(0.55, 0.03, 0.1), gold, p + Vector3(0, 0.72, -0.25))
		_solid(p, Vector3(1.1, 0.7, 2.4))
	# halaman: nisan
	for i in 46:
		var x := rng.randf_range(36, 56) if i % 2 == 0 else rng.randf_range(80, 100)
		_grave(Vector3(x, 0, rng.randf_range(120, 153)), rng)
	# sarang laba-laba di sudut ruangan
	var tri := ArrayMesh.new()
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([Vector3.ZERO, Vector3(2.2, 0, 0), Vector3(0, 0, 2.2)])
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.UP, Vector3.UP, Vector3.UP])
	tri.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	for r in [[10, 13, 15, 13], [2, 3, 9, 11], [24, 3, 9, 11], [2, 22, 7, 11], [12, 1, 11, 7]]:
		var x0: float = r[0] * CELL - 2.0
		var z0: float = r[1] * CELL - 2.0
		var x1: float = x0 + r[2] * CELL
		var z1: float = z0 + r[3] * CELL
		for c in [[x0, z0, 0.0], [x1, z0, -PI / 2], [x1, z1, PI], [x0, z1, PI / 2]]:
			_batch(tri, web, Vector3(c[0], HEIGHT - 0.5, c[1]), Basis(Vector3.UP, c[2]), 30.0)

func _wind_sound() -> AudioStreamWAV:
	var low := [0.0]
	var samples := _synth(6.0, func(x):
		low[0] = lerpf(low[0], randf_range(-1, 1), 0.12)
		var phase: float = x / 6.0 * TAU
		var swell := 0.45 + 0.3 * sin(phase * 2.0) + 0.2 * sin(phase * 5.0)
		return low[0] * swell + sin(TAU * 420.0 * x + sin(phase * 3.0) * 40.0) * maxf(0.0, sin(phase)) * 0.05)
	return _wav(samples, true, 0.8)

# ---------- GRAFIS ----------
func _apply_quality() -> void:
	var vp := get_viewport()
	vp.scaling_3d_scale = [0.6, 0.8, 1.0][quality]
	vp.msaa_3d = Viewport.MSAA_2X if quality == 2 else Viewport.MSAA_DISABLED
	vp.mesh_lod_threshold = [6.0, 3.0, 1.0][quality]
	Engine.max_fps = 60
	moon_light.shadow_enabled = quality == 2
	lamp.shadow_enabled = quality > 0
	env.glow_enabled = quality > 0

func _quality_name() -> String:
	return "Grafis: " + ["Rendah", "Sedang", "Tinggi"][quality]

# ---------- BULAN, RERUNTUHAN, TAMBAHAN ----------
func _sky_quad(tex: Texture2D, size: Vector2, pos: Vector3, color: Color, add: bool) -> MeshInstance3D:
	var q := QuadMesh.new()
	q.size = size
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	m.albedo_texture = tex
	m.albedo_color = color
	m.disable_fog = true
	if add:
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	return _mesh(self, q, m, pos)

func _build_moon() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	var noise := FastNoiseLite.new()
	noise.seed = 11
	noise.frequency = 0.025
	var craters := []
	for i in 26:
		craters.append([Vector2(rng.randf_range(30, 226), rng.randf_range(30, 226)), rng.randf_range(4, 22)])
	var moon := Image.create(256, 256, false, Image.FORMAT_RGBA8)
	var halo := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	var cloud := Image.create(256, 64, false, Image.FORMAT_RGBA8)
	for x in 256:
		for y in 256:
			var p := Vector2(x, y)
			var d := p.distance_to(Vector2(128, 128)) / 126.0
			if d > 1.0:
				continue
			var v := 0.82 + noise.get_noise_2d(x, y) * 0.3
			for c in craters:
				var k: float = p.distance_to(c[0]) / c[1]
				if k < 1.0:
					v -= 0.13 * (1.0 - k * k)
				elif k < 1.25:
					v += 0.05
			v *= 1.0 - 0.4 * pow(d, 4.0)
			moon.set_pixel(x, y, Color(v, v * 0.98, v * 0.92, clampf((1.0 - d) * 60.0, 0.0, 1.0)))
	for x in 128:
		for y in 128:
			var d := Vector2(x - 64, y - 64).length() / 64.0
			halo.set_pixel(x, y, Color(1, 1, 1, pow(clampf(1.0 - d, 0.0, 1.0), 2.0)))
	for x in 256:
		for y in 64:
			var edge := clampf(1.0 - Vector2((x - 128) / 128.0, (y - 32) / 32.0).length(), 0.0, 1.0)
			cloud.set_pixel(x, y, Color(1, 1, 1, edge * clampf(0.6 + noise.get_noise_2d(x, y * 4.0), 0.0, 1.0)))
	var at := Vector3(30, 130, -220)
	_sky_quad(ImageTexture.create_from_image(halo), Vector2(150, 150), at + Vector3(0, 0, -2), Color(0.35, 0.45, 0.62, 0.8), true)
	_sky_quad(ImageTexture.create_from_image(moon), Vector2(46, 46), at, Color(1.1, 1.12, 1.15), false)
	var ct := ImageTexture.create_from_image(cloud)
	for i in 4:
		clouds.append(_sky_quad(ct, Vector2(130, 24), at + Vector3(-160 + i * 90, rng.randf_range(-26, 20), 8), Color(0.07, 0.08, 0.13, 0.92), false))

func _is_hole(x: int, y: int) -> bool:
	var hall := x >= 10 and x < 25 and y >= 13 and y < 26
	var chapel := x >= 24 and x < 33 and y >= 3 and y < 14
	return (hall or chapel) and (x * 7 + y * 13) % 23 == 0

func _shaft(p: Vector3) -> void:
	if not cache.has("beam_light"):
		var m := _flat(Color(0.45, 0.6, 0.85, 0.055))
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		cache.beam_light = m
	_mesh(self, _cyl(0.9, 1.7, HEIGHT, 10), cache.beam_light, p + Vector3(0, HEIGHT / 2, 0)).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var l := OmniLight3D.new()
	l.light_color = Color(0.55, 0.7, 1.0)
	l.light_energy = 1.3
	l.omni_range = 6.0
	l.position = p + Vector3(0, 3.0, 0)
	l.distance_fade_enabled = true
	l.distance_fade_begin = 20.0
	l.distance_fade_length = 6.0
	add_child(l)
	for i in 6:
		_box_part(Vector3(0.9, 0.3, 0.6), mats.wall, p + Vector3(sin(i * 2.1) * 1.3, 0.12, cos(i * 1.7) * 1.3), Vector3(0.2 * i, i, 0.1))

func _build_ruins() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 55
	var crack := _mat_cached("crack", Color(0.015, 0.015, 0.02))
	var ivy := _mat_cached("ivy", Color(0.05, 0.11, 0.05))
	var leaf := _shared("leaf", _sphere(0.2, 5))
	for x in W:
		for y in H:
			if grid[x][y] == 0:
				continue
			for d in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
				var n: Vector2i = Vector2i(x, y) + d
				if n.x < 0 or n.y < 0 or n.x >= W or n.y >= H or grid[n.x][n.y] != 0:
					continue
				var out := Vector3(d.x, 0, d.y)
				var side := Vector3(d.y, 0, d.x)
				var face := world_pos(Vector2i(x, y)) + out * (CELL / 2 - 0.03)
				var roll := rng.randf()
				if roll < 0.16:
					var at := face + side * rng.randf_range(-1.2, 1.2) + Vector3(0, rng.randf_range(2.0, 4.6), 0)
					for i in 6:
						var lean := rng.randf_range(-0.8, 0.8)
						var size := Vector3(0.05, 0.55, 0.05)
						_box_part(size, crack, at, Vector3(0, 0, lean) if d.x == 0 else Vector3(lean, 0, 0), 28.0)
						at += side * sin(lean) * -0.45 + Vector3(0, -0.45, 0)
				elif roll < 0.32:
					var top := face + side * rng.randf_range(-1.4, 1.4) + Vector3(0, HEIGHT if y < 29 else rng.randf_range(2.5, 5.0), 0)
					for i in 22:
						var drop := rng.randf() * rng.randf() * 3.0
						var at := top + side * rng.randf_range(-0.6, 0.6) * (1.0 - drop / 3.5) + Vector3(0, -drop, 0)
						var flat := Vector3(0.4 if d.x != 0 else 1.0, 1.0, 0.4 if d.y != 0 else 1.0)
						_batch(leaf, ivy, at - out * 0.04, Basis().scaled(flat * rng.randf_range(0.6, 1.3)), 30.0)
				elif roll < 0.42:
					var at := face - out * 0.5 + side * rng.randf_range(-1.5, 1.5)
					for i in 7:
						var k := rng.randf_range(0.15, 0.55)
						_batch(_shared("rubble", _box(Vector3.ONE)), mats.wall, at + Vector3(rng.randf_range(-0.5, 0.5), k * 0.3, rng.randf_range(-0.5, 0.5)),
							Basis.from_euler(Vector3(rng.randf(), rng.randf() * 3.0, rng.randf())).scaled(Vector3.ONE * k), 30.0)
	# tembok luar jebol di bagian atas
	for i in 90:
		var x := rng.randf_range(30, 106)
		var z: float = [114.0, 158.0][i % 2]
		if absf(x - 68.0) < 7.0:
			continue
		var h := snappedf(rng.randf_range(0.4, 2.4), 0.4)
		_box_part(Vector3(1.6, h, 1.2), mats.wall, Vector3(x, HEIGHT + h / 2, z), Vector3(0, 0, rng.randf_range(-0.15, 0.15)), 200.0)

func _build_extras() -> void:
	var iron := _mat_cached("iron", Color(0.17, 0.17, 0.19))
	# lemari persembunyian: posisi dan arah hadap
	for e in [[Vector3(38.7, 0, 68), PI / 2], [Vector3(97.3, 0, 68), -PI / 2], [Vector3(6.7, 0, 24), PI / 2],
			[Vector3(129.3, 0, 40), -PI / 2], [Vector3(6.7, 0, 104), PI / 2], [Vector3(80, 0, 2.7), 0.0]]:
		var n := Node3D.new()
		n.position = e[0]
		n.rotation.y = e[1]
		add_child(n)
		_model("GothicCabinet_01", Vector3.ZERO, 1.15, 0.0, 45.0, n)
		lockers.append({"node": n, "front": n.position + n.basis.z * 1.3, "yaw": e[1] + PI})
	# catatan tua
	var paper := _flat(Color(0.85, 0.76, 0.55), 0.8)
	var spots := [Vector3(68, 0.9, 182), Vector3(50, 1.25, 74), Vector3(16, 0.9, 44), Vector3(110, 0.9, 16), Vector3(16, 0.9, 118)]
	var texts := [
		"\"Siapa pun yang membaca ini, pulanglah. Kastil itu sudah mati sejak matahari padam.\"",
		"\"Nyalakan api seperti langit: matahari terbit di Timur lalu tenggelam di Barat. Bulan datang dari Utara lalu pergi ke Selatan.\"",
		"\"Ratu memintaku mencari cara menghentikan kematian. Satu-satunya cara: menghentikan waktu. Menyegel matahari.\"",
		"\"Dia bukan lagi Ratu kami. Tiga segel itu kami sebar agar tak seorang pun tergoda membukanya sendirian.\"",
		"\"Untuk kesatriaku: kalau kau lupa segalanya, ingatlah ini. Aku tidak marah. Aku hanya lelah. Bangunkan pagi untukku.\""]
	for i in spots.size():
		var n := Node3D.new()
		var p: Vector3 = spots[i]
		p.y += ground_y(p.z)
		n.position = p
		add_child(n)
		var sheet := _mesh(n, _box(Vector3(0.34, 0.44, 0.02)), paper, Vector3.ZERO)
		sheet.rotation.x = -0.35
		items.append({"type": "catatan", "node": n, "text": texts[i], "no": i + 1})
	# kabut merayap
	var shader := Shader.new()
	shader.code = """shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, blend_mix;
uniform sampler2D noise : repeat_enable;
varying vec3 world;
void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }
void fragment() {
	float a = texture(noise, world.xz * 0.06 + vec2(TIME * 0.012, TIME * 0.007)).r;
	float b = texture(noise, world.xz * 0.11 - vec2(TIME * 0.01, 0.0)).r;
	float edge = 1.0 - smoothstep(0.25, 0.5, distance(UV, vec2(0.5)));
	float close = smoothstep(1.0, 4.0, length(VERTEX));
	ALBEDO = vec3(0.3, 0.36, 0.45);
	ALPHA = smoothstep(0.4, 0.85, a * 0.6 + b * 0.4) * edge * close * 0.27;
}"""
	var tex := NoiseTexture2D.new()
	tex.seamless = true
	var fn := FastNoiseLite.new()
	fn.frequency = 0.02
	tex.noise = fn
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("noise", tex)
	var plane := PlaneMesh.new()
	plane.size = Vector2(36, 36)
	mist = _mesh(self, plane, mat, Vector3.ZERO)

# ---------- SUARA ----------
func _wav(samples: PackedFloat32Array, loop: bool = false, peak: float = 0.9) -> AudioStreamWAV:
	var top := 0.001
	for v in samples:
		top = maxf(top, absf(v))
	var data := PackedByteArray()
	data.resize(samples.size() * 2)
	for i in samples.size():
		data.encode_s16(i * 2, int(samples[i] / top * peak * 32000))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = 11025
	w.data = data
	if loop:
		w.loop_mode = AudioStreamWAV.LOOP_FORWARD
		w.loop_end = samples.size()
	return w

func _synth(seconds: float, wave: Callable) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(int(seconds * 11025))
	for i in out.size():
		out[i] = wave.call(i / 11025.0)
	return out

func _build_audio() -> void:
	var low := [0.0]
	var noise := func(k: float) -> float:
		low[0] = lerpf(low[0], randf_range(-1, 1), k)
		return low[0]
	var streams := {
		"step": _wav(_synth(0.16, func(x): return noise.call(0.35) * exp(-x * 28.0)), false, 0.7),
		"creak": _wav(_synth(1.6, func(x): return signf(sin(TAU * (90.0 * x + 22.0 * sin(x * 3.1)))) * (0.5 + 0.5 * sin(x * 47.0)) * sin(PI * x / 1.6))),
		"drip": _wav(_synth(0.3, func(x): return sin(TAU * (900.0 * x + 1400.0 * x * x)) * exp(-x * 18.0))),
		"heart": _wav(_synth(0.55, func(x): return sin(TAU * 75.0 * x) * (exp(-x * 22.0) + 0.7 * exp(-absf(x - 0.22) * 30.0)) + sin(TAU * 150.0 * x) * exp(-x * 30.0) * 0.5)),
		"scream": _wav(_synth(1.4, func(x): return (sin(TAU * (820.0 * x - 130.0 * x * x + 9.0 * sin(x * 31.0))) + 0.6 * sin(TAU * (1230.0 * x - 200.0 * x * x + 7.0 * sin(x * 43.0))) + noise.call(0.6)) * minf(1.0, x * 14.0) * exp(-x * 1.7))),
		"pickup": _wav(_synth(0.5, func(x): return (sin(TAU * 660.0 * x) + sin(TAU * 990.0 * x)) * exp(-x * 9.0)), false, 0.5),
		"music": _wav(_synth(8.0, func(x): return (sin(TAU * 110.0 * x) + 0.7 * sin(TAU * 116.5 * x) + 0.5 * sin(TAU * 164.75 * x) * (0.5 + 0.5 * sin(TAU * x / 8.0)) + 0.35 * sin(TAU * 440.0 * x) * maxf(0.0, sin(TAU * x / 4.0))) * 0.4), true, 0.6),
	}
	var volume := {"step": -8.0, "creak": -4.0, "drip": -10.0, "heart": 2.0, "scream": -2.0, "pickup": -8.0, "music": -14.0}
	for k in streams:
		var p := AudioStreamPlayer.new()
		p.stream = streams[k]
		p.volume_db = volume[k]
		add_child(p)
		sfx[k] = p
	sfx.music.play()

func _play(name: String, pitch_value: float = 1.0) -> void:
	sfx[name].pitch_scale = pitch_value
	sfx[name].play()

# ---------- KEJUTAN & SEMBUNYI ----------
func _scare() -> void:
	var ahead := -cam.global_basis.z
	ahead.y = 0
	ahead = ahead.normalized()
	var spot := Vector3.ZERO
	for dist in [14.0, 10.0, 7.0]:
		var p: Vector3 = player.position + ahead * dist
		var c := cell_of(p)
		var q := PhysicsRayQueryParameters3D.create(cam.global_position, p + Vector3(0, 1.6, 0))
		q.exclude = [player.get_rid()]
		if grid[c.x][c.y] != 0 and get_world_3d().direct_space_state.intersect_ray(q).is_empty():
			spot = p
			break
	if spot == Vector3.ZERO or randf() < 0.4:
		blackout = 3.0
		_play("creak", randf_range(0.6, 0.9))
		return
	phantom = ghost.duplicate()
	for child in phantom.get_children():
		if child is AudioStreamPlayer3D:
			child.free()
	add_child(phantom)
	phantom.visible = true
	phantom.position = spot
	phantom.rotation.y = atan2(ahead.x, ahead.z)
	phantom_time = 1.3
	_play("scream", 0.75)

func _atmosphere(delta: float) -> void:
	for c in clouds:
		c.position.x += delta * 2.5
		if c.position.x > 210.0:
			c.position.x = -150.0
	mist.position = Vector3(player.position.x, player.position.y + 0.3, player.position.z)
	if not playing:
		return
	step_dist += player.velocity.length() * delta
	if step_dist > (2.1 if running else 1.5):
		step_dist = 0.0
		_play("step", randf_range(0.8, 1.15))
	blackout = maxf(0.0, blackout - delta)
	if phantom:
		phantom_time -= delta
		if phantom_time <= 0.0:
			phantom.queue_free()
			phantom = null
	var close := chasing or (ghost.visible and ghost.position.distance_to(player.position) < 9.0)
	beat -= delta
	if close and beat <= 0.0:
		beat = 0.55 if chasing else 0.95
		_play("heart")
	if chasing and not was_chasing:
		_play("scream", randf_range(0.95, 1.1))
	was_chasing = chasing
	if inside_castle:
		drip -= delta
		if drip <= 0.0:
			drip = randf_range(2.0, 7.0)
			_play("drip", randf_range(0.7, 1.4))
		if not chasing and hidden_in == null and wake <= 0.0 and not ritual_on:
			scare_time -= delta
			if scare_time <= 0.0:
				scare_time = randf_range(25.0, 45.0)
				_scare()

func _toggle_hide() -> void:
	if hidden_in != null:
		player.position = hidden_in.front
		hidden_in = null
		_play("creak", 1.6)
	elif near_locker != null:
		var seen: bool = chasing and ghost.position.distance_to(player.position) < 4.0
		hidden_in = near_locker
		player.position = hidden_in.front
		player.velocity = Vector3.ZERO
		yaw = hidden_in.yaw + PI
		player.rotation.y = yaw
		pitch = 0.0
		cam.rotation.x = 0.0
		move_id = -1
		move_vec = Vector2.ZERO
		running = false
		raising = false
		_play("creak", 1.3)
		if seen:
			# ketahuan saat masuk: Ratu menarikmu keluar
			hidden_in = null
			hp = maxf(1.0, hp - 15.0)
			hurt = 1.0

# ---------- ITEM & PINTU ----------
func _build_items() -> void:
	for e in [["segel", 2, 8], ["segel", 31, 8], ["segel", 3, 30],
			["ramuan", 23, 24], ["ramuan", 30, 3], ["ramuan", 5, 31],
			["minyak", 11, 14], ["minyak", 29, 17], ["minyak", 5, 16], ["minyak", 20, 32]]:
		_spawn_item(e[0], Vector2i(e[1], e[2]))
	_spawn_at("lentera", _ground_at(path_x(384) + 2.0, 383) + Vector3(0, 0.6, 0))
	_spawn_at("gerbang", _ground_at(path_x(232) - 7.0, 232) + Vector3(0, 0.9, 0))
	# pintu penjara dan gerbang luar
	cell_door = _door(Vector3(18.0, 0, 80.0), 8.0)
	_model("large_iron_gate", Vector3.ZERO, 1.0, 0.0, 45.0, cell_door).scale = Vector3(2.7, 1.7, 1.7)
	gate_body = _door(Vector3(68, 0, GATE_Z), 12.0)
	for x in [-2.95, 2.95]:
		_model("large_iron_gate", Vector3(x, 0, 0), 2.0, 0.0, 120.0, gate_body)

func _spawn_item(type: String, c: Vector2i) -> void:
	_spawn_at(type, world_pos(c) + Vector3(0, 0.9, 0))

func _spawn_at(type: String, pos: Vector3) -> void:
	var colors := {"segel": Color(1.0, 0.75, 0.2), "kunci": Color(0.8, 0.85, 0.9), "gerbang": Color(0.5, 1.0, 0.7), "ramuan": Color(0.9, 0.08, 0.1), "minyak": Color(1.0, 0.45, 0.05), "lentera": Color(1.0, 0.7, 0.35)}
	var n := Node3D.new()
	n.position = pos
	add_child(n)
	var m := _flat(colors[type], 2.0)
	if type == "lentera":
		_model("Lantern_01", Vector3(0, -0.4, 0), 1.6, 0.0, 60.0, n)
	elif type == "segel":
		_mesh(n, _torus(0.2, 0.35), m, Vector3.ZERO).rotation.x = PI / 2
	elif type == "kunci" or type == "gerbang":
		_mesh(n, _box(Vector3(0.08, 0.45, 0.08)), m, Vector3.ZERO)
		_mesh(n, _box(Vector3(0.25, 0.08, 0.08)), m, Vector3(0.1, -0.18, 0))
		_mesh(n, _sphere(0.13), m, Vector3(0, 0.28, 0))
	else:
		_mesh(n, _sphere(0.17), m, Vector3.ZERO)
		_mesh(n, _cyl(0.05, 0.05, 0.18), m, Vector3(0, 0.22, 0))
	var l := OmniLight3D.new()
	l.light_color = colors[type]
	l.omni_range = 4.0
	n.add_child(l)
	items.append({"type": type, "node": n})

func _door(pos: Vector3, width: float) -> StaticBody3D:
	var d := StaticBody3D.new()
	d.position = pos
	add_child(d)
	var cs := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(width, HEIGHT, 0.5)
	cs.shape = shape
	cs.position.y = HEIGHT / 2
	d.add_child(cs)
	return d

# ---------- PEMAIN & HANTU ----------
func _build_player() -> void:
	player = CharacterBody3D.new()
	player.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.4
	cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	player.add_child(cs)
	cam = Camera3D.new()
	cam.position.y = 1.65
	cam.fov = 75
	cam.far = 800.0
	player.add_child(cam)
	lantern = Node3D.new()
	lantern.position = Vector3(0.42, -0.34, -0.7)
	cam.add_child(lantern)
	lantern.scale = Vector3.ONE * 0.85
	var held := _model("Lantern_01", Vector3(0, -0.2, 0), 1.35, 0.0, 0.0, lantern)
	for mi in held.find_children("*", "MeshInstance3D", true, false):
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_flame(Vector3(0, -0.07, 0), 0.3, lantern).local_coords = true
	lamp = OmniLight3D.new()
	lamp.light_color = Color(1.0, 0.72, 0.42)
	lamp.omni_range = 16.0
	lamp.omni_attenuation = 1.1
	lamp.shadow_enabled = true
	lamp.position = Vector3(0.15, 0.1, -0.5)
	cam.add_child(lamp)
	var wind := AudioStreamPlayer.new()
	wind.stream = _wind_sound()
	wind.volume_db = -6.0
	wind.autoplay = true
	player.add_child(wind)
	add_child(player)
	player.position = Vector3(path_x(SPAWN_Z), ground_y(SPAWN_Z), SPAWN_Z)
	checkpoint = player.position

func _build_ghost() -> void:
	ghost = Node3D.new()
	add_child(ghost)
	if ResourceLoader.exists("res://ghost.glb"):
		_load_model()
	else:
		_build_queen()
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.55, 0.72, 1.0)
	glow.light_energy = 0.8
	glow.omni_range = 5.0
	glow.position = Vector3(0, 1.8, -0.8)
	ghost.add_child(glow)
	breath = AudioStreamPlayer3D.new()
	breath.stream = _breath_sound()
	breath.max_distance = 30.0
	breath.unit_size = 10.0
	breath.volume_db = 6.0
	ghost.add_child(breath)
	ghost.position = world_pos(Vector2i(17, 9))
	ghost.visible = false

func _load_model() -> void:
	var model: Node3D = load("res://ghost.glb").instantiate()
	ghost.add_child(model)
	var box := AABB()
	var first := true
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var xf: Transform3D = model.global_transform.affine_inverse() * mi.global_transform
		var part: AABB = xf * mi.get_aabb()
		box = part if first else box.merge(part)
		first = false
	if box.size.y > 0.001:
		var k := 2.2 / box.size.y
		model.scale = Vector3.ONE * k
		model.rotation.y = PI
		model.position = Vector3(box.get_center().x * k, -box.position.y * k, box.get_center().z * k)

func _build_queen() -> void:
	var dress := _flat(Color(0.09, 0.11, 0.19, 0.88), 0.35)
	var trim := _flat(Color(0.42, 0.35, 0.18), 0.3)
	var skin := _flat(Color(0.56, 0.62, 0.66), 0.18)
	var hair := _flat(Color(0.03, 0.025, 0.03))
	var veil := _flat(Color(0.75, 0.82, 1.0, 0.22), 0.3)
	veil.cull_mode = BaseMaterial3D.CULL_DISABLED
	# gaun berlapis
	_mesh(ghost, _cyl(0.3, 0.68, 0.75), dress, Vector3(0, 0.55, 0))
	_mesh(ghost, _cyl(0.17, 0.32, 0.45), dress, Vector3(0, 1.14, 0))
	_mesh(ghost, _cyl(0.23, 0.16, 0.45), dress, Vector3(0, 1.57, 0))
	for ring in [[0.19, 1.36], [0.69, 0.2], [0.24, 1.79]]:
		var tm := TorusMesh.new()
		tm.inner_radius = ring[0] - 0.035
		tm.outer_radius = ring[0]
		_mesh(ghost, tm, trim, Vector3(0, ring[1], 0))
	_mesh(ghost, _box(Vector3(0.05, 1.1, 0.02)), trim, Vector3(0, 0.75, -0.45)).rotation.x = 0.33
	# leher dan wajah
	_mesh(ghost, _cyl(0.055, 0.065, 0.14), skin, Vector3(0, 1.86, 0))
	_mesh(ghost, _sphere(0.15), skin, Vector3(0, 2.02, 0)).scale = Vector3(0.9, 1.15, 0.95)
	_mesh(ghost, _box(Vector3(0.022, 0.06, 0.03)), skin, Vector3(0, 2.0, -0.145))
	_mesh(ghost, _box(Vector3(0.06, 0.016, 0.01)), _flat(Color(0.4, 0.1, 0.14)), Vector3(0, 1.94, -0.135))
	for x in [-0.048, 0.048]:
		_mesh(ghost, _sphere(0.018), _flat(Color(0.35, 0.75, 1.0), 4.0), Vector3(x, 2.035, -0.13))
		_mesh(ghost, _box(Vector3(0.05, 0.01, 0.01)), hair, Vector3(x, 2.07, -0.137))
	# rambut, kerudung, mahkota
	_mesh(ghost, _sphere(0.17), hair, Vector3(0, 2.08, 0.055))
	for x in [-0.14, 0.14]:
		_mesh(ghost, _cyl(0.04, 0.025, 0.65), hair, Vector3(x, 1.75, -0.04))
	_mesh(ghost, _cyl(0.07, 0.19, 0.8), hair, Vector3(0, 1.7, 0.12))
	_mesh(ghost, _cyl(0.1, 0.5, 1.2), veil, Vector3(0, 1.6, 0.3)).rotation.x = -0.22
	var band := TorusMesh.new()
	band.inner_radius = 0.1
	band.outer_radius = 0.14
	_mesh(ghost, band, trim, Vector3(0, 2.2, 0))
	for i in 7:
		var a := TAU * i / 7.0
		_mesh(ghost, _cyl(0.0, 0.028, 0.13), trim, Vector3(sin(a) * 0.12, 2.28, cos(a) * 0.12))
	# lengan
	for x in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(x * 0.25, 1.72, 0)
		arm.rotation = Vector3(0.3, 0, x * 0.25)
		ghost.add_child(arm)
		_mesh(arm, _cyl(0.06, 0.13, 0.55), dress, Vector3(0, -0.27, 0))
		_mesh(arm, _cyl(0.035, 0.025, 0.22), skin, Vector3(0, -0.64, 0))

func _breath_sound() -> AudioStreamWAV:
	var rate := 22050
	var n := rate * 4
	var data := PackedByteArray()
	data.resize(n * 2)
	var low := 0.0
	for i in n:
		low = lerpf(low, randf_range(-1, 1), 0.12)
		var env: float = pow(maxf(0.0, sin(float(i) / n * TAU * 1.5)), 2.0)
		data.encode_s16(i * 2, int(low * env * 20000))
	var s := AudioStreamWAV.new()
	s.format = AudioStreamWAV.FORMAT_16_BITS
	s.mix_rate = rate
	s.data = data
	s.loop_mode = AudioStreamWAV.LOOP_FORWARD
	s.loop_end = n
	return s

# ---------- MENU & HUD ----------
func _apply_brightness() -> void:
	env.ambient_light_energy = 0.8 * bright
	env.tonemap_exposure = 0.8 + 0.5 * bright

func _slider(box: VBoxContainer) -> void:
	var l := Label.new()
	l.text = "Kecerahan"
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size", 26)
	box.add_child(l)
	var sl := HSlider.new()
	sl.min_value = 0.6
	sl.max_value = 2.0
	sl.step = 0.05
	sl.value = bright
	sl.custom_minimum_size = Vector2(420, 50)
	sl.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	sl.value_changed.connect(func(v):
		bright = v
		_apply_brightness())
	box.add_child(sl)

func _screen(title: String, text: String, buttons: Array, slider: bool = false) -> void:
	if panel:
		panel.queue_free()
	panel = ColorRect.new()
	panel.color = Color(0, 0, 0, 0.82)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	for pair in [[title, 58, Color(0.95, 0.75, 0.4)], [text, 30, Color(0.85, 0.85, 0.85)]]:
		var l := Label.new()
		l.text = pair[0]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		l.add_theme_font_size_override("font_size", pair[1])
		l.add_theme_color_override("font_color", pair[2])
		box.add_child(l)
	for b in buttons:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(420, 66)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 34)
		btn.pressed.connect(b[1])
		box.add_child(btn)
	if slider:
		_slider(box)
		var q := Button.new()
		q.text = _quality_name()
		q.custom_minimum_size = Vector2(420, 62)
		q.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		q.add_theme_font_size_override("font_size", 28)
		q.pressed.connect(func():
			quality = (quality + 1) % 3
			_apply_quality()
			q.text = _quality_name())
		box.add_child(q)

func _show_menu() -> void:
	_screen("KASTIL MATAHARI PADAM", "Horor dark fantasy", [["Mulai", func(): _intro(0)],
		["Cara Main", _show_help],
		["Keluar", func(): get_tree().quit()]], true)

func _show_help() -> void:
	_screen("Cara Main", "Geser kiri layar untuk jalan, kanan untuk melihat.\nLemari = tempat sembunyi. Tahan ANGKAT untuk memperlambat sang Ratu (boros minyak).\nAMBIL untuk mengambil barang, ketuk slot untuk memakai ramuan atau minyak.\nIkuti panah emas menuju misi. Lilin biru = ruang aman.", [["Kembali", _show_menu]])

func _intro(i: int) -> void:
	var pages := [
		"Sudah seratus tahun matahari tidak terbit di kerajaan Arsana.",
		"Kamu terbangun di tengah hutan. Kamu tidak ingat namamu.\nHanya satu bisikan: \"Kembalikan tiga segel.\"",
		"Di dalam, Ratu yang dikutuk masih berjalan.\nJangan biarkan dia melihatmu."]
	if i >= pages.size():
		_start()
		return
	_screen("", pages[i], [["Lanjut", func(): _intro(i + 1)], ["Lewati", _start]])

func _start() -> void:
	panel.queue_free()
	panel = null
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.draw.connect(_draw_hud)
	ui.add_child(hud)
	playing = true

func _pause() -> void:
	playing = false
	move_id = -1
	look_id = -1
	run_id = -1
	raise_id = -1
	move_vec = Vector2.ZERO
	running = false
	raising = false
	hud.visible = false
	breath.stream_paused = true
	_screen("Jeda", _mission()[0], [["Lanjut", _resume],
		["Ulang", func(): get_tree().reload_current_scene()],
		["Menu Utama", func():
			from_gate = false
			get_tree().reload_current_scene()]], true)

func _resume() -> void:
	panel.queue_free()
	panel = null
	hud.visible = true
	breath.stream_paused = false
	playing = true

func _buttons() -> Dictionary:
	var s := get_viewport().get_visible_rect().size
	var b := {"ANGKAT": Vector2(s.x - 130, s.y - 140), "LARI": Vector2(s.x - 300, s.y - 90), "MENU": Vector2(s.x - 85, 70)}
	if near_item != null:
		b["AMBIL"] = Vector2(s.x - 150, s.y - 320)
	if near_locker != null or hidden_in != null:
		b["SEMBUNYI" if hidden_in == null else "KELUAR"] = Vector2(s.x - 340, s.y - 270)
	return b

func _slot(i: int) -> Rect2:
	var s := get_viewport().get_visible_rect().size
	return Rect2(s.x / 2 - 240 + i * 122, s.y - 118, 110, 100)

func _text(pos: Vector2, text: String, size: int, color: Color = Color.WHITE, width: float = -1, align: int = HORIZONTAL_ALIGNMENT_LEFT) -> void:
	var font := ThemeDB.fallback_font
	hud.draw_string_outline(font, pos, text, align, width, size, 6, Color(0, 0, 0, 0.8))
	hud.draw_string(font, pos, text, align, width, size, color)

func _bar(y: float, label: String, value: float, color: Color) -> void:
	_text(Vector2(30, y + 21), label, 24)
	hud.draw_rect(Rect2(120, y, 300, 24), Color(0, 0, 0, 0.6))
	hud.draw_rect(Rect2(122, y + 2, 296 * value / 100.0, 20), color)

func _draw_hud() -> void:
	var s := get_viewport().get_visible_rect().size
	if hidden_in != null:
		# pandangan dari celah lemari
		hud.draw_rect(Rect2(0, 0, s.x, s.y * 0.3), Color(0.01, 0.006, 0.004, 0.97))
		hud.draw_rect(Rect2(0, s.y * 0.7, s.x, s.y * 0.3), Color(0.01, 0.006, 0.004, 0.97))
		for i in 4:
			hud.draw_rect(Rect2(0, s.y * (0.37 + i * 0.09), s.x, s.y * 0.03), Color(0.01, 0.006, 0.004, 0.95))
	if hurt > 0.0:
		hud.draw_rect(Rect2(Vector2.ZERO, s), Color(0.6, 0, 0, hurt * 0.4))
	_text(Vector2(s.x - 280, 78), "%d FPS" % Engine.get_frames_per_second(), 22)
	_bar(24, "Darah", hp, Color(0.85, 0.12, 0.12))
	_bar(58, "Minyak", oil, Color(1.0, 0.62, 0.12))
	var m := _mission()
	var target: Vector3 = m[1]
	_text(Vector2(30, 122), "MISI: " + m[0], 28, Color(1, 0.85, 0.5))
	var meters := Vector2(target.x - player.position.x, target.z - player.position.z).length()
	_text(Vector2(30, 158), "%d meter" % int(meters), 24)
	# panah penunjuk arah
	var way := _waypoint(target) - player.position
	var local := Basis(Vector3.UP, yaw).inverse() * way
	var ang := atan2(local.x, -local.z)
	var c := Vector2(s.x / 2, 60)
	hud.draw_colored_polygon(PackedVector2Array([c + Vector2(0, -30).rotated(ang), c + Vector2(19, 22).rotated(ang), c + Vector2(0, 10).rotated(ang), c + Vector2(-19, 22).rotated(ang)]), Color(1, 0.8, 0.3, 0.9))
	if hint != "":
		_text(Vector2(0, 205), hint, 30, Color.WHITE, s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if chasing:
		_text(Vector2(0, 250), "DIA MELIHATMU!", 36, Color(1, 0.3, 0.3), s.x, HORIZONTAL_ALIGNMENT_CENTER)
	if talk_now != "":
		hud.draw_rect(Rect2(s.x * 0.18, s.y - 200, s.x * 0.64, 62), Color(0, 0, 0, 0.55))
		_text(Vector2(s.x * 0.18, s.y - 160), talk_now, 27, Color(0.95, 0.9, 0.8), s.x * 0.64, HORIZONTAL_ALIGNMENT_CENTER)
	if ritual_on:
		hud.draw_rect(Rect2(s.x / 2 - 250, 270, 500, 22), Color(0, 0, 0, 0.6))
		hud.draw_rect(Rect2(s.x / 2 - 248, 272, 496 * minf(1.0, ritual / RITUAL_TIME), 18), Color(1.0, 0.8, 0.3))
	var names := ["ramuan", "minyak", "segel", "kunci"]
	for i in 4:
		var r := _slot(i)
		var n: int = inv[names[i]]
		hud.draw_rect(r, Color(0, 0, 0, 0.55))
		hud.draw_rect(r, Color(1, 0.8, 0.4, 0.9 if n > 0 else 0.3), false, 3.0)
		_text(r.position + Vector2(0, 40), names[i].capitalize(), 22, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
		_text(r.position + Vector2(0, 80), "x%d" % n, 30, Color.WHITE, r.size.x, HORIZONTAL_ALIGNMENT_CENTER)
	var b := _buttons()
	for k in b:
		var radius := 55.0 if k == "MENU" else 78.0
		var on: bool = (k == "ANGKAT" and raising) or (k == "LARI" and running) or k == "AMBIL" or k == "SEMBUNYI" or k == "KELUAR"
		hud.draw_circle(b[k], radius, Color(1, 0.75, 0.3, 0.45) if on else Color(0, 0, 0, 0.4))
		_text(b[k] + Vector2(-radius, 9), k, 26, Color.WHITE, radius * 2, HORIZONTAL_ALIGNMENT_CENTER)
	if move_id != -1:
		hud.draw_circle(move_origin, 100, Color(1, 1, 1, 0.1))
		hud.draw_circle(move_origin + move_vec * 100, 40, Color(1, 1, 1, 0.3))

func _mission() -> Array:
	if not has_lantern:
		return ["Ambil lentera di dekat api unggun", _item_pos("lentera")]
	if not has_gate_key and not gate_open:
		return ["Cari kunci gerbang di kuburan tua (cahaya hijau)", _item_pos("gerbang")]
	if not gate_open:
		return ["Buka gerbang kastil", Vector3(68, 0, GATE_Z)]
	if not inside_castle:
		return ["Masuk ke aula utama", world_pos(Vector2i(17, 24))]
	if not queen_awake:
		if not flags.has("hint") and note_count == 0:
			return ["Cari petunjuk di meja perjamuan", Vector3(50, 0, 74)]
		for b in braziers:
			if b.name == ["Timur", "Barat", "Utara", "Selatan"][lit_order]:
				return ["Nyalakan 4 tungku sesuai petunjuk (%d/4)" % lit_order, Vector3(68, 0, 76)]
	if inv.kunci == 0 and not cell_open:
		return ["Cari kunci penjara di perpustakaan", world_pos(Vector2i(9, 4))]
	var best := Vector3.ZERO
	for it in items:
		if it.type == "segel" and (best == Vector3.ZERO or it.node.position.distance_to(player.position) < best.distance_to(player.position)):
			best = it.node.position
	if best != Vector3.ZERO:
		return ["Kumpulkan segel (%d/3)" % inv.segel, best]
	if ritual_on:
		return ["Bertahan di dekat altar!", world_pos(exit_cell)]
	return ["Bawa segel ke altar di kamar Ratu", world_pos(exit_cell)]

func _item_pos(type: String) -> Vector3:
	for it in items:
		if it.type == type:
			return it.node.position
	return Vector3.ZERO

func _waypoint(target: Vector3) -> Vector3:
	if player.position.z > GATE_Z - 4.0:
		if Vector2(target.x - player.position.x, target.z - player.position.z).length() < 30.0:
			return target
		var z := player.position.z - 14.0
		return Vector3(path_x(z), 0, z) if z > GATE_Z else Vector3(68, 0, GATE_Z - 20.0)
	var p := guide.get_id_path(cell_of(player.position), cell_of(target))
	if p.size() > 2:
		return world_pos(p[2])
	return target

func _input(event: InputEvent) -> void:
	if not playing:
		return
	var s := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := _buttons()
			for i in 4:
				if _slot(i).has_point(event.position):
					_use(i)
					return
			if (b.has("SEMBUNYI") and event.position.distance_to(b.SEMBUNYI) < 95) or (b.has("KELUAR") and event.position.distance_to(b.KELUAR) < 95):
				_toggle_hide()
			elif event.position.distance_to(b.MENU) < 70:
				_pause.call_deferred()
			elif b.has("AMBIL") and event.position.distance_to(b.AMBIL) < 95:
				_take()
			elif event.position.distance_to(b.ANGKAT) < 90:
				raise_id = event.index
				raising = true
			elif event.position.distance_to(b.LARI) < 90:
				run_id = event.index
				running = true
			elif event.position.x < s.x / 2 and move_id == -1:
				move_id = event.index
				move_origin = event.position
			elif look_id == -1:
				look_id = event.index
		else:
			if event.index == move_id:
				move_id = -1
				move_vec = Vector2.ZERO
			if event.index == look_id:
				look_id = -1
			if event.index == run_id:
				run_id = -1
				running = false
			if event.index == raise_id:
				raise_id = -1
				raising = false
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_vec = ((event.position - move_origin) / 100.0).limit_length(1.0)
		elif event.index == look_id or event.index == raise_id:
			yaw -= event.relative.x * 0.005
			pitch = clampf(pitch - event.relative.y * 0.004, -1.2, 1.2)

func _use(i: int) -> void:
	if i == 0 and inv.ramuan > 0 and hp < 100.0:
		inv.ramuan -= 1
		hp = minf(100.0, hp + 45.0)
	elif i == 1 and inv.minyak > 0 and oil < 100.0:
		inv.minyak -= 1
		oil = minf(100.0, oil + 50.0)

func _take() -> void:
	if near_item == null:
		return
	var it = near_item
	if it.type == "tungku":
		_light_brazier(it.brazier)
		return
	_play("pickup")
	items.erase(it)
	it.node.queue_free()
	near_item = null
	match it.type:
		"catatan":
			note_count += 1
			_read.call_deferred(it)
		"lentera":
			has_lantern = true
			_say(["Lentera ini... ukirannya namamu. Kamu tidak bisa membacanya lagi.", "Kastil ada di atas bukit. Gerbangnya terkunci sejak seratus tahun lalu.", "Penjaga kubur menyimpan kuncinya. Cari cahaya hijau di sisi jalan."])
		"gerbang":
			has_gate_key = true
			_play("creak", 0.5)
			_say(["Kunci gerbang. Dingin seperti tulang.", "Di nisan tertulis: \"Di sini terbaring penjaga yang menunggu kesatrianya pulang.\""])
		"segel":
			inv.segel += 1
			oil = minf(100.0, oil + 35.0)
			blackout = 3.0
			_play("scream", 0.8)
			var memory := [["Ingatan: kamu berlutut. Ratu menaruh pedang di bahumu.", "\"Berjanjilah kau akan melindungiku.\""],
				["Ingatan: Ratu terbaring sakit. Kamu menggenggam tangannya.", "\"Hentikan pagi, kesatriaku. Aku takut mati.\""],
				["Ingatan: kamulah yang menyegel matahari.", "Seratus tahun dia terjaga dalam gelap karena janjimu.", "Bawa ketiga segel ke altar di utara. Akhiri ini."]]
			_say(memory[inv.segel - 1])
		_:
			inv[it.type] += 1

func _down() -> void:
	playing = false
	ritual_on = false
	ritual = 0.0
	hud.visible = false
	move_id = -1
	look_id = -1
	run_id = -1
	raise_id = -1
	move_vec = Vector2.ZERO
	running = false
	raising = false
	_screen("KAMU TUMBANG", "Ratu memelukmu dalam gelap. Kemajuanmu tersimpan.", [["Bangkit Lagi", func():
		player.position = checkpoint
		player.velocity = Vector3.ZERO
		hp = 100.0
		oil = maxf(oil, 50.0)
		stun = 5.0
		ghost.position = world_pos(Vector2i(17, 9))
		path = PackedVector2Array()
		_resume()]])

func _read(note: Dictionary) -> void:
	_pause()
	_screen("Catatan %d dari 5" % note.no, note.text, [["Tutup", _resume]])

# ---------- LOOP ----------
func _physics_process(delta: float) -> void:
	t += delta
	_lights()
	_atmosphere(delta)
	var indoor := player.position.z < 116.0
	env.fog_density = lerpf(env.fog_density, 0.018 if indoor else 0.0035, 0.05)
	if not playing:
		return
	hurt = maxf(0.0, hurt - delta)
	_move(delta)
	_goals(delta)
	if queen_awake:
		_ghost_ai(delta)
	hud.queue_redraw()

func _lights() -> void:
	var here := cam.global_position
	var near := []
	for tc in torches:
		var l: OmniLight3D = tc.light
		var d := l.position.distance_to(here)
		l.visible = d < [20.0, 26.0, 34.0][quality]
		l.shadow_enabled = false
		var dim := 1.0
		if (chasing and l.position.distance_to(ghost.position) < 12.0) or blackout > 0.0:
			dim = 0.05
		l.light_energy = (2.3 + sin(t * 9.0 + tc.phase) * 0.15 + sin(t * 23.0 + tc.phase) * 0.1) * dim
		tc.flame.visible = dim > 0.5 and l.visible
		if l.visible:
			near.append([d, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(3 if quality == 2 else 0, near.size()):
		near[i][1].shadow_enabled = true

func _move(delta: float) -> void:
	if hidden_in != null:
		player.rotation.y = lerp_angle(player.rotation.y, yaw, minf(1.0, delta * 10.0))
		cam.rotation.x = lerpf(cam.rotation.x, pitch, minf(1.0, delta * 10.0))
		lamp.light_energy = lerpf(lamp.light_energy, 0.25, 0.2)
		lantern.visible = false
		return
	lantern.visible = has_lantern
	player.rotation.y = lerp_angle(player.rotation.y, yaw, minf(1.0, delta * 18.0))
	cam.rotation.x = lerpf(cam.rotation.x, pitch, minf(1.0, delta * 18.0))
	var dir := Basis(Vector3.UP, player.rotation.y) * Vector3(move_vec.x, 0, move_vec.y)
	var target := dir * (5.6 if running else 3.0)
	player.velocity = player.velocity.lerp(target, minf(1.0, delta * 8.0))
	player.move_and_slide()
	var z := player.position.z
	if z > GATE_Z - 1.0:
		player.position.x = clampf(player.position.x, path_x(z) - 9.0, path_x(z) + 9.0)
		player.position.z = minf(z, 405.0)
	player.position.y = ground_y(player.position.z)
	var speed := player.velocity.length()
	var step := t * (12.0 if running else 8.0)
	var bob := sin(step) * 0.05 if speed > 0.5 else 0.0
	cam.position.y = lerpf(cam.position.y, 1.65 + bob, 0.3)
	var rest := Vector3(0.14, -0.06, -0.62) if raising else Vector3(0.36, -0.26, -0.7)
	rest += Vector3(cos(step * 0.5) * 0.02, sin(step) * 0.015, 0) * minf(speed / 4.0, 1.0)
	lantern.position = lantern.position.lerp(rest, minf(1.0, delta * 9.0))
	lantern.rotation.z = sin(step * 0.5) * 0.07 * minf(speed / 4.0, 1.0)
	oil = maxf(0.0, oil - delta * (100.0 / 420.0) * (1.0 if has_lantern else 0.0) * (3.0 if raising else 1.0))
	if not has_lantern:
		lamp.light_energy = 0.35
		return
	var power := 2.2 if oil > 0.0 else 0.45
	if raising and oil > 0.0:
		power = 3.8
	lamp.light_energy = lerpf(lamp.light_energy, power, 0.2) + sin(t * 17.0) * 0.04

func _sees_player() -> bool:
	var from := ghost.position + Vector3(0, 1.8, 0)
	var to := cam.global_position
	if from.distance_to(to) > 20.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _ghost_ai(delta: float) -> void:
	if wake > 0.0:
		wake -= delta
		return
	if not ghost.visible:
		ghost.visible = true
		breath.play()
	if stun > 0.0:
		stun -= delta
		ghost.visible = int(stun * 8.0) % 2 == 0
		if stun <= 0.0:
			ghost.visible = true
		return
	var pc := cell_of(player.position)
	var gc := cell_of(ghost.position)
	var safe: bool = grid[pc.x][pc.y] == 3
	var inside := world_pos(home).distance_to(player.position) < TERRITORY
	var dist := ghost.position.distance_to(player.position)
	var sees := hidden_in == null and not safe and inside and _sees_player()
	var hears := hidden_in == null and not safe and inside and running and player.velocity.length() > 4.0 and dist < 16.0
	if sees:
		chasing = true
		lost = 0.0
	elif chasing:
		lost += delta
		if safe or not inside or lost > GIVE_UP:
			chasing = false
			patrol = home
	if ritual_on:
		chasing = true
		lost = 0.0
	if hidden_in != null and chasing and lost > 2.0:
		chasing = false
		patrol = home
	var goal := patrol
	if chasing or hears:
		goal = pc
		if hears:
			patrol = pc
	elif gc == patrol:
		for i in 20:
			var c := Vector2i(randi() % W, randi() % H)
			if not astar.is_point_solid(c) and world_pos(c).distance_to(world_pos(home)) < TERRITORY:
				patrol = c
				break
	path_timer -= delta
	if path_timer <= 0.0:
		path_timer = 0.3
		path = astar.get_point_path(gc, goal)
		if path.size() > 1:
			path.remove_at(0)
	var speed := 4.2 if chasing else 1.7
	if ritual_on:
		speed = 2.6
	var lit := raising and oil > 0.0 and dist < 14.0 and (-cam.global_basis.z).dot((ghost.position + Vector3(0, 1.6, 0) - cam.global_position).normalized()) > 0.9
	if lit:
		speed *= 0.45
	var target := ghost.position
	if path.size() > 0:
		target = Vector3(path[0].x, 0, path[0].y)
		if ghost.position.distance_to(target) < 0.3:
			path.remove_at(0)
	if chasing and gc == pc:
		target = Vector3(player.position.x, 0, player.position.z)
	var flat := Vector3(ghost.position.x, 0, ghost.position.z)
	var step := flat.move_toward(target, speed * delta)
	var face := step - flat
	if face.length() > 0.001:
		ghost.rotation.y = lerp_angle(ghost.rotation.y, atan2(-face.x, -face.z), delta * 6.0)
	ghost.position = step + Vector3(0, 0.15 + sin(t * 2.0) * 0.1, 0)
	ghost.rotation.z = sin(t * 17.0) * 0.06 if chasing and dist < 10.0 else 0.0
	breath.pitch_scale = 1.4 if chasing else 0.85
	if hidden_in == null and not safe and Vector2(ghost.position.x - player.position.x, ghost.position.z - player.position.z).length() < 1.1:
		hp -= 35.0
		hurt = 1.0
		stun = 4.0
		chasing = false
		ghost.position = world_pos(home if pc.distance_to(home) > 6.0 else Vector2i(17, 9))
		path = PackedVector2Array()
		patrol = home
		if hp <= 0.0:
			hp = 0.0
			_down()

func _goals(delta: float) -> void:
	msg_time -= delta
	near_item = null
	near_locker = null
	hint = ""
	talk_time -= delta
	if talk_time <= 0.0:
		talk_now = "" if talk.is_empty() else talk.pop_front()
		talk_time = 4.2
	if hidden_in != null:
		hint = "Tahan napas..."
		return
	for lk in lockers:
		if Vector2(lk.front.x - player.position.x, lk.front.z - player.position.z).length() < 1.8:
			near_locker = lk
			hint = "Lemari: tekan SEMBUNYI"
	var best := 2.4
	for it in items:
		if it.type == "tungku":
			if it.brazier.lit or queen_awake:
				continue
		else:
			it.node.rotation.y += delta * 1.5
		var d := Vector2(it.node.position.x - player.position.x, it.node.position.z - player.position.z).length()
		if d < best:
			best = d
			near_item = it
			hint = "Tekan AMBIL untuk menyalakan tungku " + it.brazier.name if it.type == "tungku" else "Tekan AMBIL"
	var z := player.position.z
	if not inside_castle:
		if not has_lantern:
			_once("start", ["Gelap. Kepalamu berat. Siapa kamu?", "Ada api unggun... dan sebuah lentera."])
		if has_lantern and z < 300.0:
			_once("mid", ["Kamu mengenali jalan ini. Dulu penuh bunga."])
		if has_lantern and z < 272.0:
			_once("apparition", ["Di depan sana... seorang perempuan bermahkota.", "\"Kau terlambat,\" bisiknya."])
			if not flags.has("shown"):
				flags.shown = true
				_scare.call_deferred()
		if not gate_open and z < GATE_Z + 6.0:
			if has_gate_key:
				gate_open = true
				gate_body.queue_free()
				_play("creak", 0.45)
				_say(["Gerbang terbuka sendiri sebelum kuncinya berputar."])
			else:
				hint = "Terkunci. Kuncinya ada di kuburan tua."
		if z < 98.0:
			inside_castle = true
			door_body = _door(Vector3(68, 0, 112), 12.0)
			_model("large_castle_door", Vector3.ZERO, 1.7, 0.0, 60.0, door_body)
			for x in [-3.85, 3.85]:
				_mesh(door_body, _box(Vector3(4.3, HEIGHT, 0.6)), mats.wall, Vector3(x, HEIGHT / 2, 0))
			checkpoint = Vector3(68, 0, 92)
			_play("creak", 0.55)
			_say(["Pintu tertutup di belakangmu.", "Aula perjamuan. Empat tungku dingin.", "Seseorang meninggalkan catatan di meja sebelah barat."])
	if inside_castle and note_count > 0:
		flags.hint = true
	if not cell_open and player.position.distance_to(cell_door.position) < 5.0:
		if inv.kunci > 0:
			inv.kunci -= 1
			cell_open = true
			cell_door.queue_free()
			_play("creak", 0.8)
		else:
			hint = "Terkunci. Kuncinya ada di perpustakaan."
	var near_altar := player.position.distance_to(world_pos(exit_cell)) < 6.0
	if inv.segel == 3 and near_altar:
		if not ritual_on:
			ritual_on = true
			checkpoint = world_pos(Vector2i(17, 14))
			ghost.position = world_pos(Vector2i(17, 12))
			stun = 3.0
			_play("scream", 0.7)
			_say(["Segel menyala. \"JANGAN! Aku tidak mau tidur!\"", "Bertahan! Angkat lenteramu untuk menahannya."])
		ritual += delta
		if ritual >= RITUAL_TIME:
			ghost.visible = false
			_end("MATAHARI TERBIT", "Ratu berhenti di depanmu. \"Sudah pagi?\" tanyanya.\nKamu mengangguk. Dia tersenyum, lalu akhirnya tertidur.\nKesatrianya sudah pulang.")
	elif ritual_on:
		hint = "Kembali ke altar!"

func _end(title: String, text: String) -> void:
	playing = false
	breath.stop()
	hud.visible = false
	_screen(title, text, [["Main Lagi", func(): get_tree().reload_current_scene()]])

