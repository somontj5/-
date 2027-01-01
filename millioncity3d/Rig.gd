extends Node3D
# Персонаж со скелетными анимациями и плавными переходами между ними.

const Toon = preload("res://Toon.gd")
const NAMES = ["Rogue", "Barbarian", "Mage", "Knight", "Rogue_Hooded"]
const SCALE = 0.82
const LOOPS = ["Idle", "Walking_A", "Running_A", "Jump_Idle", "Sit_Chair_Idle", "Cheer", "2H_Melee_Attack_Spinning"]

var model: Node3D
var anim: AnimationPlayer
var ring: MeshInstance3D
var shade: MeshInstance3D
var current := ""
var speed := 0.0
var previous := Vector3.ZERO
var emote_kind := ""
var emote_left := 0.0
var emote_time := 0.0
var land_left := 0.0
var airborne := false
var sitting := false

func setup(index: int, color = null, lined := true) -> void:
	model = load("res://models/chars/%s.glb" % NAMES[index % NAMES.size()]).instantiate()
	add_child(model)
	model.rotation.y = PI
	model.scale = Vector3.ONE * SCALE
	Toon.toonify(model, lined)
	# Прячем оружие и щиты: это мирные предприниматели.
	for slot in model.find_children("*", "BoneAttachment3D", true, false):
		var n := String(slot.name).to_lower()
		var keep := n.ends_with("_hat") or n.ends_with("_helmet") or n.ends_with("_cape")
		slot.visible = keep
		if n.ends_with("_cape") and color != null:
			for mi in slot.find_children("*", "MeshInstance3D", true, false) + ([slot] if slot is MeshInstance3D else []):
				mi.material_override = Toon.mat(color, true)
	anim = model.find_children("*", "AnimationPlayer", true, false)[0]
	for n in LOOPS:
		if anim.has_animation(n):
			anim.get_animation(n).loop_mode = Animation.LOOP_LINEAR
	if color != null:
		var t := TorusMesh.new()
		t.inner_radius = 0.62
		t.outer_radius = 0.82
		ring = Toon.add(self, t, Vector3(0, 0.04, 0), color)
		ring.scale.y = 0.25
	shade = Toon.blob(self, 0.9, 0.0)
	previous = position
	play("Idle", 0.0)
	anim.advance(randf())

func play(n: String, blend := 0.2, rate := 1.0) -> void:
	if current != n and anim.has_animation(n):
		current = n
		anim.play(n, blend)
	anim.speed_scale = rate

func emote(kind: String) -> void:
	var lengths := {"wave": 2.4, "dance": 5.0, "happy": 3.0, "spin": 2.2, "bounce": 3.2}
	emote_kind = kind if lengths.has(kind) else ""
	emote_left = lengths.get(kind, 0.0)
	emote_time = 0.0
	current = ""

func _process(delta: float) -> void:
	var movement := position - previous
	previous = position
	movement.y = 0.0
	var measured := minf(movement.length() / maxf(delta, 0.001), 9.0)
	speed = lerpf(speed, measured, 1.0 - exp(-12.0 * delta))

	var in_air := not sitting and position.y > 0.36
	if airborne and not in_air:
		land_left = 0.22
	airborne = in_air
	land_left = maxf(0.0, land_left - delta)

	if emote_left > 0.0:
		emote_left -= delta
		emote_time += delta
		if speed > 1.0 or emote_left <= 0.0:
			emote_left = 0.0
			emote_kind = ""

	var lift := 0.0
	var turn := PI
	var sway := 0.0

	if sitting:
		play("Sit_Chair_Idle", 0.3)
	elif in_air:
		play("Jump_Idle", 0.12)
	elif speed > 3.4:
		play("Running_A", 0.22, clampf(speed / 5.6, 0.75, 1.35))
	elif speed > 0.35:
		play("Walking_A", 0.22, clampf(speed / 2.1, 0.7, 1.6))
	elif emote_left > 0.0:
		match emote_kind:
			"wave":
				play("Spellcast_Raise", 0.2, 0.8)
				sway = sin(emote_time * 10.0) * 0.07
			"happy":
				play("Cheer", 0.2)
			"bounce":
				play("Cheer", 0.2, 1.25)
				lift = absf(sin(emote_time * 6.5)) * 0.55
			"dance":
				play("Cheer", 0.25, 1.4)
				turn = PI + sin(emote_time * 4.0) * 0.9
				sway = sin(emote_time * 8.0) * 0.16
				lift = absf(sin(emote_time * 8.0)) * 0.18
			"spin":
				play("2H_Melee_Attack_Spinning", 0.2)
				turn = PI + emote_time * 7.0
	elif land_left > 0.0:
		play("Jump_Land", 0.08, 1.4)
	else:
		play("Idle", 0.25)

	var k := 1.0 - exp(-14.0 * delta)
	model.position.y = lerpf(model.position.y, lift, k)
	model.rotation.y = turn if emote_kind == "spin" else lerp_angle(model.rotation.y, turn, k)
	model.rotation.z = lerpf(model.rotation.z, sway, k)
	var ground := -maxf(0.0, position.y - 0.25)
	shade.position.y = ground - 0.01
	if ring != null:
		ring.position.y = ground + 0.04
