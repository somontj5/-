from pathlib import Path
import math
import random
import re
import struct
import textwrap
import wave

ROOT = Path("project")
SOUNDS = ROOT / "sounds"
SOUNDS.mkdir(parents=True, exist_ok=True)


def read(name):
    path = ROOT / name
    if not path.is_file():
        raise FileNotFoundError(f"Missing generated file: {path}")
    return path.read_text(encoding="utf-8")


def write(name, source):
    path = ROOT / name
    path.write_text(source.rstrip() + "\n", encoding="utf-8")
    print("Updated:", path)


def block(source):
    return textwrap.dedent(source).strip("\n") + "\n"


def patch(source, old, new, description):
    if old not in source:
        raise RuntimeError(
            f"Cannot apply Party & Physics update: {description}"
        )
    return source.replace(old, new, 1)


def function(source, name, replacement):
    pattern = (
        rf"(?ms)^func {re.escape(name)}\([^\n]*\).*?\n"
        rf".*?(?=^func |^@rpc|\Z)"
    )

    source, count = re.subn(
        pattern,
        lambda _: block(replacement) + "\n",
        source,
        count=1,
    )

    if count != 1:
        raise RuntimeError(f"Missing function: {name}")

    return source


print("Generating Party & Physics 0.5")

main = read("Main.gd")
economy = read("Economy.gd")
network = read("Network.gd")
project = read("project.godot")
presets = read("export_presets.cfg")

if "LivingCityScript" not in main:
    raise RuntimeError("Apply living_city.py before party_physics.py")

if "PartyPhysicsScript" in main:
    raise RuntimeError("Party & Physics already applied")

project = re.sub(
    r'(?m)^config/version=.*$',
    'config/version="0.5.0"',
    project,
)

presets = re.sub(
    r"(?m)^version/code=.*$",
    "version/code=5",
    presets,
)

presets = re.sub(
    r'(?m)^version/name=.*$',
    'version/name="0.5.0"',
    presets,
)

write("project.godot", project)
write("export_presets.cfg", presets)

# ----------------------------------------------------------
# Original procedural sound effects
# ----------------------------------------------------------

RATE = 22050
rng = random.Random(57031)


def save_sound(name, duration, generator):
    samples = []

    for i in range(int(RATE * duration)):
        t = i / RATE

        value = generator(t)

        fade_in = min(1.0, t * 280.0)
        fade_out = min(1.0, (duration - t) * 70.0)

        value *= fade_in * fade_out
        value = max(-0.96, min(0.96, value))

        samples.append(int(value * 32767))

    path = SOUNDS / (name + ".wav")

    with wave.open(str(path), "wb") as stream:
        stream.setnchannels(1)
        stream.setsampwidth(2)
        stream.setframerate(RATE)

        stream.writeframes(
            struct.pack("<" + "h" * len(samples), *samples)
        )

    print("Generated sound:", path)


def tone(freq, t):
    return math.sin(math.tau * freq * t)


def noise():
    return rng.uniform(-1.0, 1.0)


def impact(t, frequency=160.0, decay=28.0):
    return (
        tone(frequency, t) * 0.55
        + tone(frequency * 1.83, t) * 0.19
        + noise() * 0.26
    ) * math.exp(-decay * t)


def repeated(t, starts, frequency):
    result = 0.0

    for index, start in enumerate(starts):
        dt = t - start

        if dt >= 0:
            result += impact(
                dt,
                frequency + index * 29,
                32.0 + index * 3.0,
            ) * (1.0 - index * 0.10)

    return result


save_sound(
    "click",
    0.11,
    lambda t: impact(t, 520, 48) * 0.64,
)

save_sound(
    "dice",
    0.78,
    lambda t: repeated(
        t,
        [0.0, 0.13, 0.25, 0.34, 0.415, 0.48, 0.535],
        195,
    ) * 0.77,
)

save_sound(
    "coin",
    0.48,
    lambda t: (
        tone(1480, t) * 0.34
        + tone(2350, t) * 0.20
        + tone(3240, t) * 0.10
    ) * math.exp(-10.0 * t),
)

save_sound(
    "spend",
    0.17,
    lambda t: impact(t, 245, 24) * 0.68,
)

save_sound(
    "step",
    0.12,
    lambda t: (
        noise() * 0.25 + tone(104, t) * 0.20
    ) * math.exp(-34.0 * t),
)

save_sound(
    "jump",
    0.31,
    lambda t: (
        math.sin(math.tau * (170.0 * t + 590.0 * t * t))
        * math.exp(-8.5 * t)
        * 0.44
    ),
)

save_sound(
    "build",
    0.78,
    lambda t: repeated(
        t,
        [0.0, 0.19, 0.37, 0.51],
        131,
    ) * 0.72,
)

save_sound(
    "firework",
    1.1,
    lambda t: (
        noise() * 0.55 * math.exp(-4.9 * t)
        + tone(86, t) * 0.30 * math.exp(-9.0 * t)
    ),
)

save_sound(
    "win",
    1.2,
    lambda t: repeated(
        t,
        [0.0, 0.17, 0.34, 0.58, 0.80],
        486,
    ) * 0.62,
)

# ----------------------------------------------------------
# Economy: the physical die supplies the normal roll value.
# ----------------------------------------------------------

economy = patch(
    economy,
    "func roll(id):\n"
    "\tvar p = s.people[id]\n"
    "\tvar amount = randi_range(1, 6)",
    "func roll(id, physical_value = 0):\n"
    "\tvar p = s.people[id]\n"
    "\tvar amount = int(physical_value)\n\n"
    "\tif amount < 1 or amount > 6:\n"
    "\t\treturn",
    "physical roll result",
)

economy = patch(
    economy,
    '''\t\t"roll":
			if s.phase == "roll":
				roll(id)''',
    '''\t\t"roll":
			return''',
    "disable direct random board roll",
)

write("Economy.gd", economy)

# ----------------------------------------------------------
# Network: relay requests, not client-provided dice results.
# ----------------------------------------------------------

network = patch(
    network,
    "signal emotion_received(id, kind)",
    """signal emotion_received(id, kind)
signal die_transform_received(transform_data, is_final)
signal die_started
signal sitting_received(id, bench_index)

var last_sit_times = {}""",
    "physics network signals",
)

network = patch(
    network,
    'for key in ["lot", "price"]:',
    'for key in ["lot", "price", "power", "angle", "bench"]:',
    "allow bounded direction and strength parameters",
)

network += block(r'''


func broadcast_die_start():
	if multiplayer.is_server() and started:
		remote_die_start.rpc()


@rpc("authority", "call_remote", "reliable")
func remote_die_start():
	die_started.emit()


func broadcast_die_pose(pose, final_pose = false):
	if not multiplayer.is_server() or not started:
		return

	if final_pose:
		final_die_pose.rpc(pose)
	else:
		current_die_pose.rpc(pose)


@rpc("authority", "call_remote", "unreliable_ordered")
func current_die_pose(pose: Transform3D):
	if pose.is_finite():
		die_transform_received.emit(pose, false)


@rpc("authority", "call_remote", "reliable")
func final_die_pose(pose: Transform3D):
	if pose.is_finite():
		die_transform_received.emit(pose, true)


func send_sitting(bench_index):
	if not started:
		return

	if multiplayer.is_server():
		relay_sitting.rpc(1, bench_index)
	else:
		request_sitting.rpc_id(1, bench_index)


@rpc("any_peer", "call_remote", "reliable")
func request_sitting(bench_index: int):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	if bench_index < -1 or bench_index > 3:
		return

	var now = Time.get_ticks_msec()

	if now - last_sit_times.get(id, -1000) < 150:
		return

	last_sit_times[id] = now

	sitting_received.emit(id, bench_index)
	relay_sitting.rpc(id, bench_index)


@rpc("authority", "call_remote", "reliable")
func relay_sitting(id: int, bench_index: int):
	if id != multiplayer.get_unique_id():
		sitting_received.emit(id, bench_index)
''')

write("Network.gd", network)

# ----------------------------------------------------------
# Physics, sound effects, interaction, settings.
# ----------------------------------------------------------

physics = block(r'''
extends Node3D

signal roll_completed(player_id, value)
signal pose_available(pose, final_pose)

const SETTINGS_PATH = "user://party_settings.cfg"

const BENCHES = [
	Vector3(-6, 0.25, -9),
	Vector3(6, 0.25, -9),
	Vector3(-7, 0.25, 8),
	Vector3(7, 0.25, 8)
]

const BENCH_ANGLES = [
	PI * 0.5,
	-PI * 0.5,
	0.0,
	0.0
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

	add_wall(Vector3(0, 0.58, -8), Vector3(5, 0.84, 5))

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
	for x in [-15.0, 15.0]:
		for z in [-15.0, -6.0, 6.0, 15.0]:
			obstacles.append(Vector3(x, 0.73, z))

	for x in [-9.0, 9.0]:
		for z in [-15.0, 15.0]:
			obstacles.append(Vector3(x, 0.73, z))

	for x in [-14.0, 14.0]:
		for z in [-10.0, 10.0]:
			obstacles.append(Vector3(x, 0.72, z))

	if not city.low:
		for x in [-5.0, 5.0]:
			for z in [-15.0, 15.0]:
				obstacles.append(Vector3(x, 0.72, z))

	for x in [-10.0, 10.0]:
		for z in [-10.0, 10.0]:
			obstacles.append(Vector3(x, 0.55, z))


func allowed_position(pos):
	if abs(pos.x) > 17.0 or abs(pos.z) > 17.0:
		return false

	if abs(pos.x) < 2.95 and abs(pos.z + 8.0) < 2.95:
		return false

	for x in [-9.0, 9.0]:
		if abs(pos.x - x) < 1.55 and abs(pos.z - 3.0) < 1.15:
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
		avatar.scale = Vector3.ONE
		avatar.position.y = 0.25
		return

	if index >= BENCHES.size():
		return

	sitting[id] = index

	avatar.position = BENCHES[index] + Vector3.UP * 0.46
	avatar.rotation.y = BENCH_ANGLES[index]
	avatar.scale = Vector3(1.0, 0.83, 1.0)


func update_sitting():
	if city == null:
		return

	for id in sitting:
		if not city.avatars.has(id):
			continue

		var index = sitting[id]
		var avatar = city.avatars[id]

		avatar.position = BENCHES[index] + Vector3.UP * 0.46
		avatar.rotation.y = BENCH_ANGLES[index]

		for part_index in [5, 6, 8, 9]:
			if avatar.get_child_count() > part_index:
				var part = avatar.get_child(part_index)
				part.rotation.x = -1.05
				part.position.z = -0.22


func pick_building(camera, screen_position):
	if city == null:
		return -1

	var origin = camera.project_ray_origin(screen_position)
	var direction = camera.project_ray_normal(screen_position)

	var nearest_distance = 100000.0
	var selected = -1

	var heights = [2.8, 5.0, 7.8, 11.5, 16.0, 23.0]

	for i in city.lots:
		var model = city.lots[i]

		if not is_instance_valid(model):
			continue

		var center = model.global_position
		var height = heights[city.levels.get(i, 0)]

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

	if abs(origin.x) < 3.5 and abs(origin.z + 8.0) < 3.5:
		origin.z = -3.0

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

	if abs(final_position.x) < 3.25 and abs(final_position.z + 8.0) < 3.25:
		final_position.z = -4.4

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
''')

write("PartyPhysics.gd", physics)

# ----------------------------------------------------------
# Main controller integration
# ----------------------------------------------------------

main = patch(
    main,
    'const LivingCityScript = preload("res://LivingCity.gd")',
    '''const LivingCityScript = preload("res://LivingCity.gd")
const PartyPhysicsScript = preload("res://PartyPhysics.gd")''',
    "physics module preload",
)

main = patch(
    main,
    "var preview_living",
    """var party
var settings_panel
var settings_button
var interaction_button
var fps_label
var volume_slider
var sensitivity_slider
var distance_slider
var sound_checkbox
var vibration_checkbox
var fps_checkbox

var touch_starts = {}
var die_start_position = Vector2.ZERO
var die_drag_position = Vector2.ZERO
var local_roll_pending = false
var active_bench = -1
var last_fps_update = 0.0
var preview_living""",
    "new controller fields",
)

main = patch(
    main,
    "\tadd_child(net)\n",
    """\tadd_child(net)

	party = PartyPhysicsScript.new()
	add_child(party)

	party.roll_completed.connect(physical_roll_finished)
	party.pose_available.connect(physical_pose)

	net.die_transform_received.connect(receive_die_pose)
	net.die_started.connect(remote_throw_started)
	net.sitting_received.connect(receive_sitting)
""",
    "initialize physics and audio",
)

main = patch(
    main,
    "\tmake_emotions_panel()\n",
    """\tmake_emotions_panel()
	make_party_interface()
""",
    "settings interface",
)

main = patch(
    main,
    "\tliving.setup(city, false)\n",
    """\tliving.setup(city, false)
	party.initialize(city)
	settings_button.show()
""",
    "initialize physical world",
)

main = patch(
    main,
    "\tb.pressed.connect(callback)\n\tparent.add_child(b)",
    """\tb.pressed.connect(callback)
	b.pressed.connect(button_sound)
	parent.add_child(b)""",
    "button sounds",
)

main = main.replace(
    "LIVING CITY 0.4",
    "PARTY & PHYSICS 0.5",
)

main = main.replace(
    "\t\tcity.throw_die(state.dice)\n",
    "\t\tlocal_roll_pending = false\n",
)

main = main.replace(
    'if OS.has_feature("mobile"):',
    'if party.vibration and OS.has_feature("mobile"):',
)

main = main.replace(
    "event.relative.x * 0.006",
    "event.relative.x * 0.006 * party.sensitivity",
)

main = main.replace(
    "event.relative.y * 0.004",
    "event.relative.y * 0.004 * party.sensitivity",
)

main = main.replace(
    "sin(pitch) * 6.7",
    "sin(pitch) * party.camera_distance",
)

main = main.replace(
    "cos(pitch) * 6.7",
    "cos(pitch) * party.camera_distance",
)

main = patch(
    main,
    "\t\tavatar.position = next\n",
    """\t\tavatar.position = party.move_character(
			avatar.position,
			next
		)
""",
    "world obstacle collision",
)

main = patch(
    main,
    "\t\tjump_velocity = 7.4\n",
    """\t\tif party.sitting.has(self_id):
			stand_up()
			return

		jump_velocity = 7.4
		party.play("jump", 0.8)
""",
    "jump effects",
)

main = patch(
    main,
    "\tanimation_lock = maxf(0.0, animation_lock - delta)\n",
    """\tanimation_lock = maxf(0.0, animation_lock - delta)
	party_update(delta)
""",
    "physics interface update",
)

main = patch(
    main,
    """\tvar direction = Vector3(axis.x, 0, axis.y)""",
    """\tif settings_panel.visible:
		axis = Vector2.ZERO

	if party.sitting.has(self_id):
		axis = Vector2.ZERO

	var direction = Vector3(axis.x, 0, axis.y)""",
    "disable movement while sitting",
)

main = patch(
    main,
    """\tif not old.is_empty():
		living_notifications(old, state)""",
    """\tif not old.is_empty():
		living_notifications(old, state)
		party_notifications(old, state)""",
    "game sound notifications",
)

main = patch(
    main,
    """\tif event_panel != null:
		event_panel.position = Vector2(""",
    """\tif settings_button != null:
		settings_button.position = Vector2(
			size.x - 156.0 - margin,
			14.0
		)

	if settings_panel != null:
		settings_panel.position = Vector2(
			(size.x - 580.0) * 0.5,
			(size.y - 535.0) * 0.5
		)

	if interaction_button != null:
		interaction_button.position = Vector2(
			size.x - 150.0 - margin,
			size.y - 305.0
		)

	if fps_label != null:
		fps_label.position = Vector2(
			size.x - 148.0 - margin,
			76.0
		)

	if event_panel != null:
		event_panel.position = Vector2(""",
    "settings responsive layout",
)

main = function(
    main,
    "server_action",
    r'''
func server_action(id, cmd, data):
	if not local and not multiplayer.is_server():
		return

	if eco.s.is_empty():
		return

	if party.rolling:
		return

	if cmd == "roll":
		if eco.s.phase != "roll":
			return

		if eco.active() != id or not eco.s.trade.is_empty():
			return

		if not eco.s.people.has(id):
			return

		if not eco.s.people[id].alive:
			return

		var power = clampf(
			float(int(data.get("power", 65))) / 100.0,
			0.15,
			1.0
		)

		var angle = clampf(
			float(int(data.get("angle", 0))) / 1000.0,
			-PI,
			PI
		)

		if party.start_roll(id, power, angle):
			local_roll_pending = true
			message.text = "Кубик в воздухе!"

			if not local:
				net.broadcast_die_start()

		return

	eco.action(id, cmd, data)

	if local:
		apply_state(eco.s.duplicate(true))
	else:
		net.publish(eco.s)
''',
)

main = function(
    main,
    "can_roll",
    r'''
func can_roll():
	if not playing or state.is_empty():
		return false

	if party.rolling or party.remote_rolling:
		return false

	if local_roll_pending:
		return false

	return (
		state.phase == "roll"
		and state.order[state.turn] == self_id
		and state.trade.is_empty()
		and animation_lock <= 0.0
	)
''',
)

main = function(
    main,
    "send",
    r'''
func send(cmd, data = {}):
	if animation_lock > 0.0:
		return

	if party.rolling or party.remote_rolling:
		return

	if cmd == "roll":
		if not can_roll():
			return

		if data.is_empty():
			data = {
				"power": 65,
				"angle": int(wrapf(-yaw, -PI, PI) * 1000.0)
			}

		local_roll_pending = true

	if local:
		server_action(self_id, cmd, data)
	else:
		net.request(cmd, data)
''',
)

main = function(
    main,
    "_input",
    r'''
func _input(event):
	if not playing:
		return

	if event is InputEventScreenDrag:
		if event.index == die_finger:
			die_drag_position = event.position

	if event is InputEventScreenTouch and not event.pressed:
		if event.index == finger:
			finger = -1
			joystick = Vector2.ZERO

			if stick_base != null:
				stick_base.hide()
				stick_knob.hide()

		if event.index == camera_finger:
			camera_finger = -1

		if event.index == die_finger and holding_die:
			holding_die = false
			die_finger = -1

			var difference = event.position - die_start_position

			var strength = clampf(
				difference.length() / 380.0,
				0.25,
				1.0
			)

			var angle = -yaw

			if difference.length() > 24.0:
				angle += atan2(difference.x, -difference.y)

			angle = wrapf(angle, -PI, PI)

			if can_roll():
				send("roll", {
					"power": int(strength * 100.0),
					"angle": int(angle * 1000.0)
				})

		if touch_starts.has(event.index):
			var start = touch_starts[event.index]
			touch_starts.erase(event.index)

			var distance = start.pos.distance_to(event.position)
			var duration = Time.get_ticks_msec() - start.time

			if distance < 15.0 and duration < 340:
				if not catalog.visible and not stats.visible:
					if not emotions_panel.visible and not settings_panel.visible:
						if not start.die:
							open_building_at(event.position)
''',
)

main = patch(
    main,
    """\t\tif event.pressed:
			var die_screen = cam.unproject_position(city.die.global_position)""",
    """\t\tif event.pressed:
			if settings_panel.visible:
				return

			var die_screen = cam.unproject_position(city.die.global_position)

			var on_die = (
				can_roll()
				and not cam.is_position_behind(city.die.global_position)
				and event.position.distance_to(die_screen) < 95.0
			)

			touch_starts[event.index] = {
				"pos": event.position,
				"time": Time.get_ticks_msec(),
				"die": on_die
			}""",
    "track building selection and die gestures",
)

main = patch(
    main,
    """\t\t\t\tholding_die = true
				die_finger = event.index""",
    """\t\t\t\tholding_die = true
				die_finger = event.index
				die_start_position = event.position
				die_drag_position = event.position""",
    "physical swipe origin",
)

main = patch(
    main,
    """\tif event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):""",
    """\tif event is InputEventMouseButton:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not settings_panel.visible:
				open_building_at(event.position)

	if event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):""",
    "mouse building selection",
)

main += block(r'''


func physical_roll_finished(id, value):
	local_roll_pending = false

	if eco.s.is_empty() or eco.s.phase != "roll":
		return

	if eco.active() != id:
		return

	if not eco.s.people.has(id):
		return

	if not eco.s.people[id].alive:
		return

	eco.roll(id, value)

	if local:
		apply_state(eco.s.duplicate(true))
	else:
		net.publish(eco.s)


func physical_pose(pose, final_pose):
	if not local and multiplayer.is_server():
		net.broadcast_die_pose(pose, final_pose)


func remote_throw_started():
	if party == null or not playing:
		return

	holding_die = false
	die_finger = -1
	local_roll_pending = true

	party.remote_start()
	message.text = "Кубик в воздухе!"


func receive_die_pose(pose, final_pose):
	if party == null or party.body == null:
		return

	party.remote_pose(pose, final_pose)

	if final_pose:
		local_roll_pending = false


func open_building_at(screen_position):
	if not playing or city == null:
		return

	if holding_die or party.rolling or party.remote_rolling:
		return

	if catalog.visible or stats.visible or emotions_panel.visible:
		return

	if settings_panel.visible:
		return

	var chosen = party.pick_building(cam, screen_position)

	if chosen < 0:
		return

	selected = chosen
	reset_fingers()

	catalog.show()
	refresh_catalog()

	party.play("click", 0.65)


func button_sound():
	if party != null:
		party.play("click", 0.43)


func make_party_interface():
	settings_button = button(ui, "Настройки", toggle_settings, 143)
	settings_button.hide()

	interaction_button = button(ui, "Сесть", interact_bench, 132)
	interaction_button.hide()

	fps_label = text(ui, "", 18)
	fps_label.hide()

	settings_panel = panel(
		Vector2(350, 90),
		Vector2(580, 535)
	)

	var column = VBoxContainer.new()
	column.add_theme_constant_override("separation", 13)
	settings_panel.add_child(column)

	var title = text(column, "НАСТРОЙКИ ИГРЫ", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	sound_checkbox = CheckBox.new()
	sound_checkbox.text = "Звуковые эффекты"
	sound_checkbox.button_pressed = party.sound_enabled
	column.add_child(sound_checkbox)

	text(column, "Громкость", 19)

	volume_slider = HSlider.new()
	volume_slider.min_value = 0.0
	volume_slider.max_value = 1.0
	volume_slider.step = 0.01
	volume_slider.value = party.volume
	volume_slider.custom_minimum_size.y = 34
	column.add_child(volume_slider)

	text(column, "Чувствительность камеры", 19)

	sensitivity_slider = HSlider.new()
	sensitivity_slider.min_value = 0.3
	sensitivity_slider.max_value = 2.5
	sensitivity_slider.step = 0.05
	sensitivity_slider.value = party.sensitivity
	sensitivity_slider.custom_minimum_size.y = 34
	column.add_child(sensitivity_slider)

	text(column, "Расстояние до персонажа", 19)

	distance_slider = HSlider.new()
	distance_slider.min_value = 3.5
	distance_slider.max_value = 12.0
	distance_slider.step = 0.1
	distance_slider.value = party.camera_distance
	distance_slider.custom_minimum_size.y = 34
	column.add_child(distance_slider)

	vibration_checkbox = CheckBox.new()
	vibration_checkbox.text = "Вибрация"
	vibration_checkbox.button_pressed = party.vibration
	column.add_child(vibration_checkbox)

	fps_checkbox = CheckBox.new()
	fps_checkbox.text = "Показывать FPS"
	fps_checkbox.button_pressed = party.show_fps
	column.add_child(fps_checkbox)

	button(column, "Сохранить и закрыть", apply_settings)

	settings_panel.hide()


func toggle_settings():
	if settings_panel.visible:
		apply_settings()
		return

	catalog.hide()
	stats.hide()
	emotions_panel.hide()

	reset_fingers()
	touch_starts.clear()

	settings_panel.show()


func apply_settings():
	party.volume = volume_slider.value
	party.sensitivity = sensitivity_slider.value
	party.camera_distance = distance_slider.value

	party.sound_enabled = sound_checkbox.button_pressed
	party.vibration = vibration_checkbox.button_pressed
	party.show_fps = fps_checkbox.button_pressed

	var result = party.save_settings()

	settings_panel.hide()

	if result != OK:
		message.text = "Настройки применены, но не сохранены."


func interact_bench():
	if not playing:
		return

	if party.sitting.has(self_id):
		stand_up()
		return

	var avatar = city.avatars[self_id]

	var index = party.nearest_bench(avatar.position)

	if index < 0:
		return

	jump_velocity = 0.0
	party.set_sitting(self_id, index)

	if not local:
		net.send_sitting(index)


func stand_up():
	if not playing:
		return

	party.set_sitting(self_id, -1)

	jump_velocity = 0.0

	if not local:
		net.send_sitting(-1)


func receive_sitting(id, index):
	if party == null or not playing:
		return

	party.set_sitting(id, index)


func party_update(delta):
	if not playing:
		return

	var avatar = city.avatars[self_id]

	party.footsteps(avatar, delta)

	active_bench = party.nearest_bench(avatar.position)

	if party.sitting.has(self_id):
		interaction_button.text = "Встать"
		interaction_button.show()

	elif active_bench >= 0:
		interaction_button.text = "Сесть"
		interaction_button.show()

	else:
		interaction_button.hide()

	if settings_panel.visible:
		interaction_button.hide()

	last_fps_update += delta

	if last_fps_update >= 0.35:
		last_fps_update = 0.0

		fps_label.visible = party.show_fps

		if party.show_fps:
			fps_label.text = str(Engine.get_frames_per_second()) + " FPS"

	if holding_die:
		var distance = die_drag_position.distance_to(die_start_position)

		var percent = int(
			clampf(distance / 380.0, 0.25, 1.0) * 100.0
		)

		message.text = "Сила броска: " + str(percent) + "%"


func party_notifications(old, current):
	if not current.people.has(self_id):
		return

	if old.people.has(self_id):
		var before = old.people[self_id].cash
		var after = current.people[self_id].cash

		if after > before:
			party.play("coin", 0.78)

		elif after < before:
			party.play("spend", 0.62)

	for i in range(current.lots.size()):
		if current.lots[i].level > old.lots[i].level:
			party.play("build", 0.85)

			if current.lots[i].level >= 4:
				party.play("firework", 0.70)

	if current.phase == "finished" and old.phase != "finished":
		party.play("win", 0.90)
''')

write("Main.gd", main)

# ----------------------------------------------------------
# Remove the earlier artificial delay before pawn movement.
# ----------------------------------------------------------

city = read("City.gd")

city = city.replace(
    "\ttween.tween_interval(0.9)\n",
    "\ttween.tween_interval(0.18)\n",
)

write("City.gd", city)

readme = read("README.txt")

readme += """

------------------------------------------------------------
VERSION 0.5 — PARTY & PHYSICS
------------------------------------------------------------

Normal board rolls now use a physical RigidBody3D die.

The authority simulates the die and determines its top face.
Remote clients receive transform updates and a final pose.

Normal roll controls:
- Use the roll button for a standard throw.
- Touch and drag the visible die for a directional throw.
- Release to apply the impulse.

Other additions:
- Tap a building to open its property card.
- Sit on a nearby park bench.
- Original procedural WAV sound effects.
- Adjustable sound volume.
- Adjustable camera sensitivity.
- Adjustable third-person camera distance.
- Optional FPS counter.
- Vibration setting.
- Basic collisions with park decorations.

All participants must use version 0.5 or compatible builds.

The physical simulation uses a bounded play area.
Prison escape rolls still use their separate game rule.

The update preserves the version 0.3 economy save format.
"""

write("README.txt", readme)

checks = {
    "PartyPhysics.gd": [
        "func start_roll(",
        "func settle(",
        "func top_face(",
        "func pick_building(",
        "func save_settings(",
    ],
    "Main.gd": [
        "func physical_roll_finished(",
        "func make_party_interface(",
        "func interact_bench(",
        "party.initialize(city)",
    ],
    "Economy.gd": [
        "func roll(id, physical_value = 0)",
    ],
    "Network.gd": [
        "func broadcast_die_pose(",
        "func send_sitting(",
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

for sound in (
    "click",
    "dice",
    "coin",
    "spend",
    "step",
    "jump",
    "build",
    "firework",
    "win",
):
    path = SOUNDS / (sound + ".wav")

    if not path.exists() or path.stat().st_size < 100:
        raise RuntimeError(f"Sound generation failed: {sound}")

print()
print("Party & Physics 0.5 generation complete.")
print("Physical die module generated.")
print("Interactive buildings enabled.")
print("Bench interaction enabled.")
print("9 original sound effects generated.")
print("Settings module generated.")
print("Ready for Godot import and Android export.")