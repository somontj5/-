extends Node3D

signal roll_completed(player_id, value)
signal pose_available(pose, final_pose)

const SETTINGS_PATH = "user://party_settings.cfg"

const BENCHES = [
	Vector3(-15.2, 0.25, -6.5),
	Vector3(15.2, 0.25, -6.5),
	Vector3(-15.2, 0.25, 6.5),
	Vector3(15.2, 0.25, 6.5)
]

const BENCH_ANGLES = [
	-PI * 0.5,
	PI * 0.5,
	-PI * 0.5,
	PI * 0.5
]

const SOUND_NAMES = [
	"click",
	"dice",
	"coin",
	"spend",
	"step",
	"jump",
	"build",
	"firework",
	"win"
]

const DIRECTIONS = [
	Vector3.UP,
	Vector3.BACK,
	Vector3.RIGHT,
	Vector3.LEFT,
	Vector3.FORWARD,
	Vector3.DOWN
]

var city
var body: RigidBody3D

var rolling = false
var remote_rolling = false
var thrower = 0
var roll_time = 0.0
var still_time = 0.0
var network_timer = 0.0
var retries = 0
var impact_timer = 0.0
var step_timer = 0.0
var last_step_position = Vector3.ZERO

var sounds = {}
var audio_pool = []
var next_audio = 0

var sound_enabled = true
var volume = 0.72
var sensitivity = 1.0
var camera_distance = 6.7
var vibration = true
var show_fps = false

var sitting = {}
var holding = false
var remote_target = Transform3D.IDENTITY
var received_pose = false

var obstacles = []


func _ready():
	load_settings()
	load_audio()


func initialize(world):
	city = world

	body = RigidBody3D.new()
	body.name = "PhysicalDice"
	body.mass = 0.42

	body.gravity_scale = 1.45
	body.linear_damp = 0.55
	body.angular_damp = 1.45

	body.continuous_cd = true
	body.can_sleep = true
	body.freeze = true

	body.contact_monitor = true
	body.max_contacts_reported = 6

	var physics_material = PhysicsMaterial.new()
	physics_material.bounce = 0.36
	physics_material.friction = 0.90

	body.physics_material_override = physics_material
	body.collision_layer = 2
	body.collision_mask = 4

	add_child(body)

	var collision = CollisionShape3D.new()

	var shape = BoxShape3D.new()
	shape.size = Vector3.ONE * 1.364

	collision.shape = shape
	body.add_child(collision)

	body.position = Vector3(0, 0.91, 0)

	body.body_entered.connect(on_impact)

	add_wall(Vector3(0, 0.12, 0), Vector3(26, 0.2, 26))

	add_wall(Vector3(12.5, 2, 0), Vector3(0.4, 4, 25))
	add_wall(Vector3(-12.5, 2, 0), Vector3(0.4, 4, 25))

	add_wall(Vector3(0, 2, 12.5), Vector3(25, 4, 0.4))
	add_wall(Vector3(0, 2, -12.5), Vector3(25, 4, 0.4))

	prepare_obstacles()
	sync_die(body.global_transform)


func add_wall(pos, size):
	var wall = StaticBody3D.new()

	wall.collision_layer = 4
	wall.collision_mask = 2
	wall.position = pos

	var shape = BoxShape3D.new()
	shape.size = size

	var collider = CollisionShape3D.new()
	collider.shape = shape

	wall.add_child(collider)
	add_child(wall)


func prepare_obstacles():
	# x, радиус, z: деревья и фонари по углам.
	for x in [-14.8, 14.8]:
		for z in [-14.8, 14.8]:
			obstacles.append(Vector3(x, 0.9, z))

	for x in [-10.8, 10.8]:
		for z in [-10.8, 10.8]:
			obstacles.append(Vector3(x, 0.45, z))


func allowed_position(pos):
	if abs(pos.x) > 17.0 or abs(pos.z) > 17.0:
		return false

	for obstacle in obstacles:
		var dx = pos.x - obstacle.x
		var dz = pos.z - obstacle.z

		if dx * dx + dz * dz < obstacle.y * obstacle.y:
			return false

	return true


func move_character(previous, target):
	var result = previous

	var test_x = Vector3(target.x, previous.y, previous.z)

	if allowed_position(test_x):
		result.x = target.x

	var test_z = Vector3(result.x, previous.y, target.z)

	if allowed_position(test_z):
		result.z = target.z

	return result


func nearest_bench(pos):
	var best = -1
	var distance = 2.15

	for i in range(BENCHES.size()):
		var d = pos.distance_to(BENCHES[i])

		if d < distance:
			distance = d
			best = i

	return best


func set_sitting(id, index):
	if city == null or not city.avatars.has(id):
		return

	var avatar = city.avatars[id]

	if index < 0:
		sitting.erase(id)
		avatar.sitting = false
		avatar.position.y = 0.25
		return

	if index >= BENCHES.size():
		return

	sitting[id] = index
	avatar.sitting = true
	avatar.position = BENCHES[index] + Vector3.UP * 0.2
	avatar.rotation.y = BENCH_ANGLES[index]


func update_sitting():
	if city == null:
		return

	for id in sitting:
		if not city.avatars.has(id):
			continue

		var index = sitting[id]
		var avatar = city.avatars[id]

		avatar.position = BENCHES[index] + Vector3.UP * 0.2
		avatar.rotation.y = BENCH_ANGLES[index]


func pick_building(camera, screen_position):
	if city == null:
		return -1

	var origin = camera.project_ray_origin(screen_position)
	var direction = camera.project_ray_normal(screen_position)

	var nearest_distance = 100000.0
	var selected = -1

	for i in city.lots:
		var model = city.lots[i]

		if not is_instance_valid(model):
			continue

		var center = model.global_position
		var height = city.heights.get(i, 5.0)

		var bounds = AABB(
			center + Vector3(-2.2, 0, -2.2),
			Vector3(4.4, height + 1.25, 4.4)
		)

		var hit = bounds.intersects_ray(origin, direction)

		if hit != null:
			var distance = origin.distance_to(hit)

			if distance < nearest_distance:
				nearest_distance = distance
				selected = i

	return selected


func start_roll(id, power, angle):
	if rolling or body == null:
		return false

	rolling = true
	remote_rolling = false
	holding = false

	thrower = id
	retries = 0

	launch(power, angle)

	return true


func launch(power, angle):
	power = clampf(power, 0.15, 1.0)
	angle = clampf(angle, -PI, PI)

	roll_time = 0.0
	still_time = 0.0
	network_timer = 0.0

	body.freeze = true

	var direction = Vector3(
		sin(angle),
		0.0,
		-cos(angle)
	)

	var origin = Vector3.ZERO

	if city.avatars.has(thrower):
		origin = city.avatars[thrower].position

	origin.x = clampf(origin.x, -9.0, 9.0)
	origin.z = clampf(origin.z, -9.0, 9.0)
	origin.y = 2.7

	body.position = origin

	body.rotation = Vector3(
		randf_range(-PI, PI),
		randf_range(-PI, PI),
		randf_range(-PI, PI)
	)

	body.freeze = false
	body.sleeping = false

	body.linear_velocity = (
		direction * (3.0 + power * 5.0)
		+ Vector3.UP * (3.2 + power * 3.0)
	)

	body.angular_velocity = Vector3(
		randf_range(8.0, 15.0),
		randf_range(-10.0, 10.0),
		randf_range(8.0, 17.0)
	)

	play("dice", 0.62)

	if vibration and OS.has_feature("mobile"):
		Input.vibrate_handheld(32)


func on_impact(_other):
	if not rolling or impact_timer > 0.0:
		return

	impact_timer = 0.17

	var strength = body.linear_velocity.length()

	play("click", clampf(strength / 10.0, 0.12, 0.66))


func top_face():
	var basis = body.global_transform.basis.orthonormalized()

	var best = -1.0
	var value = 1

	for i in range(DIRECTIONS.size()):
		var world_direction = basis * DIRECTIONS[i]
		var score = world_direction.dot(Vector3.UP)

		if score > best:
			best = score
			value = i + 1

	return {"value": value, "score": best}


func settle():
	var result = top_face()

	if result.score < 0.91 and retries < 2:
		retries += 1
		launch(0.32, randf_range(-PI, PI))
		return

	body.linear_velocity = Vector3.ZERO
	body.angular_velocity = Vector3.ZERO
	body.freeze = true

	var basis = body.global_transform.basis.orthonormalized()
	var current_up = basis * DIRECTIONS[result.value - 1]

	var correction = Quaternion(current_up.normalized(), Vector3.UP)

	var settled_basis = Basis(correction) * basis
	var final_position = body.global_position

	final_position.x = clampf(final_position.x, -11.5, 11.5)
	final_position.z = clampf(final_position.z, -11.5, 11.5)

	final_position.y = 0.91

	body.global_transform = Transform3D(
		settled_basis.orthonormalized(),
		final_position
	)

	sync_die(body.global_transform)

	rolling = false
	pose_available.emit(body.global_transform, true)

	roll_completed.emit(thrower, result.value)


func sync_die(pose):
	if city == null or not is_instance_valid(city.die):
		return

	var scaled_basis = pose.basis.orthonormalized().scaled(
		Vector3.ONE * 0.62
	)

	city.die.global_transform = Transform3D(
		scaled_basis,
		pose.origin
	)


func remote_start():
	remote_rolling = true
	received_pose = false
	holding = false
	play("dice", 0.64)


func remote_pose(pose, final_pose):
	if not final_pose and not remote_rolling:
		return

	remote_target = pose
	received_pose = true

	if final_pose:
		remote_rolling = false
		received_pose = false
		body.global_transform = pose
		sync_die(pose)


func load_audio():
	for sound_name in SOUND_NAMES:
		var path = "res://sounds/" + sound_name + ".wav"

		if ResourceLoader.exists(path):
			sounds[sound_name] = load(path)

	for i in range(8):
		var player = AudioStreamPlayer.new()
		add_child(player)
		audio_pool.append(player)


func play(sound_name, strength = 1.0):
	if not sound_enabled or volume <= 0.001:
		return

	if not sounds.has(sound_name) or audio_pool.is_empty():
		return

	var player = audio_pool[next_audio]
	next_audio = (next_audio + 1) % audio_pool.size()

	player.stop()
	player.stream = sounds[sound_name]

	player.volume_db = linear_to_db(
		clampf(volume * strength, 0.001, 1.0)
	)

	player.pitch_scale = randf_range(0.95, 1.05)
	player.play()


func footsteps(avatar, delta):
	step_timer = maxf(0.0, step_timer - delta)

	var delta_pos = avatar.position - last_step_position
	last_step_position = avatar.position

	delta_pos.y = 0.0

	if avatar.position.y > 0.31:
		return

	if delta_pos.length() > 0.015 and step_timer <= 0.0:
		step_timer = 0.30
		play("step", 0.48)


func load_settings():
	var cfg = ConfigFile.new()

	if cfg.load(SETTINGS_PATH) != OK:
		return

	sound_enabled = bool(cfg.get_value("sound", "enabled", true))

	volume = clampf(
		float(cfg.get_value("sound", "volume", 0.72)),
		0.0,
		1.0
	)

	sensitivity = clampf(
		float(cfg.get_value("camera", "sensitivity", 1.0)),
		0.3,
		2.5
	)

	camera_distance = clampf(
		float(cfg.get_value("camera", "distance", 6.7)),
		3.5,
		12.0
	)

	vibration = bool(cfg.get_value("device", "vibration", true))
	show_fps = bool(cfg.get_value("device", "fps", false))


func save_settings():
	var cfg = ConfigFile.new()

	cfg.set_value("sound", "enabled", sound_enabled)
	cfg.set_value("sound", "volume", volume)
	cfg.set_value("camera", "sensitivity", sensitivity)
	cfg.set_value("camera", "distance", camera_distance)
	cfg.set_value("device", "vibration", vibration)
	cfg.set_value("device", "fps", show_fps)

	return cfg.save(SETTINGS_PATH)


func _physics_process(delta):
	impact_timer = maxf(0.0, impact_timer - delta)

	if not rolling or body == null:
		return

	roll_time += delta
	network_timer += delta

	sync_die(body.global_transform)

	if network_timer >= 0.055:
		network_timer = 0.0
		pose_available.emit(body.global_transform, false)

	var low_speed = (
		body.linear_velocity.length() < 0.15
		and body.angular_velocity.length() < 0.20
	)

	if low_speed or body.sleeping:
		still_time += delta
	else:
		still_time = 0.0

	if body.position.y < -2.0:
		if retries < 2:
			retries += 1
			launch(0.40, 0.0)
		else:
			settle()

		return

	if (roll_time > 0.55 and still_time > 0.34) or roll_time > 5.5:
		settle()


func _process(delta):
	if remote_rolling and received_pose and city != null:
		var current = city.die.global_transform

		current.basis = current.basis.orthonormalized()

		var interpolated = current.interpolate_with(
			remote_target,
			minf(1.0, delta * 20.0)
		)

		sync_die(interpolated)

	update_sitting()
