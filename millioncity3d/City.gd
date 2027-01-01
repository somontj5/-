extends Node3D

const Toon = preload("res://Toon.gd")
const Rig = preload("res://Rig.gd")
const Bake = preload("res://Bake.gd")
const GameFont = preload("res://fonts/RussoOne-Regular.ttf")

const Palette = [
	Color("#ff7a66"), Color("#4fb8ff"), Color("#ffb938"), Color("#ac83ff"),
	Color("#4fd07e"), Color("#35d3cb"), Color("#ff82bd"), Color("#5f7dff")
]

const Players = [
	Color("#ff3f52"), Color("#2f7dff"), Color("#ffc21f"), Color("#28d17c")
]

const BUILDINGS = [
	["building_A", "building_B"], ["building_B", "building_A"], ["building_C", "building_D"],
	["building_E", "building_F"], ["building_G", "building_F"], ["building_H", "building_G"]
]
const GROWTH = [1.95, 2.2, 2.25, 2.4, 2.45, 2.55]
const SPECIALS = {
	0: "СТАРТ", 4: "СЮРПРИЗ", 8: "ТЮРЬМА", 12: "КАЗНА",
	16: "ОТДЫХ", 20: "ФЕСТИВАЛЬ", 24: "ПОЛИЦИЯ", 28: "ЯРМАРКА"
}

var low = true
var lots = {}
var levels = {}
var heights = {}
var owner_colors = {}
var mortgaged = {}
var avatars = {}
var pawns = {}
var cars = []
var die
var sun
var environment
var window_material
var clock = 0.0
var day_timer = 1.0
var clouds = []
var lot_labels = {}
var world_ready = false
var scenes = {}
var floor_labels = []

func box(parent, pos, size, color, lined = false):
	return Toon.box(parent, pos, size, color, lined)

func ball(parent, pos, radius, color, lined = false):
	return Toon.ball(parent, pos, radius, color, lined)

func prop(parent, name_3d, pos, size, angle = 0.0):
	if not scenes.has(name_3d):
		scenes[name_3d] = load("res://models/city/" + name_3d + ".gltf")
	var o = scenes[name_3d].instantiate()
	parent.add_child(o)
	Toon.toonify(o)
	o.position = pos
	o.scale = Vector3.ONE * size
	o.rotation.y = angle
	return o

func tile(i):
	i = posmod(i, 32)
	var n = i % 8

	match int(i / 8.0):
		0:
			return Vector3(-20 + n * 5, 0, 20)
		1:
			return Vector3(20, 0, 20 - n * 5)
		2:
			return Vector3(20 - n * 5, 0, -20)
		_:
			return Vector3(-20, 0, -20 + n * 5)

func outside(i):
	match int(i / 8.0):
		0:
			return Vector3.BACK
		1:
			return Vector3.RIGHT
		2:
			return Vector3.FORWARD
		_:
			return Vector3.LEFT

func tree(pos, size = 1.0):
	var t = Node3D.new()
	add_child(t)
	t.position = pos
	t.scale = Vector3.ONE * size
	Toon.cyl(t, Vector3.UP * 0.8, 0.18, 0.32, 1.6, Color("#a5653c"), true)
	ball(t, Vector3(0, 2.3, 0), 1.05, Color("#3fbf63"), true)
	ball(t, Vector3(0.55, 1.95, 0.25), 0.7, Color("#55cf66"), true)
	ball(t, Vector3(-0.5, 2.75, 0.15), 0.72, Color("#7fdf5c"), true)
	return t

func lamp(pos):
	Toon.cyl(self, pos + Vector3.UP * 1.3, 0.08, 0.14, 2.6, Color("#4a5a86"), true)
	ball(self, pos + Vector3.UP * 2.75, 0.3, Color("#ffe27a"), true)

func flowers(pos):
	for n in range(5):
		var a = TAU * n / 5.0
		var p = pos + Vector3(cos(a) * 0.55, 0.15, sin(a) * 0.55)
		ball(self, p, 0.17, Color("#ff6f9c") if n % 2 == 0 else Color("#fff27a"))
	ball(self, pos + Vector3.UP * 0.12, 0.38, Color("#4fc46a")).scale.y = 0.5

func generate():
	window_material = StandardMaterial3D.new()

	# Земля, дорога и открытая центральная площадь.
	Toon.cyl(self, Vector3(0, -0.55, 0), 88.0, 92.0, 1.0, Color("#5fc24a"))
	Toon.add(self, Toon.rounded_mesh(Vector3(52, 0.4, 52), 0.19), Vector3(0, -0.12, 0), Color("#626d93"))
	Toon.add(self, Toon.rounded_mesh(Vector3(35.6, 0.4, 35.6), 0.19), Vector3(0, -0.04, 0), Color("#f3dba6"))
	Toon.add(self, Toon.rounded_mesh(Vector3(34.4, 0.4, 34.4), 0.19), Vector3(0, -0.01, 0), Color("#74cf52"))
	Toon.cyl(self, Vector3(0, 0.185, 0), 10.4, 10.4, 0.04, Color("#e0b373"))
	Toon.cyl(self, Vector3(0, 0.2, 0), 9.7, 9.7, 0.04, Color("#f1ce8e"))
	Toon.cyl(self, Vector3(0, 0.215, 0), 3.4, 3.4, 0.03, Color("#e0b373"))
	for d in [Vector3.RIGHT, Vector3.LEFT, Vector3.FORWARD, Vector3.BACK]:
		var path = Vector3(2.6, 0.04, 7.6) if d.x == 0 else Vector3(7.6, 0.04, 2.6)
		box(self, d * 13.4 + Vector3.UP * 0.18, path, Color("#f1ce8e"))

	for i in range(32):
		var pos = tile(i)
		var color = Palette[int(i / 4.0)]
		if i % 4 == 0:
			color = Color("#ffd65c")
		box(self, pos + Vector3.UP * 0.12, Vector3(4.86, 0.34, 4.86), Color("#fffdf4"))
		var inner = box(self, pos + Vector3.UP * 0.27, Vector3(4.3, 0.14, 4.3), color.lightened(0.22))
		inner.name = "Tile%d" % i
		var strip = box(self, pos - outside(i) * 1.7 + Vector3.UP * 0.31,
			Vector3(4.3, 0.12, 0.85) if outside(i).x == 0 else Vector3(0.85, 0.12, 4.3), color)
		strip.name = "Strip%d" % i
		if i % 4 != 0:
			build(i, 0, -1, false)

	# Немного зелени только по углам: центр и обзор свободны.
	for x in [-14.8, 14.8]:
		for z in [-14.8, 14.8]:
			tree(Vector3(x, 0.15, z))
			flowers(Vector3(x * 0.82, 0.15, z))
			flowers(Vector3(x, 0.15, z * 0.82))
	for x in [-10.8, 10.8]:
		for z in [-10.8, 10.8]:
			lamp(Vector3(x, 0.15, z))

	make_park()
	make_horizon()
	make_clouds()

	var names = ["car_taxi", "car_sedan", "car_police", "car_hatchback", "car_stationwagon"]
	for i in range(3 if low else 5):
		var c = Node3D.new()
		add_child(c)
		prop(c, names[i], Vector3.ZERO, 3.2)
		cars.append(c)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-52, -32, 0)
	sun.light_color = Color("#fff4dc")
	sun.light_energy = 0.82
	# Динамические тени в Compatibility пересвечивают картинку и стоят FPS.
	sun.shadow_enabled = false
	add_child(sun)

	var world = WorldEnvironment.new()
	environment = Environment.new()
	var sky_material = ProceduralSkyMaterial.new()
	sky_material.sky_top_color = Color("#3f9dff")
	sky_material.sky_horizon_color = Color("#c9efff")
	sky_material.ground_horizon_color = Color("#c9efff")
	sky_material.ground_bottom_color = Color("#5fc24a")
	sky_material.sun_angle_max = 0.0
	var sky = Sky.new()
	sky.sky_material = sky_material
	sky.radiance_size = Sky.RADIANCE_SIZE_32
	environment.background_mode = Environment.BG_SKY
	environment.sky = sky
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#d9e4ff")
	environment.ambient_light_energy = 0.42
	world.environment = environment
	add_child(world)

	create_die()
	die.scale = Vector3.ONE * 0.62
	die.position.y = 0.94

	make_special_tiles()
	make_road_markings()
	make_lot_labels()

	# Всё неподвижное — одним набором мешей. Здания, машины, облака и кубик отдельно.
	Bake.merge(self, lots.values() + cars + clouds + [die])
	for cloud in clouds:
		Bake.merge(cloud)
	Bake.merge(die)
	world_ready = true

func build(i, level, owner, mortgage):
	if lots.has(i):
		lots[i].queue_free()

	var b = Node3D.new()
	add_child(b)
	b.position = tile(i) + outside(i) * 7.3
	b.rotation.y = atan2(-outside(i).x, -outside(i).z)

	var color = Palette[int(i / 4.0)]
	if mortgage:
		color = Color("#9aa1ac")

	box(b, Vector3(0, 0.15, 0), Vector3(5.0, 0.4, 5.0), color)
	var size = GROWTH[level]
	var model = prop(b, BUILDINGS[level][i % 2], Vector3(0, 0.33, 0), size)
	var height = 0.33
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		height = maxf(height, 0.33 + mi.get_aabb().end.y * size)
		if mortgage:
			mi.material_overlay = shade_material()

	# Звёзды уровня над крышей.
	for n in range(level):
		var star = ball(b, Vector3((n - (level - 1) * 0.5) * 0.72, height + 0.5, 1.2), 0.3, Color("#ffd42e"), true)
		star.scale.z = 0.55

	if owner >= 0:
		make_owner_flag(b, owner, height)

	Bake.merge(b)

	if levels.has(i) and level > levels[i]:
		b.scale = Vector3(1.15, 0.15, 1.15)
		var tween = b.create_tween()
		tween.tween_property(b, "scale", Vector3.ONE, 0.8)\
			.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

	lots[i] = b
	levels[i] = level
	heights[i] = height + 0.9
	owner_colors[i] = owner
	mortgaged[i] = mortgage

var _shade

func shade_material():
	if _shade == null:
		_shade = StandardMaterial3D.new()
		_shade.albedo_color = Color(0.25, 0.28, 0.35, 0.62)
		_shade.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_shade.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return _shade

func offset(index):
	return Vector3(-0.9 if index % 2 == 0 else 0.9, 0.34, -0.9 if index < 2 else 0.9)

func player(id, index, piece, start_pos):
	var color = Players[index % 4]
	var a = Rig.new()
	add_child(a)
	a.position = Vector3(index * 2.4 - 3.6, 0.25, 6)
	a.rotation.y = PI
	a.setup(index, color)
	avatars[id] = a

	var p = Node3D.new()
	add_child(p)
	p.position = tile(start_pos) + offset(index)
	var visual = Node3D.new()
	visual.name = "Visual"
	p.add_child(visual)
	Toon.blob(p, 0.85, -0.04)
	Toon.cyl(visual, Vector3(0, 0.1, 0), 0.55, 0.68, 0.22, color, true)
	make_token(visual, piece % 4, color)
	pawns[id] = p

func make_token(p, kind, color):
	if kind != 0:
		# Лицом по направлению прыжка (фишка смотрит вдоль +X).
		var turned = Node3D.new()
		turned.rotation.y = PI * 0.5
		p.add_child(turned)
		p = turned
	var dark = Color("#33254a")
	match kind:
		0: # машинка
			box(p, Vector3(0, 0.55, 0), Vector3(1.15, 0.42, 0.72), color, true)
			box(p, Vector3(-0.05, 0.9, 0), Vector3(0.66, 0.4, 0.62), Color("#d6f3ff"), true)
			for x in [-0.36, 0.36]:
				for z in [-0.37, 0.37]:
					ball(p, Vector3(x, 0.36, z), 0.19, dark)
			for z in [-0.2, 0.2]:
				ball(p, Vector3(0.58, 0.58, z), 0.09, Color("#fff27a"))
		1: # котёнок
			ball(p, Vector3(0, 0.55, 0), 0.4, color, true)
			ball(p, Vector3(0, 1.12, 0), 0.44, color, true)
			for x in [-0.27, 0.27]:
				Toon.cyl(p, Vector3(x, 1.52, 0), 0.01, 0.17, 0.36, color, true).rotation.z = -x
				ball(p, Vector3(x * 0.6, 1.18, 0.4), 0.075, dark)
			ball(p, Vector3(0, 1.03, 0.43), 0.07, Color("#ff9ab5"))
		2: # ракета
			Toon.cyl(p, Vector3(0, 0.85, 0), 0.34, 0.34, 0.9, Color("#fffaf0"), true)
			Toon.cyl(p, Vector3(0, 1.57, 0), 0.01, 0.35, 0.55, color, true)
			ball(p, Vector3(0, 0.98, 0.32), 0.15, Color("#69d7ff"), true)
			for x in [-0.42, 0.42]:
				box(p, Vector3(x, 0.55, 0), Vector3(0.22, 0.55, 0.14), color, true)
		_: # корона
			var gold = Color("#ffcc2b")
			Toon.cyl(p, Vector3(0, 0.62, 0), 0.52, 0.42, 0.6, gold, true)
			for n in range(5):
				var a = TAU * n / 5.0
				var at = Vector3(cos(a) * 0.4, 1.12, sin(a) * 0.4)
				Toon.cyl(p, at, 0.01, 0.17, 0.46, gold, true)
				ball(p, at + Vector3.UP * 0.28, 0.1, color)

var _moves = {}

func move_pawn(id, start, steps, index):
	if not pawns.has(id):
		return
	if _moves.has(id):
		_moves[id].kill()

	var p = pawns[id]
	var visual = p.get_node("Visual")
	var tween = create_tween()
	_moves[id] = tween
	tween.tween_interval(0.12)

	for n in range(1, steps + 1):
		var from = tile(start + n - 1) + offset(index)
		var to = tile(start + n) + offset(index)
		var dir = to - from
		tween.tween_method(hop.bind(p, visual, from, to, atan2(-dir.z, dir.x)), 0.0, 1.0, 0.26)

	tween.tween_property(visual, "scale", Vector3(1.28, 0.7, 1.28), 0.08)
	tween.tween_property(visual, "scale", Vector3.ONE, 0.25)\
		.set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)

# Один прыжок фишки по дуге с растяжением и приземлением.
func hop(t, p, visual, from, to, angle):
	var flat = from.lerp(to, smoothstep(0.0, 1.0, t))
	p.position = flat + Vector3.UP * sin(t * PI) * 1.25
	visual.rotation.y = lerp_angle(visual.rotation.y, angle, minf(1.0, t * 0.6))
	var stretch = sin(t * PI) * 0.18 - (1.0 - sin(t * PI)) * 0.1
	visual.scale = Vector3(1.0 - stretch * 0.6, 1.0 + stretch, 1.0 - stretch * 0.6)

func create_die():
	die = Node3D.new()
	add_child(die)
	die.position = Vector3(0, 0.94, 0)

	Toon.add(die, Toon.rounded_mesh(Vector3.ONE * 2.2, 0.42), Vector3.ZERO, Color("#fffaf0"), true)

	var faces = [
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK, 1],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, 6],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP, 2],
		[Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN, 5],
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP, 3],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP, 4]
	]

	for face in faces:
		var value = face[3]
		var dots = []

		if value % 2 == 1:
			dots.append(Vector2.ZERO)

		if value >= 2:
			dots.append(Vector2(-1, -1))
			dots.append(Vector2(1, 1))

		if value >= 4:
			dots.append(Vector2(-1, 1))
			dots.append(Vector2(1, -1))

		if value == 6:
			dots.append(Vector2(-1, 0))
			dots.append(Vector2(1, 0))

		for dot in dots:
			var pos = face[0] * 1.105
			pos += face[1] * dot.x * 0.55
			pos += face[2] * dot.y * 0.55
			var dot_color = Color("#e74346") if value == 1 else Color("#302b48")
			var pip = ball(die, pos, 0.19, dot_color)

			if abs(face[0].x) > 0.5:
				pip.scale.x = 0.12
			elif abs(face[0].y) > 0.5:
				pip.scale.y = 0.12
			else:
				pip.scale.z = 0.12

func throw_die(value):
	var rotations = [
		Vector3.ZERO,
		Vector3.ZERO,
		Vector3(-90, 0, 0),
		Vector3(0, 0, 90),
		Vector3(0, 0, -90),
		Vector3(90, 0, 0),
		Vector3(180, 0, 0)
	]

	die.rotation_degrees = Vector3.ZERO

	var t = create_tween()
	t.set_parallel(true)

	t.tween_property(die, "rotation_degrees",
		rotations[value] + Vector3(720, 720, 360), 0.90)

	t.tween_property(die, "position",
		Vector3(0, 5.6, 0), 0.35)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)

	var fall = create_tween()
	fall.tween_interval(0.35)

	fall.tween_property(die, "position",
		Vector3(0, 0.94, 0), 0.55)\
		.set_trans(Tween.TRANS_BOUNCE)\
		.set_ease(Tween.EASE_OUT)

func _process(delta):
	if sun == null:
		return

	clock += delta
	turn_labels()
	for i in range(clouds.size()):
		var c = clouds[i]
		c.position = c.position.rotated(Vector3.UP, delta * 0.006)

	day_timer += delta
	if day_timer > 0.2:
		day_timer = 0.0
		# Мягкий закат вместо тёмной ночи.
		var daylight = 0.5 + 0.5 * cos(clock / 90.0)
		var sky = environment.sky.sky_material
		sky.sky_top_color = Color("#6f6fd6").lerp(Color("#3f9dff"), daylight)
		sky.sky_horizon_color = Color("#ffcfae").lerp(Color("#c9efff"), daylight)
		sky.ground_horizon_color = sky.sky_horizon_color
		sun.light_color = Color("#ffc79a").lerp(Color("#fff4dc"), daylight)
		sun.light_energy = lerpf(0.68, 0.82, daylight)

	for i in range(cars.size()):
		var distance = clock * 5.0 + i * 188.0 / cars.size()
		var here = lane(distance)
		var ahead = lane(distance + 1.6)
		var behind = lane(distance - 1.6)
		cars[i].position = (here * 2.0 + ahead + behind) * 0.25
		var dir = ahead - behind
		cars[i].rotation.y = atan2(dir.x, dir.z)

func lane(distance):
	var d = fposmod(distance, 188.0)
	var side = int(d / 47.0)
	var n = fposmod(d, 47.0)
	match side:
		0:
			return Vector3(-23.5 + n, 0.1, 23.5)
		1:
			return Vector3(23.5, 0.1, 23.5 - n)
		2:
			return Vector3(23.5 - n, 0.1, -23.5)
	return Vector3(-23.5, 0.1, -23.5 + n)

func sign_text(parent, title, pos, size = 38):
	var l = Label3D.new()
	l.text = title
	l.font = GameFont
	l.font_size = size
	l.pixel_size = 0.013
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("#fffdf0")
	l.outline_modulate = Color("#33254a")
	l.outline_size = 10
	parent.add_child(l)
	return l

# Надписи лежат на клетках и не загораживают обзор.
func floor_text(i, title, size):
	var l = sign_text(self, title, tile(i) + outside(i) * 0.55 + Vector3.UP * 0.37, size)
	l.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	l.rotation = Vector3(-PI * 0.5, atan2(outside(i).x, outside(i).z), 0)
	l.pixel_size = 0.01
	l.width = 400
	l.autowrap_mode = TextServer.AUTOWRAP_WORD
	l.line_spacing = -6
	l.modulate = Color("#33254a")
	l.outline_modulate = Color("#fffdf4")
	l.double_sided = false
	floor_labels.append([l, i])
	return l

# Надпись всегда повёрнута низом к камере, чтобы читаться без переворота.
func turn_labels():
	var camera = get_viewport().get_camera_3d()
	if camera == null:
		return
	for entry in floor_labels:
		var i = entry[1]
		var out = outside(i)
		var inner = (camera.global_position - tile(i)).dot(out) < 0.0
		var facing = -out if inner else out
		entry[0].rotation.y = atan2(facing.x, facing.z)

func make_lot_labels():
	const EconomyData = preload("res://Economy.gd")
	for i in range(32):
		if i % 4 == 0:
			continue
		var price = 100 + int(i / 4.0) * 55 + (i % 4) * 15
		lot_labels[i] = floor_text(i, EconomyData.TITLES[i] + "\n" + str(price), 52)

func update_lot_label(i, owner_name, rent_amount, mortgage):
	if not lot_labels.has(i):
		return

	const EconomyData = preload("res://Economy.gd")

	var title = EconomyData.TITLES[i]

	if owner_name.is_empty():
		var price = 100 + int(i / 4.0) * 55 + (i % 4) * 15
		lot_labels[i].text = title + "\n" + str(price)

	elif mortgage:
		lot_labels[i].text = title + "\nВ залоге"

	else:
		lot_labels[i].text = title + "\n" + owner_name
		lot_labels[i].text += " • " + str(rent_amount)


func make_owner_flag(parent, owner, height):
	Toon.cyl(parent, Vector3(1.7, height + 0.7, 0.6), 0.08, 0.08, 1.6, Color("#ffffff"), true)
	box(parent, Vector3(2.3, height + 1.15, 0.6), Vector3(1.15, 0.72, 0.14), Players[owner % 4], true)
	ball(parent, Vector3(1.7, height + 1.6, 0.6), 0.17, Color("#ffd42e"), true)
	box(parent, Vector3(0, 0.28, 2.5), Vector3(5.0, 0.35, 0.35), Players[owner % 4], true)

func special_spot(i):
	var n = Node3D.new()
	add_child(n)
	n.position = tile(i) + outside(i) * 7.3
	n.rotation.y = atan2(-outside(i).x, -outside(i).z)
	Toon.cyl(n, Vector3(0, 0.12, 0), 2.7, 2.9, 0.3, Color("#f3dba6"))
	return n

func tent(n, color):
	Toon.cyl(n, Vector3(0, 1.0, 0), 1.7, 1.7, 1.7, Color("#fffaf0"), true)
	Toon.cyl(n, Vector3(0, 2.7, 0), 0.05, 2.35, 1.8, color, true)
	ball(n, Vector3(0, 3.75, 0), 0.25, Color("#ffd42e"), true)
	box(n, Vector3(0, 0.8, 1.65), Vector3(0.9, 1.3, 0.2), color.darkened(0.25))
	for k in range(8):
		var a = TAU * k / 8.0
		ball(n, Vector3(cos(a) * 2.0, 2.0, sin(a) * 2.0), 0.18, Palette[k])

func make_special_tiles():
	for i in SPECIALS:
		floor_text(i, SPECIALS[i], 60)

	var gate = tile(0) + outside(0) * 3.0
	for x in [-2.0, 2.0]:
		Toon.cyl(self, gate + Vector3(x, 1.7, 0), 0.22, 0.28, 3.4, Color("#fffaf0"), true)
		ball(self, gate + Vector3(x, 3.75, 0), 0.38, Color("#ffd42e"), true)
	box(self, gate + Vector3.UP * 3.25, Vector3(4.4, 0.9, 0.4), Color("#2fc474"), true)
	var start = sign_text(self, "СТАРТ", gate + Vector3(0, 3.25, -0.22), 52)
	start.billboard = BaseMaterial3D.BILLBOARD_DISABLED
	start.rotation.y = PI

	# Сюрприз: подарок.
	var gift = special_spot(4)
	box(gift, Vector3(0, 1.35, 0), Vector3(2.3, 2.2, 2.3), Color("#ac6bff"), true)
	box(gift, Vector3(0, 1.35, 0), Vector3(2.4, 2.26, 0.45), Color("#ffd42e"))
	box(gift, Vector3(0, 1.35, 0), Vector3(0.45, 2.26, 2.4), Color("#ffd42e"))
	for x in [-0.45, 0.45]:
		ball(gift, Vector3(x, 2.75, 0), 0.4, Color("#ffd42e"), true).scale.y = 0.65

	# Тюрьма.
	var jail = special_spot(8)
	box(jail, Vector3(0, 1.8, 0), Vector3(4.2, 3.2, 3.6), Color("#a9b4d4"), true)
	box(jail, Vector3(0, 3.6, 0), Vector3(4.6, 0.6, 4.0), Color("#66729c"), true)
	box(jail, Vector3(0, 1.5, 1.82), Vector3(2.4, 2.2, 0.12), Color("#33254a"))
	for x in [-0.9, -0.45, 0.0, 0.45, 0.9]:
		Toon.cyl(jail, Vector3(x, 1.5, 1.95), 0.07, 0.07, 2.2, Color("#e4eaff"))

	# Казна: гора монет.
	var bank = special_spot(12)
	for stack in [[-1.0, 0.2, 6], [0.0, -0.5, 10], [1.0, 0.3, 4], [0.2, 1.0, 2]]:
		for k in range(stack[2]):
			Toon.cyl(bank, Vector3(stack[0], 0.4 + k * 0.24, stack[1]), 0.65, 0.65, 0.2, Color("#ffcc2b"), true)

	# Парк отдыха.
	var park = special_spot(16)
	var t = tree(Vector3.ZERO, 1.25)
	t.reparent(park, false)
	t.position = Vector3(-0.6, 0.2, -0.3)
	prop(park, "bush", Vector3(1.4, 0.25, 0.6), 4.0)
	prop(park, "bench", Vector3(0.6, 0.25, 1.5), 3.4)

	tent(special_spot(20), Color("#ff6aa8"))
	tent(special_spot(28), Color("#ff6a4d"))

	# Полиция.
	var police = special_spot(24)
	box(police, Vector3(0, 1.8, -0.5), Vector3(4.2, 3.2, 3.0), Color("#4f94ff"), true)
	box(police, Vector3(0, 3.6, -0.5), Vector3(4.6, 0.5, 3.4), Color("#fffaf0"), true)
	box(police, Vector3(0, 1.2, 1.02), Vector3(1.1, 2.0, 0.15), Color("#2c4a86"))
	for x in [-1.35, 1.35]:
		box(police, Vector3(x, 2.1, 1.02), Vector3(0.9, 0.9, 0.12), Color("#d6f3ff"), true)
	ball(police, Vector3(-0.45, 4.0, -0.5), 0.34, Color("#ff4b5c"), true)
	ball(police, Vector3(0.45, 4.0, -0.5), 0.34, Color("#4b8bff"), true)
	prop(police, "car_police", Vector3(1.0, 0.25, 2.1), 3.0, PI * 0.5)

func bench(pos, angle):
	prop(self, "bench", pos, 4.2, angle)

func make_park():
	# Порядок совпадает с BENCHES в PartyPhysics.gd.
	bench(Vector3(-15.2, 0.18, -6.5), PI * 0.5)
	bench(Vector3(15.2, 0.18, -6.5), -PI * 0.5)
	bench(Vector3(-15.2, 0.18, 6.5), PI * 0.5)
	bench(Vector3(15.2, 0.18, 6.5), -PI * 0.5)

func make_horizon():
	var greens = [Color("#55b94a"), Color("#46a857"), Color("#69c447")]
	for i in range(16):
		var a = TAU * i / 16.0
		var r = 10.0 + (i * 7) % 6
		var hill = ball(self, Vector3(cos(a) * 66.0, -r * 0.62, sin(a) * 66.0), r, greens[i % 3])
		hill.scale = Vector3(1.25, 1.0, 1.25)
		var ta = a + 0.19
		var t = Node3D.new()
		add_child(t)
		t.position = Vector3(cos(ta) * 43.0, 0, sin(ta) * 43.0)
		Toon.cyl(t, Vector3.UP * 0.8, 0.25, 0.35, 1.6, Color("#a5653c"))
		ball(t, Vector3(0, 2.6, 0), 1.6, greens[(i + 1) % 3].darkened(0.08), true)

# Облака стоят по горизонту, а не над полем.
func make_clouds():
	for i in range(7):
		var a = TAU * i / 7.0
		var cloud = Node3D.new()
		add_child(cloud)
		cloud.position = Vector3(cos(a) * 95.0, 20.0 + (i % 3) * 5.0, sin(a) * 95.0)
		for n in range(3):
			ball(cloud, Vector3((n - 1) * 4.0, 1.2 if n == 1 else 0.0, 0), 4.2 if n == 1 else 3.0, Color("#ffffff")).scale.y = 0.72
		clouds.append(cloud)

func make_road_markings():
	for k in range(13):
		var n = -18.0 + k * 3.0
		for side in [-1.0, 1.0]:
			box(self, Vector3(n, 0.085, side * 23.5), Vector3(1.3, 0.05, 0.22), Color("#fffdf0"))
			box(self, Vector3(side * 23.5, 0.085, n), Vector3(0.22, 0.05, 1.3), Color("#fffdf0"))
