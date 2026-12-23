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
var seals := []
var player: CharacterBody3D
var cam: Camera3D
var flash: SpotLight3D
var ghost: Node3D
var breath: AudioStreamPlayer3D
var ui: CanvasLayer
var hud: Control
var info: Label
var panel: Control
var playing := false
var seal_count := 0
var battery := 100.0
var flash_on := true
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
var home := Vector2i(17, 17)

func _ready() -> void:
	_build_map()
	_build_materials()
	_build_world()
	_build_player()
	_build_ghost()
	ui = CanvasLayer.new()
	add_child(ui)
	_show_menu()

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
	_carve(2, 22, 7, 11)       # penjara
	_carve(4, 18, 2, 4)
	_carve(16, 8, 3, 5)        # lorong ratu
	_carve(12, 1, 11, 7)       # kamar ratu
	_carve(11, 5, 1, 1)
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
		for x in range(2, 7):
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

func world_pos(c: Vector2i) -> Vector3:
	return Vector3(c.x * CELL, 0, c.y * CELL)

func cell_of(p: Vector3) -> Vector2i:
	return Vector2i(clampi(roundi(p.x / CELL), 0, W - 1), clampi(roundi(p.z / CELL), 0, H - 1))

# ---------- TEKSTUR ----------
func _mat(name: String, tint: Color, rough: float, freq: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.roughness = rough
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.35
	m.normal_enabled = true
	var file := "res://tex_%s_color.jpg" % name
	if ResourceLoader.exists(file):
		m.albedo_texture = load(file)
		m.albedo_color = tint.lightened(0.55)
		var n := "res://tex_%s_normal.jpg" % name
		if ResourceLoader.exists(n):
			m.normal_texture = load(n)
	else:
		# cadangan kalau tekstur gagal diunduh
		m.albedo_color = tint
		var noise := FastNoiseLite.new()
		noise.frequency = freq
		var tex := NoiseTexture2D.new()
		tex.seamless = true
		tex.as_normal_map = true
		tex.bump_strength = 6.0
		tex.noise = noise
		m.normal_texture = tex
	return m

func _build_materials() -> void:
	mats.wall = _mat("wall", Color(0.33, 0.31, 0.29), 0.95, 0.03)
	mats.floor = _mat("floor", Color(0.26, 0.24, 0.22), 0.85, 0.02)
	mats.ground = _mat("ground", Color(0.17, 0.13, 0.09), 1.0, 0.05)
	mats.wood = _mat("wood", Color(0.2, 0.12, 0.07), 0.8, 0.08)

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

func _cyl(top: float, bottom: float, h: float) -> CylinderMesh:
	var c := CylinderMesh.new()
	c.top_radius = top
	c.bottom_radius = bottom
	c.height = h
	return c

func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	return s

# ---------- DUNIA ----------
func _build_world() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.015, 0.02, 0.035)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.2, 0.25, 0.4)
	env.ambient_light_energy = 0.35
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.glow_enabled = true
	env.fog_enabled = true
	env.fog_light_color = Color(0.05, 0.06, 0.09)
	env.fog_density = 0.035
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.4, 0.5, 0.8)
	moon.light_energy = 0.25
	moon.shadow_enabled = true
	moon.rotation_degrees = Vector3(-50, 30, 0)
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
				if _near_floor(c):
					_mesh(body, wall_mesh, mats.wall, p + Vector3(0, HEIGHT / 2, 0))
					var cs := CollisionShape3D.new()
					cs.shape = wall_shape
					cs.position = p + Vector3(0, HEIGHT / 2, 0)
					body.add_child(cs)
				continue
			var yard := y >= 29 and x >= 8 and x <= 26
			_mesh(body, floor_mesh, mats.ground if yard else mats.floor, p + Vector3(0, -0.1, 0))
			if not yard:
				_mesh(body, floor_mesh, mats.wall, p + Vector3(0, HEIGHT + 0.1, 0))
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

	for c in [Vector2i(2, 8), Vector2i(31, 8), Vector2i(3, 30)]:
		var n := Node3D.new()
		n.position = world_pos(c) + Vector3(0, 1.2, 0)
		add_child(n)
		var ring := TorusMesh.new()
		ring.inner_radius = 0.2
		ring.outer_radius = 0.35
		_mesh(n, ring, _flat(Color(1.0, 0.75, 0.2), 3.0), Vector3.ZERO).rotation.x = PI / 2
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.75, 0.2)
		l.omni_range = 5.0
		n.add_child(l)
		seals.append(n)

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
			var pos := p + Vector3(d.x, 0, d.y) * (CELL / 2 - 0.25) + Vector3(0, 2.6, 0)
			_mesh(self, _cyl(0.07, 0.04, 0.6), mats.wood, pos + Vector3(0, -0.35, 0))
			var flame := _mesh(self, _sphere(0.11), _flat(Color(1.0, 0.45, 0.1), 5.0), pos)
			flame.scale.y = 1.7
			var l := OmniLight3D.new()
			l.light_color = Color(1.0, 0.55, 0.22)
			l.omni_range = 9.0
			l.position = pos - Vector3(d.x, 0, d.y) * 0.25
			add_child(l)
			torches.append({"light": l, "flame": flame, "phase": randf() * 10.0})
			return

# ---------- PEMAIN & HANTU ----------
func _build_player() -> void:
	player = CharacterBody3D.new()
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
	player.add_child(cam)
	flash = SpotLight3D.new()
	flash.light_color = Color(1.0, 0.95, 0.85)
	flash.light_energy = 3.0
	flash.spot_range = 18.0
	flash.spot_angle = 28.0
	flash.shadow_enabled = true
	flash.position = Vector3(0.25, -0.2, 0)
	cam.add_child(flash)
	add_child(player)
	player.position = world_pos(start_cell)

func _build_ghost() -> void:
	ghost = Node3D.new()
	add_child(ghost)
	var gown := _flat(Color(0.62, 0.64, 0.66, 0.85), 0.12)
	var skin := _flat(Color(0.75, 0.76, 0.74), 0.15)
	var hair := _flat(Color(0.01, 0.01, 0.012))
	_mesh(ghost, _cyl(0.18, 0.55, 1.5), gown, Vector3(0, 0.95, 0))
	_mesh(ghost, _sphere(0.2), skin, Vector3(0, 1.93, 0))
	_mesh(ghost, _sphere(0.24), hair, Vector3(0, 1.99, 0.06))
	for x in [-0.17, -0.09, 0.1, 0.17]:
		_mesh(ghost, _box(Vector3(0.07, 0.75, 0.04)), hair, Vector3(x, 1.68, -0.19))
	for x in [-0.06, 0.06]:
		_mesh(ghost, _sphere(0.022), _flat(Color(1, 0.05, 0.02), 6.0), Vector3(x, 1.95, -0.2))
	for x in [-0.3, 0.3]:
		var arm := _mesh(ghost, _cyl(0.04, 0.07, 0.95), skin, Vector3(x, 1.3, -0.2))
		arm.rotation.x = 0.5
	var glow := OmniLight3D.new()
	glow.light_color = Color(0.6, 0.7, 0.8)
	glow.light_energy = 0.4
	glow.omni_range = 4.0
	glow.position = Vector3(0, 1.6, -0.6)
	ghost.add_child(glow)
	breath = AudioStreamPlayer3D.new()
	breath.stream = _breath_sound()
	breath.max_distance = 30.0
	breath.unit_size = 6.0
	ghost.add_child(breath)
	ghost.position = world_pos(home)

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
func _screen(title: String, text: String, buttons: Array) -> void:
	if panel:
		panel.queue_free()
	panel = ColorRect.new()
	panel.color = Color(0, 0, 0, 0.82)
	panel.set_anchors_preset(Control.PRESET_FULL_RECT)
	ui.add_child(panel)
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_FULL_RECT)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.add_theme_constant_override("separation", 22)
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
		btn.custom_minimum_size = Vector2(420, 82)
		btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		btn.add_theme_font_size_override("font_size", 34)
		btn.pressed.connect(b[1])
		box.add_child(btn)

func _show_menu() -> void:
	_screen("KASTIL MATAHARI PADAM", "Horor dark fantasy", [
		["Mulai", func(): _intro(0)],
		["Cara Main", _show_help],
		["Keluar", func(): get_tree().quit()]])

func _show_help() -> void:
	_screen("Cara Main", "Geser kiri layar untuk jalan, kanan untuk melihat.\nCari 3 segel emas, lalu bawa ke altar di kamar ratu (utara).\nSenter memperlambat hantu, tapi baterai terbatas.\nLilin biru = ruang aman.", [["Kembali", _show_menu]])

func _intro(i: int) -> void:
	var pages := [
		"Sudah seratus tahun matahari tidak terbit di kerajaan Arsana.",
		"Kamu terbangun di halaman kastil. Kamu tidak ingat namamu.\nHanya satu bisikan: \"Kembalikan tiga segel.\"",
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
	info = Label.new()
	info.position = Vector2(30, 20)
	info.add_theme_font_size_override("font_size", 30)
	hud.add_child(info)
	playing = true
	breath.play()
	msg_time = 6.0

func _buttons() -> Dictionary:
	var s := get_viewport().get_visible_rect().size
	return {"senter": Vector2(s.x - 130, s.y - 130), "lari": Vector2(s.x - 310, s.y - 100)}

func _draw_hud() -> void:
	var b := _buttons()
	var font := ThemeDB.fallback_font
	for k in b:
		var on: bool = flash_on if k == "senter" else running
		hud.draw_circle(b[k], 75, Color(1, 0.8, 0.4, 0.35) if on else Color(1, 1, 1, 0.14))
		hud.draw_string(font, b[k] + Vector2(-75, 10), k.to_upper(), HORIZONTAL_ALIGNMENT_CENTER, 150, 28)
	if move_id != -1:
		hud.draw_circle(move_origin, 100, Color(1, 1, 1, 0.1))
		hud.draw_circle(move_origin + move_vec * 100, 40, Color(1, 1, 1, 0.3))

func _input(event: InputEvent) -> void:
	if not playing:
		return
	var s := get_viewport().get_visible_rect().size
	if event is InputEventScreenTouch:
		if event.pressed:
			var b := _buttons()
			if event.position.distance_to(b.senter) < 90:
				flash_on = not flash_on and battery > 0
			elif event.position.distance_to(b.lari) < 90:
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
	elif event is InputEventScreenDrag:
		if event.index == move_id:
			move_vec = ((event.position - move_origin) / 100.0).limit_length(1.0)
		elif event.index == look_id:
			yaw -= event.relative.x * 0.005
			pitch = clampf(pitch - event.relative.y * 0.004, -1.2, 1.2)

# ---------- LOOP ----------
func _physics_process(delta: float) -> void:
	t += delta
	_lights()
	if not playing:
		return
	_move(delta)
	_ghost_ai(delta)
	_goals(delta)
	hud.queue_redraw()

func _lights() -> void:
	var here := cam.global_position
	var near := []
	for tc in torches:
		var l: OmniLight3D = tc.light
		var d := l.position.distance_to(here)
		l.visible = d < 28.0
		l.shadow_enabled = false
		var dim := 1.0
		if chasing and l.position.distance_to(ghost.position) < 12.0:
			dim = 0.05
		l.light_energy = (1.7 + sin(t * 9.0 + tc.phase) * 0.15 + sin(t * 23.0 + tc.phase) * 0.1) * dim
		tc.flame.visible = dim > 0.5
		if l.visible:
			near.append([d, l])
	near.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(3, near.size()):
		near[i][1].shadow_enabled = true

func _move(delta: float) -> void:
	player.rotation.y = lerp_angle(player.rotation.y, yaw, minf(1.0, delta * 18.0))
	cam.rotation.x = lerpf(cam.rotation.x, pitch, minf(1.0, delta * 18.0))
	var dir := player.basis * Vector3(move_vec.x, 0, move_vec.y)
	var target := dir * (6.5 if running else 3.8)
	player.velocity = player.velocity.lerp(target, minf(1.0, delta * 8.0))
	player.move_and_slide()
	player.position.y = 0
	var speed := player.velocity.length()
	var bob := sin(t * (12.0 if running else 8.0)) * 0.05 if speed > 0.5 else 0.0
	cam.position.y = lerpf(cam.position.y, 1.65 + bob, 0.3)
	if flash_on:
		battery = maxf(0.0, battery - delta * 1.2)
		if battery <= 0.0:
			flash_on = false
	flash.visible = flash_on

func _sees_player() -> bool:
	var from := ghost.position + Vector3(0, 1.8, 0)
	var to := cam.global_position
	if from.distance_to(to) > 20.0:
		return false
	var q := PhysicsRayQueryParameters3D.create(from, to)
	q.exclude = [player.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

func _ghost_ai(delta: float) -> void:
	var pc := cell_of(player.position)
	var gc := cell_of(ghost.position)
	var safe: bool = grid[pc.x][pc.y] == 3
	var inside := world_pos(home).distance_to(player.position) < TERRITORY
	var dist := ghost.position.distance_to(player.position)
	var sees := not safe and inside and _sees_player()
	var hears := not safe and inside and running and player.velocity.length() > 4.0 and dist < 16.0
	if sees:
		chasing = true
		lost = 0.0
	elif chasing:
		lost += delta
		if safe or not inside or lost > GIVE_UP:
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
	var speed := 4.6 if chasing else 1.7
	var lit := flash_on and dist < 14.0 and (-cam.global_basis.z).dot((ghost.position + Vector3(0, 1.6, 0) - cam.global_position).normalized()) > 0.9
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
	if not safe and Vector2(ghost.position.x - player.position.x, ghost.position.z - player.position.z).length() < 1.1:
		_end("KAMU TERTANGKAP", "Ratu memelukmu dalam gelap.")

func _goals(delta: float) -> void:
	msg_time -= delta
	for s in seals.duplicate():
		s.rotation.y += delta * 2.0
		if Vector2(s.position.x - player.position.x, s.position.z - player.position.z).length() < 1.6:
			seals.erase(s)
			s.queue_free()
			seal_count += 1
			battery = minf(100.0, battery + 35.0)
			msg_time = 6.0
	var text := "Segel %d/3    Baterai %d%%" % [seal_count, int(battery)]
	if msg_time > 0.0:
		var lines := ["Cari segel di perpustakaan, kapel, dan penjara.",
			"Ingatan: kamu pernah bersumpah melindungi Ratu.",
			"Ingatan: kamulah yang menyegel matahari.",
			"Bawa ketiga segel ke altar di utara."]
		text += "\n" + lines[seal_count]
	if chasing:
		text += "\nDIA MELIHATMU!"
	info.text = text
	if seal_count == 3 and player.position.distance_to(world_pos(exit_cell)) < 3.0:
		_end("MATAHARI TERBIT", "Kamu mengingat semuanya. Dulu kamu kesatrianya.\nSaat cahaya kembali, Ratu akhirnya tertidur.")

func _end(title: String, text: String) -> void:
	playing = false
	breath.stop()
	hud.visible = false
	_screen(title, text, [["Main Lagi", func(): get_tree().reload_current_scene()]])
