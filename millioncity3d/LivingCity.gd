extends Node3D
# Жители, птицы и эффекты. Центр площади намеренно оставлен свободным.

const Rig = preload("res://Rig.gd")

var city
var low = true
var elapsed = 0.0
var actors = {}
var walkers = []
var birds = []
var effects = []
var active_effect_count = 0


func setup(world, preview = false):
	city = world
	low = world.low
	make_people()
	make_birds()
	if not preview:
		for id in city.avatars:
			actors[id] = {"avatar": city.avatars[id]}


func emote(id, kind):
	if actors.has(id):
		actors[id].avatar.emote(kind)


func make_people():
	# Пешеходы гуляют за игровым полем, по внешнему тротуару.
	for i in range(2 if low else 5):
		var person = Rig.new()
		add_child(person)
		person.position = walk_point(i * 37.0)
		person.setup(i + 1, null, false)
		walkers.append({"node": person, "distance": i * 40.0, "speed": 1.7 + (i % 3) * 0.25})


func walk_point(distance):
	var r = 25.4
	var d = fposmod(distance, r * 8.0)
	var n = fposmod(d, r * 2.0)
	match int(d / (r * 2.0)):
		0:
			return Vector3(-r + n, 0.12, r)
		1:
			return Vector3(r, 0.12, r - n)
		2:
			return Vector3(r - n, 0.12, -r)
	return Vector3(-r, 0.12, -r + n)


func make_birds():
	for i in range(2 if low else 4):
		var bird = Node3D.new()
		add_child(bird)
		city.ball(bird, Vector3.ZERO, 0.28, Color("#fffef4"), true).scale = Vector3(0.9, 0.8, 1.5)
		var wings = []
		for side in [-1.0, 1.0]:
			var pivot = Node3D.new()
			bird.add_child(pivot)
			city.box(pivot, Vector3(side * 0.5, 0, 0), Vector3(0.8, 0.08, 0.36), Color("#fffef4"))
			wings.append(pivot)
		birds.append({"node": bird, "wings": wings, "phase": i * 1.7, "radius": 38.0 + i * 3.0})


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
		if active_effect_count >= (28 if low else 72):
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
		if active_effect_count >= (28 if low else 72):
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

	var roof = position_at_lot + Vector3.UP * (
		city.heights.get(i, 6.0) + 1.2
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
		if active_effect_count >= (28 if low else 72):
			break

		var angle = TAU * i / total

		var color = city.Palette[i % 8]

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


func _process(delta):
	if city == null or not is_instance_valid(city):
		return

	elapsed += delta

	for w in walkers:
		w.distance += w.speed * delta
		var p = w.node
		p.position = walk_point(w.distance)
		var dir = walk_point(w.distance + 0.8) - p.position
		p.rotation.y = lerp_angle(p.rotation.y, atan2(-dir.x, -dir.z), 1.0 - exp(-8.0 * delta))

	for bird in birds:
		var angle = elapsed * 0.11 + bird.phase
		bird.node.position = Vector3(sin(angle) * bird.radius, 13.0 + sin(elapsed * 0.5 + bird.phase), cos(angle) * bird.radius)
		bird.node.rotation.y = angle + PI * 0.5
		var flap = sin(elapsed * 7.0 + bird.phase) * 0.6
		bird.wings[0].rotation.z = -flap
		bird.wings[1].rotation.z = flap

	update_effects(delta)
