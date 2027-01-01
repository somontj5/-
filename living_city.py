from pathlib import Path
import re
import textwrap

ROOT = Path("project")


def read(name):
    path = ROOT / name
    if not path.is_file():
        raise FileNotFoundError(f"Missing file: {path}")
    return path.read_text(encoding="utf-8")


def write(name, data):
    path = ROOT / name
    path.write_text(data.rstrip() + "\n", encoding="utf-8")
    print("Updated:", path)


def replace_once(source, old, new, description):
    if old not in source:
        raise RuntimeError(
            f"Cannot apply Living City update: {description}"
        )
    return source.replace(old, new, 1)


def block(source):
    return textwrap.dedent(source).strip("\n") + "\n"


print("Generating Living City expansion 0.4")

main = read("Main.gd")
city = read("City.gd")
network = read("Network.gd")
project = read("project.godot")
presets = read("export_presets.cfg")

if "func make_menu_background" not in main:
    raise RuntimeError("The version 0.3 upgrade must be applied first.")

if "LivingCityScript" in main:
    raise RuntimeError("Living City expansion already exists.")

project = re.sub(
    r'(?m)^config/version=.*$',
    'config/version="0.4.0"',
    project,
)

presets = re.sub(
    r"(?m)^version/code=.*$",
    "version/code=4",
    presets,
)

presets = re.sub(
    r"(?m)^version/name=.*$",
    'version/name="0.4.0"',
    presets,
)

write("project.godot", project)
write("export_presets.cfg", presets)

living = block(r'''
extends Node3D

var city
var low = true
var elapsed = 0.0

var actors = {}
var animated_people = []
var birds = []
var balloons = []
var airships = []
var fireflies = []
var effects = []
var decorations = []
var moving_clouds = []
var active_effect_count = 0

var shadow_material
var disc_mesh
var static_batches = {}

const SKIN = [
	Color("#ffcfaa"),
	Color("#dca37c"),
	Color("#a87254"),
	Color("#f2bc93")
]

const HAIR = [
	Color("#593824"),
	Color("#312c38"),
	Color("#be7b35"),
	Color("#74533a")
]

const CLOTHES = [
	Color("#ec6667"),
	Color("#479bea"),
	Color("#9c70eb"),
	Color("#efac42"),
	Color("#50bc87"),
	Color("#e382bb"),
	Color("#58bac3")
]

const FLOWERS = [
	Color("#fffbef"),
	Color("#ff7897"),
	Color("#ffc94c"),
	Color("#bf86ed"),
	Color("#f49d59")
]


func setup(world, preview = false):
	city = world
	low = world.low

	create_shadow_resources()
	make_garden()
	make_extra_trees()
	make_street_kiosks()
	make_balloons()
	make_people()
	make_birds()
	make_airships()
	make_fireflies()
	make_city_border()

	if not preview:
		for id in city.avatars:
			register_actor(id)

	merge_static_decorations()


func create_shadow_resources():
	shadow_material = StandardMaterial3D.new()

	shadow_material.albedo_color = Color(
		0.035, 0.085, 0.13, 0.22
	)

	shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	disc_mesh = CylinderMesh.new()
	disc_mesh.top_radius = 1.0
	disc_mesh.bottom_radius = 1.0
	disc_mesh.height = 0.018
	disc_mesh.radial_segments = 12


func shadow(parent, pos, size):
	var obj = MeshInstance3D.new()
	obj.mesh = disc_mesh
	obj.material_override = shadow_material
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	obj.position = pos
	obj.scale = Vector3(size.x, 1.0, size.y)

	parent.add_child(obj)
	return obj


func static_box(pos, size, color):
	var obj = city.box(self, pos, size, color)
	decorations.append(obj)
	return obj


func static_ball(pos, radius, color):
	var obj = city.ball(self, pos, radius, color)
	decorations.append(obj)
	return obj


func merge_static_decorations():
	for obj in decorations:
		if not is_instance_valid(obj):
			continue

		var mesh_id = obj.mesh.get_instance_id()
		var mat_id = obj.material_override.get_instance_id()
		var key = str(mesh_id) + "_" + str(mat_id)

		if not static_batches.has(key):
			static_batches[key] = []

		static_batches[key].append(obj)

	for key in static_batches:
		var list = static_batches[key]

		if list.size() < 3:
			continue

		var first = list[0]

		var multi = MultiMesh.new()
		multi.transform_format = MultiMesh.TRANSFORM_3D
		multi.mesh = first.mesh
		multi.instance_count = list.size()

		for index in range(list.size()):
			var obj = list[index]
			multi.set_instance_transform(index, obj.transform)

		var batch = MultiMeshInstance3D.new()
		batch.multimesh = multi
		batch.material_override = first.material_override

		batch.cast_shadow = (
			GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)

		add_child(batch)

		for obj in list:
			obj.queue_free()

	static_batches.clear()
	decorations.clear()


func register_actor(id):
	var avatar = city.avatars[id]

	if avatar.get_child_count() < 14:
		return

	var body = avatar.get_child(0)
	var head = avatar.get_child(1)

	var character_index = actors.size()

	var outfit = city.Players[character_index % 4]

	var hair = city.ball(
		avatar,
		Vector3(0, 1.70, 0.18),
		0.43,
		HAIR[character_index % HAIR.size()]
	)

	hair.scale = Vector3(1.0, 0.72, 0.85)

	var nose = city.ball(
		avatar,
		Vector3(0, 1.43, -0.46),
		0.067,
		Color("#f4b790")
	)

	var mouth = city.box(
		avatar,
		Vector3(0, 1.33, -0.415),
		Vector3(0.17, 0.035, 0.035),
		Color("#864c48")
	)

	var backpack = city.box(
		avatar,
		Vector3(0, 0.88, 0.33),
		Vector3(0.55, 0.70, 0.25),
		outfit.darkened(0.28)
	)

	var pocket = city.box(
		avatar,
		Vector3(0, 0.77, 0.48),
		Vector3(0.41, 0.29, 0.11),
		outfit.darkened(0.1)
	)

	var badge = city.ball(
		avatar,
		Vector3(0.18, 0.98, -0.26),
		0.088,
		Color("#ffd260")
	)

	var actor_shadow = shadow(
		self,
		Vector3(avatar.position.x, 0.245, avatar.position.z),
		Vector2(0.62, 0.40)
	)

	var parts = []

	for index in range(avatar.get_child_count()):
		var part = avatar.get_child(index)

		if part is Node3D:
			parts.append({
				"node": part,
				"position": part.position,
				"rotation": part.rotation,
				"scale": part.scale
			})

	actors[id] = {
		"avatar": avatar,
		"parts": parts,
		"body": body,
		"head": head,
		"shadow": actor_shadow,
		"previous": avatar.position,
		"walk": 0.0,
		"speed": 0.0,
		"emote": "",
		"remaining": 0.0,
		"landing": 0.0,
		"air": false,
		"phase": float(character_index) * 1.3,
		"hair": hair,
		"nose": nose,
		"mouth": mouth,
		"backpack": backpack,
		"pocket": pocket,
		"badge": badge
	}


func emote(id, kind):
	if not actors.has(id):
		return

	var a = actors[id]

	a.emote = kind

	match kind:
		"wave":
			a.remaining = 2.5
		"dance":
			a.remaining = 5.0
		"happy":
			a.remaining = 3.0
		"spin":
			a.remaining = 2.2
		"bounce":
			a.remaining = 3.2
		_:
			a.remaining = 0.0


func animate_actors(delta):
	for id in actors:
		var a = actors[id]
		var avatar = a.avatar

		if not is_instance_valid(avatar):
			continue

		a.shadow.visible = avatar.visible

		if not avatar.visible:
			continue

		var movement = avatar.position - a.previous
		movement.y = 0.0

		var speed = movement.length() / maxf(delta, 0.001)
		speed = minf(speed, 8.0)

		a.speed = lerpf(
			a.speed,
			speed,
			minf(1.0, delta * 10.0)
		)

		a.previous = avatar.position
		a.walk += delta * (4.0 + a.speed * 1.4)

		var strength = clampf(a.speed / 4.8, 0.0, 1.0)
		var swing = sin(a.walk) * strength

		var breathing = sin(elapsed * 2.7 + a.phase) * 0.022

		var bob = abs(cos(a.walk)) * 0.075 * strength

		var airborne = avatar.position.y > 0.34

		if a.air and not airborne:
			a.landing = 0.19

		a.air = airborne
		a.landing = maxf(0.0, a.landing - delta)

		var squat = (
			sin(a.landing / 0.19 * PI) * 0.12
			if a.landing > 0.0
			else 0.0
		)

		a.remaining = maxf(0.0, a.remaining - delta)

		if a.remaining <= 0.0:
			a.emote = ""

		var gesture = a.emote

		var dance = (
			sin(elapsed * 9.0)
			if gesture == "dance"
			else 0.0
		)

		var excitement = 0.0

		if gesture == "happy" or gesture == "bounce":
			excitement = abs(sin(elapsed * 6.7)) * 0.28

		var spin_angle = 0.0

		if gesture == "spin":
			var progress = 1.0 - a.remaining / 2.2
			spin_angle = progress * TAU * 3.0

		for n in range(a.parts.size()):
			var entry = a.parts[n]
			var obj = entry.node

			if not is_instance_valid(obj):
				continue

			obj.position = entry.position
			obj.rotation = entry.rotation
			obj.scale = entry.scale

			var upper = (
				n == 0 or n == 1 or n == 2 or n == 3
				or n == 4 or n == 7 or n >= 10
			)

			if upper:
				obj.position.y += breathing + bob - squat
				obj.position.x += dance * 0.09

			obj.position.y += excitement

			if n == 0:
				obj.rotation.x = -strength * 0.10
				obj.rotation.z = dance * 0.15

			if n == 4 or n == 7:
				var blinking = fposmod(
					elapsed + a.phase,
					3.9
				)

				if blinking < 0.11:
					obj.scale.y *= 0.13

			if n == 5 or n == 6 or n == 8 or n == 9:
				var side = 1.0 if n <= 6 else -1.0

				obj.position.z += swing * side * 0.22
				obj.position.y += maxf(
					0.0,
					-swing * side
				) * 0.12

				obj.rotation.x = swing * side * 0.32

				if airborne:
					obj.position.z -= side * 0.16
					obj.rotation.x = side * 0.38

			if n >= 10 and n <= 13:
				var side = 1.0 if n <= 11 else -1.0

				obj.position.z -= swing * side * 0.24
				obj.rotation.x = -swing * side * 0.35

				if airborne or gesture == "happy":
					obj.position.y += 0.57
					obj.position.x -= side * 0.19
					obj.rotation.z = -side * 1.0

				if gesture == "wave" and n >= 12:
					obj.position.y += 0.75
					obj.position.x += 0.13
					obj.rotation.z = 0.9 + sin(elapsed * 13.0) * 0.38

				if gesture == "dance":
					obj.position.y += 0.38 + dance * side * 0.27
					obj.position.x -= side * 0.22
					obj.rotation.z = side * dance

			if spin_angle != 0.0:
				obj.position = obj.position.rotated(
					Vector3.UP,
					spin_angle
				)

				obj.rotation.y += spin_angle

		var height = maxf(0.0, avatar.position.y - 0.25)

		a.shadow.position = Vector3(
			avatar.position.x,
			0.245,
			avatar.position.z
		)

		var factor = 1.0 / (1.0 + height * 0.32)

		a.shadow.scale = Vector3(
			0.62 * factor,
			1.0,
			0.40 * factor
		)


func make_garden():
	var rng = RandomNumberGenerator.new()
	rng.seed = 42031

	var total = 22 if low else 58

	for i in range(total):
		var x = rng.randf_range(-15.0, 15.0)
		var z = rng.randf_range(-15.0, 15.0)

		if abs(x) < 3.5 or abs(z) < 3.5:
			continue

		if abs(abs(x) - 12.0) < 1.9:
			continue

		if abs(abs(z) - 12.0) < 1.9:
			continue

		var size = 0.19 if i % 2 == 0 else 0.28

		var bush = static_ball(
			Vector3(x, 0.36, z),
			size,
			Color("#54ac65")
		)

		bush.scale = Vector3(1.4, 0.78, 1.1)

		static_ball(
			Vector3(x + 0.08, 0.57, z),
			0.09,
			FLOWERS[i % FLOWERS.size()]
		)

	for side in [-1, 1]:
		for i in range(8):
			var z = -14.0 + i * 4.0

			static_box(
				Vector3(side * 16.8, 0.55, z),
				Vector3(0.17, 0.78, 0.17),
				Color("#c99865")
			)


func make_extra_trees():
	var positions = [
		Vector3(-14, 0.2, -10),
		Vector3(14, 0.2, -10),
		Vector3(-14, 0.2, 10),
		Vector3(14, 0.2, 10)
	]

	if not low:
		positions.append(Vector3(-5, 0.2, 15))
		positions.append(Vector3(5, 0.2, 15))
		positions.append(Vector3(-5, 0.2, -15))
		positions.append(Vector3(5, 0.2, -15))

	for i in range(positions.size()):
		var p = positions[i]

		static_box(
			p + Vector3.UP * 1.05,
			Vector3(0.34, 2.10, 0.34),
			Color("#965c39")
		)

		static_ball(
			p + Vector3.UP * 2.6,
			1.10,
			Color("#56b970")
		)

		static_ball(
			p + Vector3(0.44, 3.12, 0),
			0.82,
			Color("#83d56c")
		)

		static_ball(
			p + Vector3(-0.49, 2.90, 0.28),
			0.74,
			Color("#69c976")
		)

		shadow(
			self,
			p + Vector3(0.30, 0.05, 0.20),
			Vector2(1.38, 0.87)
		)


func make_street_kiosks():
	for side in [-1, 1]:
		var pos = Vector3(side * 9.0, 0.25, 3.0)
		var roof_color = Color("#f36d75")

		if side > 0:
			roof_color = Color("#63badb")

		static_box(
			pos + Vector3.UP * 0.60,
			Vector3(2.15, 1.2, 1.35),
			Color("#ffe5b1")
		)

		static_box(
			pos + Vector3.UP * 1.26,
			Vector3(2.44, 0.18, 1.55),
			Color("#fff5df")
		)

		for x in [-0.95, 0.95]:
			static_box(
				pos + Vector3(x, 1.8, 0),
				Vector3(0.14, 1.55, 0.14),
				Color("#cd8b52")
			)

		static_box(
			pos + Vector3.UP * 2.67,
			Vector3(2.75, 0.26, 1.88),
			roof_color
		)

		for j in range(4):
			var x = -0.78 + j * 0.52

			static_ball(
				pos + Vector3(x, 1.51, 0),
				0.19,
				FLOWERS[j % FLOWERS.size()]
			)

		city.sign_text(
			self,
			"МОРОЖЕНОЕ" if side < 0 else "ЛИМОНАД",
			pos + Vector3.UP * 3.30,
			25
		)


func make_balloons():
	var total = 3 if low else 8

	for i in range(total):
		var holder = Node3D.new()
		add_child(holder)

		var x = -9.0 if i % 2 == 0 else 9.0
		var z = 2.6 + float(i % 3) * 0.52

		holder.position = Vector3(
			x + float(i % 4) * 0.32,
			3.8 + float(i % 3) * 0.32,
			z
		)

		var balloon = city.ball(
			holder,
			Vector3.ZERO,
			0.32,
			CLOTHES[i % CLOTHES.size()]
		)

		balloon.scale = Vector3(1.0, 1.25, 1.0)

		city.box(
			holder,
			Vector3(0, -0.85, 0),
			Vector3(0.02, 1.25, 0.02),
			Color("#faf9e8")
		)

		balloons.append({
			"node": holder,
			"base": holder.position,
			"phase": float(i)
		})


func make_people():
	var total = 2 if low else 8

	for i in range(total):
		var person = Node3D.new()
		add_child(person)

		var color = CLOTHES[i % CLOTHES.size()]

		city.box(
			person,
			Vector3(0, 0.68, 0),
			Vector3(0.48, 0.65, 0.38),
			color
		)

		city.ball(
			person,
			Vector3(0, 1.23, 0),
			0.34,
			SKIN[i % SKIN.size()]
		)

		var hair = city.ball(
			person,
			Vector3(0, 1.40, 0.04),
			0.32,
			HAIR[i % HAIR.size()]
		)

		hair.scale.y = 0.7

		var legs = []

		for x in [-0.13, 0.13]:
			var leg = city.box(
				person,
				Vector3(x, 0.22, 0),
				Vector3(0.20, 0.44, 0.26),
				Color("#35465d")
			)

			legs.append(leg)

		var route = -12.0 if i % 2 == 0 else 12.0

		animated_people.append({
			"node": person,
			"legs": legs,
			"route": route,
			"phase": float(i) * 7.8,
			"speed": 0.75 + float(i % 3) * 0.23,
			"axis": i % 2
		})


func make_birds():
	var count = 3 if low else 9

	for i in range(count):
		var bird = Node3D.new()
		add_child(bird)

		var left = city.box(
			bird,
			Vector3(-0.32, 0, 0),
			Vector3(0.66, 0.08, 0.22),
			Color("#fffef1")
		)

		var right = city.box(
			bird,
			Vector3(0.32, 0, 0),
			Vector3(0.66, 0.08, 0.22),
			Color("#fffef1")
		)

		birds.append({
			"node": bird,
			"left": left,
			"right": right,
			"phase": float(i) * 0.8,
			"radius": 17.0 + float(i) * 1.6
		})


func make_airships():
	var total = 1 if low else 2

	for i in range(total):
		var ship = Node3D.new()
		add_child(ship)

		var body = city.ball(
			ship,
			Vector3.ZERO,
			1.7,
			Color("#ffbc57") if i == 0 else Color("#78d8ef")
		)

		body.scale = Vector3(2.35, 0.85, 0.86)

		city.box(
			ship,
			Vector3(0, -1.55, 0),
			Vector3(2.5, 0.83, 1.15),
			Color("#f8eee0")
		)

		for x in [-0.72, 0.0, 0.72]:
			city.box(
				ship,
				Vector3(x, -1.55, 0.60),
				Vector3(0.37, 0.35, 0.08),
				Color("#5999bf")
			)

		city.box(
			ship,
			Vector3(-3.2, 0.6, 0),
			Vector3(0.75, 1.4, 0.26),
			Color("#e66b63")
		)

		airships.append(ship)


func make_fireflies():
	if low:
		return

	for i in range(22):
		var light_ball = city.ball(
			self,
			Vector3.ZERO,
			0.069,
			Color("#fff787")
		)

		fireflies.append(light_ball)


func make_city_border():
	var total = 12 if low else 25

	for i in range(total):
		var angle = TAU * i / total
		var distance = 43.0 + float(i % 3) * 3.5

		var height = 3.5 + float((i * 13) % 8)

		var pos = Vector3(
			cos(angle) * distance,
			height * 0.5,
			sin(angle) * distance
		)

		var color = Color("#9cb8cb").lerp(
			Color("#c6d6db"),
			float(i % 4) / 4.0
		)

		static_box(
			pos,
			Vector3(4.5, height, 4.5),
			color
		)

		static_box(
			pos + Vector3.UP * (height * 0.5 + 0.18),
			Vector3(4.7, 0.36, 4.7),
			color.darkened(0.13)
		)


func animate_world(delta):
	for balloon in balloons:
		var phase = balloon.phase

		balloon.node.position = balloon.base + Vector3(
			sin(elapsed * 1.15 + phase) * 0.15,
			sin(elapsed * 1.65 + phase) * 0.16,
			0
		)

	for person in animated_people:
		var t = fposmod(
			elapsed * person.speed + person.phase,
			52.0
		)

		var distance = -13.0 + t if t < 26.0 else 39.0 - t
		var direction = 1.0 if t < 26.0 else -1.0

		var p = person.node

		if person.axis == 0:
			p.position = Vector3(person.route, 0.24, distance)
			p.rotation.y = PI if direction > 0 else 0.0
		else:
			p.position = Vector3(distance, 0.24, person.route)
			p.rotation.y = -PI * 0.5 * direction

		var step = sin(elapsed * 6.2 + person.phase)

		p.position.y += abs(step) * 0.045

		person.legs[0].rotation.x = step * 0.34
		person.legs[1].rotation.x = -step * 0.34

	for bird in birds:
		var phase = bird.phase
		var angle = elapsed * 0.125 + phase
		var radius = bird.radius

		bird.node.position = Vector3(
			sin(angle) * radius,
			12.0 + 1.8 * sin(elapsed * 0.52 + phase),
			cos(angle) * radius
		)

		bird.node.rotation.y = angle

		var flap = sin(elapsed * 6.5 + phase) * 0.55

		bird.left.rotation.z = flap
		bird.right.rotation.z = -flap

	for i in range(airships.size()):
		var ship = airships[i]

		var angle = elapsed * 0.024 + i * PI

		ship.position = Vector3(
			sin(angle) * 39.0,
			26.0 + 2.0 * sin(elapsed * 0.14 + i),
			cos(angle) * 39.0
		)

		ship.rotation.y = angle

	var day = 0.5 + 0.5 * cos(city.clock / 75.0)

	for i in range(fireflies.size()):
		var f = fireflies[i]
		f.visible = day < 0.36

		if f.visible:
			var phase = float(i) * 2.31

			f.position = Vector3(
				sin(phase) * 10.0 + sin(elapsed + phase),
				1.1 + sin(elapsed * 1.2 + phase) * 0.48,
				cos(phase) * 10.0 + cos(elapsed + phase)
			)

			var pulse = 0.6 + 0.4 * sin(elapsed * 3.0 + phase)
			f.scale = Vector3.ONE * pulse


func money_effect(id, amount):
	if amount == 0 or not actors.has(id):
		return

	var avatar = actors[id].avatar
	var pos = avatar.position + Vector3.UP * 2.75

	var value = "+" + str(amount) if amount > 0 else str(amount)

	var label = city.sign_text(self, value, pos, 40)

	label.modulate = (
		Color("#ffe269")
		if amount > 0
		else Color("#ff7373")
	)

	var tween = create_tween().set_parallel(true)

	tween.tween_property(
		label,
		"position",
		pos + Vector3.UP * 1.5,
		1.35
	)

	tween.tween_property(
		label,
		"modulate:a",
		0.0,
		1.35
	)

	tween.chain().tween_callback(label.queue_free)

	if amount > 0:
		coins(pos)


func coins(pos):
	var total = 4 if low else 9

	for i in range(total):
		if active_effect_count >= 72:
			break

		var coin = city.ball(
			self,
			pos,
			0.135,
			Color("#ffce39")
		)

		coin.scale = Vector3(1.0, 1.0, 0.24)

		var angle = TAU * i / total

		active_effect_count += 1

		effects.append({
			"node": coin,
			"velocity": Vector3(
				cos(angle) * 1.3,
				randf_range(2.0, 4.0),
				sin(angle) * 1.3
			),
			"gravity": 7.0,
			"duration": 1.2,
			"remaining": 1.2,
			"scale": coin.scale
		})


func construction(i, level):
	var position_at_lot = (
		city.tile(i) + city.outside(i) * 7.3
	)

	var total = 7 if low else 16

	for n in range(total):
		if active_effect_count >= 72:
			break

		var angle = TAU * n / total

		var origin = position_at_lot + Vector3(
			cos(angle) * 2.3,
			0.55,
			sin(angle) * 2.3
		)

		var obj = city.ball(
			self,
			origin,
			0.31,
			Color("#eadac0")
		)

		active_effect_count += 1

		effects.append({
			"node": obj,
			"velocity": Vector3(
				cos(angle) * 1.3,
				randf_range(1.0, 2.5),
				sin(angle) * 1.3
			),
			"gravity": 0.8,
			"duration": 0.95,
			"remaining": 0.95,
			"scale": Vector3.ONE
		})

	var heights = [2.8, 5.0, 7.8, 11.5, 16.0, 23.0]

	var roof = position_at_lot + Vector3.UP * (
		heights[level] + 2.2
	)

	var label = city.sign_text(
		self,
		"УРОВЕНЬ " + str(level),
		roof,
		45
	)

	label.modulate = Color("#ffe67a")

	var tween = create_tween().set_parallel(true)

	tween.tween_property(
		label,
		"position",
		roof + Vector3.UP * 1.8,
		1.8
	)

	tween.tween_property(label, "modulate:a", 0.0, 1.8)
	tween.chain().tween_callback(label.queue_free)

	if level >= 4:
		firework(roof)


func firework(position_3d):
	var total = 12 if low else 32

	for i in range(total):
		if active_effect_count >= 72:
			break

		var angle = TAU * i / total

		var color = CLOTHES[i % CLOTHES.size()]

		var obj = city.ball(
			self,
			position_3d,
			0.16,
			color
		)

		active_effect_count += 1

		effects.append({
			"node": obj,
			"velocity": Vector3(
				cos(angle) * randf_range(2.0, 5.0),
				randf_range(-1.0, 4.5),
				sin(angle) * randf_range(2.0, 5.0)
			),
			"gravity": 3.8,
			"duration": 1.7,
			"remaining": 1.7,
			"scale": Vector3.ONE
		})


func update_effects(delta):
	for index in range(effects.size() - 1, -1, -1):
		var e = effects[index]

		e.remaining -= delta

		if e.remaining <= 0.0 or not is_instance_valid(e.node):
			if is_instance_valid(e.node):
				e.node.queue_free()

			effects.remove_at(index)
			active_effect_count = maxi(0, active_effect_count - 1)
			continue

		e.velocity.y -= e.gravity * delta

		e.node.position += e.velocity * delta
		e.node.rotate_y(delta * 6.0)

		var factor = clampf(
			e.remaining / e.duration * 2.0,
			0.0,
			1.0
		)

		e.node.scale = e.scale * factor


func update_lighting():
	if city.environment == null:
		return

	var angle = city.clock / 75.0

	var day = 0.5 + 0.5 * cos(angle)

	var night_color = Color("#192949")
	var day_color = Color("#86d4f5")

	var sunset = 1.0 - abs(day - 0.45) * 4.2
	sunset = clampf(sunset, 0.0, 1.0)

	var sky = night_color.lerp(day_color, day)

	sky = sky.lerp(
		Color("#efae9c"),
		sunset * 0.62
	)

	city.environment.background_color = sky

	city.sun.light_color = Color("#d8e6ff").lerp(
		Color("#fff2dd"),
		day
	)

	city.sun.light_color = city.sun.light_color.lerp(
		Color("#ffbc8f"),
		sunset * 0.65
	)

	city.sun.rotation_degrees = Vector3(
		-32.0 - day * 26.0,
		-35.0 + sin(angle) * 28.0,
		0.0
	)


func _process(delta):
	if city == null or not is_instance_valid(city):
		return

	elapsed += delta

	animate_actors(delta)
	animate_world(delta)
	update_effects(delta)
	update_lighting()
''')

write("LivingCity.gd", living)

main = replace_once(
    main,
    'const CityScript = preload("res://City.gd")',
    '''const CityScript = preload("res://City.gd")
const LivingCityScript = preload("res://LivingCity.gd")''',
    "living city preload",
)

main = replace_once(
    main,
    "var menu_world",
    """var living
var preview_living
var emotions_panel
var emotions_button
var level_notification
var menu_world""",
    "living city state",
)

main = replace_once(
    main,
    "\tmake_event_panel()\n",
    """\tmake_event_panel()
	make_emotions_panel()
""",
    "emotion interface",
)

main = replace_once(
    main,
    "\tnet.disconnected.connect(player_left)\n",
    """\tnet.disconnected.connect(player_left)
	net.emotion_received.connect(receive_emotion)
""",
    "network emotion signal",
)

main = replace_once(
    main,
    "\tif menu_world != null:\n\t\tmenu_world.queue_free()",
    """\tif preview_living != null:
		preview_living.queue_free()
		preview_living = null

	if menu_world != null:
		menu_world.queue_free()""",
    "preview deletion",
)

main = replace_once(
    main,
    """\tmenu.hide()
	hud.show()""",
    """\tliving = LivingCityScript.new()
	add_child(living)
	living.setup(city, false)

	menu.hide()
	hud.show()
	emotions_button.show()""",
    "game expansion startup",
)

main = replace_once(
    main,
    """\tcam.position = Vector3(31, 23, 37)
	cam.look_at(Vector3(0, 3, 0))""",
    """\tpreview_living = LivingCityScript.new()
	add_child(preview_living)
	preview_living.setup(menu_world, true)

	cam.position = Vector3(31, 23, 37)
	cam.look_at(Vector3(0, 3, 0))""",
    "menu expansion startup",
)

main = replace_once(
    main,
    """\tupdate_world_labels()
	refresh_ui()
	update_layout()""",
    """\tif not old.is_empty():
		living_notifications(old, state)

	update_world_labels()
	refresh_ui()
	update_layout()""",
    "money and construction notifications",
)

main = replace_once(
    main,
    """\tif player_cards != null:
		player_cards.position = Vector2(margin, 10.0)""",
    """\tif player_cards != null:
		player_cards.position = Vector2(margin, 10.0)

	if emotions_button != null:
		emotions_button.position = Vector2(
			size.x - 140.0 - margin,
			size.y - 237.0
		)

	if emotions_panel != null:
		emotions_panel.position = Vector2(
			(size.x - 520.0) * 0.5,
			(size.y - 235.0) * 0.5
		)""",
    "responsive emotion menu",
)

main = main.replace(
    'CITY EXPANSION 0.3 • 2–4 игрока',
    'LIVING CITY 0.4 • 2–4 игрока',
)

main = main.replace(
    "if not playing or catalog.visible or stats.visible:",
    "if not playing or catalog.visible or stats.visible or emotions_panel.visible:",
)

main = main.replace(
    "if catalog.visible or stats.visible or not state.people[self_id].alive:",
    "if catalog.visible or stats.visible or emotions_panel.visible or not state.people[self_id].alive:",
)

main += block(r'''


func make_emotions_panel():
	emotions_button = button(ui, "Эмоции", toggle_emotions, 126)
	emotions_button.hide()

	emotions_panel = panel(
		Vector2(380, 240),
		Vector2(520, 235)
	)

	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	emotions_panel.add_child(column)

	var title = text(column, "ЭМОЦИИ", 25)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var first = row(column)

	button(first, "Привет", use_emotion.bind("wave"), 150)
	button(first, "Танец", use_emotion.bind("dance"), 150)
	button(first, "Радость", use_emotion.bind("happy"), 150)

	var second = row(column)

	button(second, "Вертушка", use_emotion.bind("spin"), 150)
	button(second, "Прыжки", use_emotion.bind("bounce"), 150)
	button(second, "Закрыть", emotions_panel.hide, 150)

	emotions_panel.hide()


func toggle_emotions():
	catalog.hide()
	stats.hide()
	reset_fingers()

	emotions_panel.visible = not emotions_panel.visible


func use_emotion(kind):
	emotions_panel.hide()

	if living == null:
		return

	if not state.people[self_id].alive:
		return

	living.emote(self_id, kind)

	if not local:
		net.send_emotion(kind)


func receive_emotion(id, kind):
	if living == null or state.is_empty():
		return

	if not state.people.has(id):
		return

	if not state.people[id].alive:
		return

	living.emote(id, kind)


func living_notifications(old, current):
	if living == null:
		return

	for id in current.order:
		if not old.people.has(id):
			continue

		var previous_cash = old.people[id].cash
		var current_cash = current.people[id].cash

		var amount = current_cash - previous_cash

		if amount != 0:
			living.money_effect(id, amount)

		if amount >= 250:
			living.emote(id, "happy")

	for i in range(current.lots.size()):
		var previous_level = old.lots[i].level
		var current_level = current.lots[i].level

		if current_level > previous_level:
			living.construction(i, current_level)

		if old.lots[i].owner == 0 and current.lots[i].owner != 0:
			var owner = current.lots[i].owner

			if city.pawns.has(owner):
				living.coins(
					city.pawns[owner].position + Vector3.UP * 1.3
				)

	if current.phase == "finished" and old.phase != "finished":
		for id in current.order:
			if current.people[id].alive:
				living.emote(id, "dance")

		living.firework(Vector3(-4, 8, 0))
		living.firework(Vector3(4, 10, 0))
''')

write("Main.gd", main)

network = replace_once(
    network,
    "signal disconnected(id)",
    """signal disconnected(id)
signal emotion_received(id, kind)

var emotion_times = {}

const EMOTIONS = [
	"wave",
	"dance",
	"happy",
	"spin",
	"bounce"
]""",
    "emotion network protocol",
)

network += block(r'''


func send_emotion(kind):
	if not started or not EMOTIONS.has(kind):
		return

	if multiplayer.is_server():
		relay_emotion.rpc(1, kind)
	else:
		request_emotion.rpc_id(1, kind)


@rpc("any_peer", "call_remote", "reliable")
func request_emotion(kind: String):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	if not EMOTIONS.has(kind):
		return

	var now = Time.get_ticks_msec()

	if now - emotion_times.get(id, -1000) < 350:
		return

	emotion_times[id] = now

	emotion_received.emit(id, kind)
	relay_emotion.rpc(id, kind)


@rpc("authority", "call_remote", "reliable")
func relay_emotion(id: int, kind: String):
	if id == multiplayer.get_unique_id():
		return

	if not EMOTIONS.has(kind):
		return

	emotion_received.emit(id, kind)
''')

write("Network.gd", network)

city = city.replace(
    'Color("#93cf8d")',
    'Color("#8bc686")',
)

city = city.replace(
    'Color("#e7d2b2")',
    'Color("#e8d7ba")',
)

city = city.replace(
    'Color("#4d586c")',
    'Color("#505e72")',
)

city = city.replace(
    'Color("#79b982")',
    'Color("#78b889")',
)

write("City.gd", city)

readme = read("README.txt")

readme += """

------------------------------------------------------------
ОБНОВЛЕНИЕ 0.4 — LIVING CITY
------------------------------------------------------------

Новые функции:

- Процедурная ходьба и движение рук.
- Дыхание персонажей.
- Анимация моргания.
- Визуальные реакции на прыжки и приземление.
- Анимированные эмоции.
- Передача эмоций по локальной сети.
- Декоративные пешеходы.
- Птицы и дирижабли.
- Киоски с напитками и мороженым.
- Воздушные шарики.
- Дополнительная растительность.
- Декоративные здания вдали.
- Ночные светлячки в режиме высокой графики.
- Изменение оттенка неба в течение суток.
- Строительная пыль.
- Фейерверки.
- Анимация получения денег.
- Цветные индикаторы доходов и расходов.
- Частичное объединение декоративной геометрии MultiMesh.

Управление:

Эмоции — открывает меню анимаций.
Привет — персонаж машет рукой.
Танец — персонаж танцует.
Радость — персонаж подпрыгивает.
Вертушка — вращение персонажа.
Прыжки — серия декоративных прыжков.

На слабых устройствах рекомендуется выключать высокую графику.

Для сетевой игры все участники должны использовать одну версию.
"""

write("README.txt", readme)

checks = {
    "Main.gd": [
        "LivingCityScript",
        "func make_emotions_panel(",
        "func living_notifications(",
        "net.emotion_received.connect",
    ],
    "LivingCity.gd": [
        "func animate_actors(",
        "func make_people(",
        "func firework(",
        "func construction(",
        "func make_airships(",
        "func merge_static_decorations(",
    ],
    "Network.gd": [
        "func send_emotion(",
        "func relay_emotion(",
    ],
    "project.godot": [
        "textures/vram_compression/import_etc2_astc=true",
    ],
}

for name, markers in checks.items():
    data = read(name)

    for marker in markers:
        if marker not in data:
            raise RuntimeError(
                f"Validation failed in {name}: {marker}"
            )

print()
print("Living City expansion 0.4 generated.")
print("World decorations enabled.")
print("Character animations enabled.")
print("Network emotions enabled.")
print("Ready for Godot import and Android export.")