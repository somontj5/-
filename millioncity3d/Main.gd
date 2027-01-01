extends Node3D

const CityScript = preload("res://City.gd")
const LivingCityScript = preload("res://LivingCity.gd")
const PartyPhysicsScript = preload("res://PartyPhysics.gd")
const ReleaseUI = preload("res://ReleaseUI.gd")
const Economy = preload("res://Economy.gd")
const Network = preload("res://Network.gd")
const Kit = preload("res://UIKit.gd")

const SAVE = "user://millioncity_release_100.save"

var city
var eco
var net
var cam
var ui
var menu
var nickname
var address
var quality
var count_index = 0
var piece_index = 0
var count_buttons = []
var piece_buttons = []
var menu_tabs = []
var menu_pages = []
var root_ui
var context
var round_label
var dice_label
var deal_button
var catalog_window
var stats_box
var event_icon
var lobby
var start_button
var hud
var message
var actions
var catalog
var details
var offer_price = 300
var selected = 1
var stats
var stick_base
var stick_knob
var jump_button

var state = {}
var self_id = 1
var local = false
var playing = false
var overview = false
var yaw = 0.0
var pitch = 0.5
var cam_focus = Vector3.ZERO
var move_velocity = Vector3.ZERO
var remote_moves = {}
var joystick = Vector2.ZERO
var origin = Vector2.ZERO
var finger = -1
var camera_finger = -1
var jump_velocity = 0.0
var send_timer = 0.0
var animation_lock = 0.0
var die_finger = -1
var holding_die = false
var previous_self = 0
var network_started = false
var player_cards
var event_panel
var event_title
var event_text
var event_timer = 0.0
var release_ui
var living
var party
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
var preview_living
var emotions_panel
var emotions_button
var level_notification
var menu_world
var menu_clock = 0.0
var current_screen = Vector2.ZERO
var last_walk = 0.0

func _ready():
	randomize()
	Engine.max_fps = 60
	get_tree().quit_on_go_back = false

	eco = Economy.new()
	net = Network.new()
	add_child(net)

	party = PartyPhysicsScript.new()
	add_child(party)

	party.roll_completed.connect(physical_roll_finished)
	party.pose_available.connect(physical_pose)

	net.die_transform_received.connect(receive_die_pose)
	net.die_started.connect(remote_throw_started)
	net.sitting_received.connect(receive_sitting)

	net.roster_changed.connect(refresh_roster)
	net.snapshot_received.connect(apply_state)
	net.request_received.connect(server_action)
	net.movement.connect(receive_move)
	net.notice.connect(notice)
	net.disconnected.connect(player_left)
	net.emotion_received.connect(receive_emotion)

	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 60
	cam.position = Vector3(0, 35, 40)
	cam.look_at(Vector3.ZERO)

	ui = CanvasLayer.new()
	add_child(ui)

	make_root()
	make_menu()
	make_hud()
	make_catalog()
	make_stats()
	make_stick()
	make_player_cards()
	make_event_panel()
	make_emotions_panel()
	make_party_interface()

	release_ui = ReleaseUI.new()
	add_child(release_ui)
	release_ui.setup(self)
	deal_button.pressed.connect(release_ui.open_deals)
	make_menu_background()
	apply_quality(true)
	update_layout()
	get_viewport().size_changed.connect(update_layout)

func host_game():
	if net.host(nickname.text):
		refresh_roster()

func join_game():
	net.join(address.text.strip_edges(), nickname.text)

func refresh_roster():
	var names = PackedStringArray()

	for id in net.roster:
		names.append(net.roster[id])

	lobby.text = "Игроки: " + ", ".join(names)

	if multiplayer.is_server():
		var ips = PackedStringArray()

		for ip in IP.get_local_addresses():
			if ip.contains(".") and not ip.begins_with("127."):
				if ip.begins_with("192.168.") or ip.begins_with("10.") or ip.begins_with("172."):
					ips.append(ip)

		lobby.text += "\nIP: " + ", ".join(ips)
		start_button.disabled = not net.everyone_ready()

func notice(value):
	if playing:
		message.text = value
	else:
		lobby.text = value
		# На странице «Один телефон» подсказку лобби не видно.
		if menu_pages[0].visible:
			release_ui.notify(value)

func local_start():
	local = true

	var ids = []
	var names = {}

	for i in range(count_index + 2):
		var id = i + 1
		ids.append(id)
		names[id] = "Игрок " + str(id)

	if not nickname.text.strip_edges().is_empty():
		names[1] = nickname.text.strip_edges()

	eco.create(ids, names)

	for id in ids:
		eco.s.people[id].piece = (piece_index + id - 1) % 4

	apply_state(eco.s.duplicate(true))

func network_start():
	if not multiplayer.is_server():
		return

	if not net.everyone_ready():
		notice("Все участники должны подтвердить готовность.")
		return

	network_started = true

	eco.create(net.roster.keys(), net.roster)

	for id in eco.s.order:
		if net.lobby_options.has(id):
			eco.s.people[id].piece = net.lobby_options[id].piece

	net.publish(eco.s)

func save_game():
	if not local or state.is_empty():
		notice("Сохранение доступно в локальной партии.")
		return

	var file = FileAccess.open(SAVE, FileAccess.WRITE)

	if file == null:
		notice("Не удалось сохранить игру.")
		return

	file.store_var(eco.s, false)
	file.close()

	if stats.visible:
		release_ui.notify("Партия сохранена")

func load_game():
	if not FileAccess.file_exists(SAVE):
		return

	var file = FileAccess.open(SAVE, FileAccess.READ)

	if file == null:
		return

	var data = file.get_var(false)
	file.close()

	if typeof(data) != TYPE_DICTIONARY:
		notice("Сохранение повреждено.")
		return

	if data.get("version", 0) != 100:
		notice("Несовместимая версия сохранения.")
		return

	local = true
	eco.s = data
	apply_state(data.duplicate(true))

func initialize():
	if preview_living != null:
		preview_living.queue_free()
		preview_living = null

	if menu_world != null:
		menu_world.queue_free()
		menu_world = null

	city = CityScript.new()
	city.low = not quality.button_pressed
	add_child(city)
	city.generate()

	Engine.max_fps = 60

	apply_quality(city.low)

	for id in state.order:
		var p = state.people[id]
		city.player(id, state.order.find(id), p.piece, p.pos)

	living = LivingCityScript.new()
	add_child(living)
	living.setup(city, false)
	party.initialize(city)
	cam_focus = Vector3.ZERO
	move_velocity = Vector3.ZERO
	remote_moves.clear()

	menu.hide()
	hud.show()
	playing = true
	update_layout()

func apply_state(data):
	var old = state
	state = data

	if not playing:
		initialize()

	if local:
		self_id = state.order[state.turn]

		if state.phase == "auction":
			var a = state.auction
			self_id = a.list[a.index]

		elif not state.deal.is_empty():
			self_id = state.deal.second

		elif not state.debt.is_empty():
			self_id = state.debt.player

		elif not state.trade.is_empty():
			self_id = state.trade.seller
	else:
		self_id = multiplayer.get_unique_id()

	if previous_self != self_id:
		jump_velocity = 0.0
		reset_fingers()
		previous_self = self_id

	if not old.is_empty() and old.roll_id != state.roll_id:
		var mover = state.last_mover

		local_roll_pending = false
		city.move_pawn(
			mover,
			old.people[mover].pos,
			state.dice,
			state.order.find(mover)
		)

		animation_lock = 0.9 + state.dice * 0.26

		if party.vibration and OS.has_feature("mobile"):
			Input.vibrate_handheld(45)

	for i in range(32):
		if i % 4 == 0:
			continue

		var l = state.lots[i]
		var color = state.order.find(l.owner)

		if city.levels.get(i, -1) != l.level or \
				city.owner_colors.get(i, -2) != color or \
				city.mortgaged.get(i, false) != l.mortgage:
			city.build(i, l.level, color, l.mortgage)

	for id in state.order:
		city.avatars[id].visible = state.people[id].alive
		city.pawns[id].visible = state.people[id].alive

	if not old.is_empty():
		if old.get("event_number", 0) != state.get("event_number", 0):
			show_event(state.event_title, state.message)

		if old.get("teleport_id", 0) != state.get("teleport_id", 0):
			teleport_after_roll(state.last_mover, state.dice)

	if not old.is_empty():
		living_notifications(old, state)
		party_notifications(old, state)

	# Законченную партию не предлагаем «продолжить».
	if local and state.phase == "finished" and FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(SAVE)

	update_world_labels()
	refresh_ui()
	update_layout()

	if release_ui != null:
		release_ui.refresh()

func server_action(id, cmd, data):
	if not local and not multiplayer.is_server():
		return

	if eco.s.is_empty():
		return

	if party.rolling:
		return

	if cmd == "roll":
		if not eco.s.deal.is_empty() or not eco.s.debt.is_empty():
			return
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

func player_left(id):
	eco.remove_player(id)
	net.publish(eco.s)

func receive_move(id, pos, angle):
	if city == null or not city.avatars.has(id):
		return

	remote_moves[id] = [pos, angle]

func toggle_overview():
	overview = not overview

func jump():
	if not playing or not city.avatars.has(self_id):
		return

	if city.avatars[self_id].position.y <= 0.26:
		if party.sitting.has(self_id):
			stand_up()
			return

		jump_velocity = 7.4
		party.play("jump", 0.8)

func reset_fingers():
	finger = -1
	camera_finger = -1
	joystick = Vector2.ZERO

	if stick_base != null:
		stick_base.hide()
		stick_knob.hide()

	if holding_die and city != null:
		city.die.position = Vector3(0, 0.94, 0)

	holding_die = false
	die_finger = -1

func return_menu():
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()

	get_tree().reload_current_scene()

func can_roll():
	if not playing or state.is_empty():
		return false

	if party.rolling or party.remote_rolling:
		return false

	if local_roll_pending:
		return false

	if not state.deal.is_empty() or not state.debt.is_empty():
		return false

	return (
		state.phase == "roll"
		and state.order[state.turn] == self_id
		and state.trade.is_empty()
		and animation_lock <= 0.0
	)

func _unhandled_input(event):
	if not playing or catalog.visible or stats.visible or emotions_panel.visible:
		return

	if release_ui != null and release_ui.modal():
		return

	if event is InputEventScreenTouch:
		if event.pressed:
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
			}

			if can_roll() and not cam.is_position_behind(city.die.global_position) and \
					event.position.distance_to(die_screen) < 95.0:
				holding_die = true
				die_finger = event.index
				die_start_position = event.position
				die_drag_position = event.position

			elif event.position.x < get_viewport().get_visible_rect().size.x * 0.47 and finger == -1:
				finger = event.index
				origin = event.position

				stick_base.position = origin - Vector2(85, 85)
				stick_knob.position = origin - Vector2(38, 38)

				stick_base.show()
				stick_knob.show()

			elif camera_finger == -1:
				camera_finger = event.index

		else:
			if event.index == die_finger:
				holding_die = false
				die_finger = -1
				send("roll")

			if event.index == finger:
				finger = -1
				joystick = Vector2.ZERO
				stick_base.hide()
				stick_knob.hide()

			if event.index == camera_finger:
				camera_finger = -1

	if event is InputEventScreenDrag:
		if event.index == finger:
			joystick = ((event.position - origin) / 70.0).limit_length()

			stick_knob.position = origin + joystick * 70.0
			stick_knob.position -= Vector2(38, 38)

		elif event.index == camera_finger:
			yaw -= event.relative.x * 0.006 * party.sensitivity
			pitch = clampf(pitch + event.relative.y * 0.004 * party.sensitivity, 0.1, 1.2)

	if event is InputEventMouseButton and event.device != InputEvent.DEVICE_ID_EMULATION:
		if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
			if not settings_panel.visible:
				open_building_at(event.position)

	if event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			yaw -= event.relative.x * 0.006 * party.sensitivity
			pitch = clampf(pitch + event.relative.y * 0.004 * party.sensitivity, 0.1, 1.2)

func _input(event):
	if not playing:
		return

	# Прыжок вторым пальцем, пока первый держит джойстик.
	if event is InputEventScreenTouch and event.pressed and event.index > 0:
		if jump_button.is_visible_in_tree() and jump_button.get_global_rect().has_point(event.position):
			jump()
			get_viewport().set_input_as_handled()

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

func _process(delta):
	if event_timer > 0.0:
		event_timer -= delta

		if event_timer <= 0.0:
			event_panel.hide()

	if not playing:
		animate_menu(delta)
		return

	if not city.avatars.has(self_id):
		return

	animation_lock = maxf(0.0, animation_lock - delta)
	party_update(delta)

	var avatar = city.avatars[self_id]
	var keyboard = Input.get_vector(
		"ui_left",
		"ui_right",
		"ui_up",
		"ui_down"
	)

	var axis = (joystick + keyboard).limit_length()

	if catalog.visible or stats.visible or emotions_panel.visible or not state.people[self_id].alive:
		axis = Vector2.ZERO

	if settings_panel.visible:
		axis = Vector2.ZERO

	if release_ui != null and release_ui.modal():
		axis = Vector2.ZERO

	if party.sitting.has(self_id):
		axis = Vector2.ZERO

	var direction = Vector3(axis.x, 0, axis.y)
	direction = direction.rotated(Vector3.UP, yaw)

	# Плавный разгон, торможение и поворот.
	move_velocity = move_velocity.lerp(direction * 6.0, 1.0 - exp(-12.0 * delta))

	if move_velocity.length() > 0.12:
		var next = avatar.position + move_velocity * delta
		next.x = clampf(next.x, -17.0, 17.0)
		next.z = clampf(next.z, -17.0, 17.0)
		avatar.position = party.move_character(avatar.position, next)

	if direction.length() > 0.05:
		avatar.rotation.y = lerp_angle(
			avatar.rotation.y,
			atan2(-direction.x, -direction.z),
			1.0 - exp(-14.0 * delta))

	jump_velocity -= 17.0 * delta
	avatar.position.y += jump_velocity * delta

	if avatar.position.y < 0.25:
		avatar.position.y = 0.25
		jump_velocity = 0.0

	if holding_die:
		var hand = avatar.position + Vector3.UP * 1.75
		hand += Vector3(0.8, 0, -1.6).rotated(Vector3.UP, yaw)

		city.die.position = city.die.position.lerp(
			hand, minf(1.0, delta * 15.0))

		city.die.rotate_y(delta * 2.2)

	send_timer += delta

	if send_timer >= 0.09 and not local:
		send_timer = 0.0
		net.send_move(avatar.position, avatar.rotation.y)

	update_side_buttons()
	update_remote(delta)
	update_camera(avatar, delta)

func update_camera(avatar, delta):
	var focus = Vector3(0, 0, 4.0).rotated(Vector3.UP, yaw)
	var offset = Vector3(0, 53, 35).rotated(Vector3.UP, yaw)
	var fov = 56.0

	if not overview:
		focus = avatar.position + Vector3.UP * 1.3
		focus.y = lerpf(1.55, focus.y, 0.4)
		offset = Vector3(0, sin(pitch), cos(pitch)) * (party.camera_distance + 2.0)
		offset = offset.rotated(Vector3.UP, yaw)
		fov = 60.0

	var k = 1.0 - exp(-9.0 * delta)

	if cam_focus == Vector3.ZERO:
		cam_focus = focus
		cam.position = focus + offset

	var current_offset = cam.position - cam_focus
	cam_focus = cam_focus.lerp(focus, k)
	cam.position = cam_focus + current_offset.lerp(offset, k)
	cam.fov = lerpf(cam.fov, fov, k)
	cam.look_at(cam_focus)

# Боковые кнопки не должны перекрывать открытые окна.

func update_side_buttons():
	var free = not (catalog.visible or stats.visible or emotions_panel.visible
		or settings_panel.visible or release_ui.modal())
	jump_button.visible = free
	emotions_button.visible = free
	deal_button.visible = free and state.phase != "finished"
	if not free:
		interaction_button.hide()

# Сетевые игроки двигаются плавно между пакетами.

func update_remote(delta):
	var k = 1.0 - exp(-14.0 * delta)

	for id in remote_moves:
		if id == self_id or not city.avatars.has(id) or party.sitting.has(id):
			continue

		var a = city.avatars[id]
		a.position = a.position.lerp(remote_moves[id][0], k)
		a.rotation.y = lerp_angle(a.rotation.y, remote_moves[id][1], k)

func make_menu_background():
	menu_world = CityScript.new()
	menu_world.low = true
	add_child(menu_world)
	menu_world.generate()

	for i in [1, 3, 6, 9, 14, 18, 23, 26, 29, 31]:
		var level = 1 + (i % 4)
		menu_world.build(i, level, -1, false)

	preview_living = LivingCityScript.new()
	add_child(preview_living)
	preview_living.setup(menu_world, true)

	cam.fov = 55
	cam.position = Vector3(36, 27, 44)
	cam.look_at(Vector3(-12, 0, 0))

func animate_menu(delta):
	if menu_world == null:
		return

	menu_clock += delta

	var angle = menu_clock * 0.035

	cam.position = Vector3(
		sin(angle + 0.68) * 58.0,
		31.0 + sin(menu_clock * 0.32) * 1.2,
		cos(angle + 0.68) * 58.0
	)

	# Камера смотрит левее поля, чтобы город был виден справа от меню.
	var side = cam.global_transform.basis.x
	side.y = 0.0
	cam.look_at(-side.normalized() * 15.0)

func update_world_labels():
	if city == null or state.is_empty():
		return

	for i in range(32):
		if i % 4 == 0:
			continue

		var lot = state.lots[i]
		var owner_name = ""

		if lot.owner != 0:
			owner_name = state.people[lot.owner].name.left(12)

		var amount = int(lot.price * Economy.RENT[lot.level])

		if lot.mortgage:
			amount = 0

		else:
			var complete = lot.owner != 0
			var group = int(i / 4.0) * 4

			for n in range(group + 1, group + 4):
				if state.lots[n].owner != lot.owner or state.lots[n].mortgage:
					complete = false

			if complete:
				amount = int(amount * 1.35)

		city.update_lot_label(i, owner_name, amount, lot.mortgage)

func teleport_after_roll(id, dice):
	var expected_roll = state.roll_id
	var delay = 1.0 + dice * 0.26

	await get_tree().create_timer(delay).timeout

	if not playing or city == null:
		return

	if state.roll_id != expected_roll:
		return

	if not city.pawns.has(id):
		return

	var pawn = city.pawns[id].get_node("Visual")
	var base = city.pawns[id]
	var index = state.order.find(id)

	var destination = city.tile(8) + city.offset(index)

	var tween = create_tween()
	tween.tween_property(pawn, "scale", Vector3.ONE * 0.15, 0.17)
	tween.tween_property(base, "position", destination, 0.18)
	tween.tween_property(pawn, "scale", Vector3.ONE, 0.24)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)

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

	if release_ui != null and release_ui.modal():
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

func _notification(what):
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		go_back()

	if what == NOTIFICATION_APPLICATION_PAUSED:
		if playing and local and eco != null:
			if party != null and not party.rolling:
				save_game()

func make_root():
	root_ui = Kit.screen(ui)

func make_menu():
	var holder = MarginContainer.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_theme_constant_override("margin_left", 10)
	root_ui.add_child(holder)
	menu = PanelContainer.new()
	menu.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	menu.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu.custom_minimum_size.x = 610
	holder.add_child(menu)

	var v = Kit.vbox(menu, 12)

	var head = Kit.hbox(v, 12)
	Kit.picture(head, "crown", 54, Kit.ORANGE)
	var titles = Kit.vbox(head, 0)
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Kit.label(titles, "ГОРОД МИЛЛИОНЕРОВ", 31)
	Kit.label(titles, "3D  •  2–4 игрока  •  v" + str(ProjectSettings.get_setting("application/config/version")), 17, Color("#7a7089"))
	quality = Kit.tile(head, "star", "HD", Kit.SAND, Callable(), 74, 72)
	quality.toggle_mode = true
	quality.toggled.connect(func(on):
		Kit.paint(quality, Kit.GOLD if on else Kit.SAND, 20, 7))

	# HD по умолчанию только на телефонах с большим запасом памяти.
	quality.button_pressed = OS.has_feature("mobile") and OS.get_memory_info().physical > 6000000000

	nickname = LineEdit.new()
	nickname.text = "Предприниматель"
	nickname.placeholder_text = "Ваше имя"
	nickname.max_length = 16
	nickname.custom_minimum_size.y = 54
	nickname.right_icon = null
	v.add_child(nickname)

	var tokens = Kit.hbox(v, 10)
	for i in range(4):
		var t = Kit.tile(tokens, Kit.TOKENS[i], Kit.TOKEN_NAMES[i], Kit.SAND, choose_piece.bind(i), 0, 88)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		piece_buttons.append(t)
	choose_piece(0)

	var tabs = Kit.hbox(v, 10)
	for entry in [["users", "Один телефон"], ["wifi", "По Wi-Fi"]]:
		var tab = Kit.button(tabs, entry[0], entry[1], Kit.SAND, choose_tab.bind(menu_tabs.size()), 0, 62, 21)
		tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		menu_tabs.append(tab)

	var here = Kit.vbox(v, 12)
	var amount = Kit.hbox(here, 10)
	Kit.label(amount, "Игроков", 22).custom_minimum_size.x = 150
	for n in range(3):
		var c = Kit.button(amount, "", str(n + 2), Kit.SAND, choose_count.bind(n), 0, 62, 28)
		c.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		count_buttons.append(c)
	choose_count(0)
	Kit.button(here, "play", "Новая игра", Kit.GREEN, local_start, 0, 82, 28)
	var load_button = Kit.button(here, "save", "Продолжить", Kit.BLUE, load_game, 0, 68)
	load_button.disabled = not FileAccess.file_exists(SAVE)

	var online = Kit.vbox(v, 12)
	var pair = Kit.hbox(online, 10)
	var host_button = Kit.button(pair, "home", "Создать комнату", Kit.PURPLE, host_game, 0, 72, 21)
	host_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	start_button = Kit.button(pair, "play", "Начать", Kit.GREEN, network_start, 190, 72)
	start_button.disabled = true
	var connect_row = Kit.hbox(online, 10)
	address = LineEdit.new()
	address.placeholder_text = "IP хозяина комнаты"
	address.custom_minimum_size.y = 68
	address.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	address.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	connect_row.add_child(address)
	Kit.button(connect_row, "join", "Войти", Kit.BLUE, join_game, 190, 68)
	lobby = Kit.label(online, "Все телефоны — в одной сети Wi-Fi", 18, Color("#7a7089"), true)
	lobby.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lobby.custom_minimum_size = Vector2(570, 44)

	menu_pages = [here, online]
	choose_tab(0)

func choose_piece(index):
	piece_index = index
	for i in range(piece_buttons.size()):
		Kit.paint(piece_buttons[i], Kit.ORANGE if i == index else Kit.SAND, 20, 7)

func choose_count(index):
	count_index = index
	for i in range(count_buttons.size()):
		Kit.paint(count_buttons[i], Kit.ORANGE if i == index else Kit.SAND)

func choose_tab(index):
	for i in range(2):
		menu_pages[i].visible = i == index
		Kit.paint(menu_tabs[i], Kit.PURPLE if i == index else Kit.SAND)

func make_hud():
	hud = Control.new()
	hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.add_child(hud)

	# Верх: сообщение под карточками игроков.
	var banner = Kit.card(hud, Kit.CREAM, 18, 10)
	Kit.pin(banner, 0.0, 0.0, 0, 98)
	message = Kit.label(banner, "", 19)
	message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	message.custom_minimum_size.x = 660

	# Верхний правый угол: раунд, кубик и настройки.
	var corner = Kit.hbox(hud, 10)
	Kit.pin(corner, 1.0, 0.0)
	round_label = Kit.chip(corner, "flag", "1", Kit.CREAM, Kit.PURPLE, 24)
	dice_label = Kit.chip(corner, "dice", "1", Kit.CREAM, Kit.ORANGE, 24)
	settings_button = Kit.tile(corner, "gear", "", Kit.PURPLE, toggle_settings, 82, 78)

	# Низ слева: обзорные кнопки.
	var tools = Kit.hbox(hud, 12)
	Kit.pin(tools, 0.0, 1.0, 0, -4)
	Kit.tile(tools, "city", "Город", Kit.BLUE, toggle_catalog)
	Kit.tile(tools, "eye", "Обзор", Kit.BLUE, toggle_overview)
	Kit.tile(tools, "chart", "Итоги", Kit.BLUE, toggle_stats)

	# Низ справа: главные действия хода, над ними — о чём речь.
	var turn_box = Kit.vbox(hud, 8)
	Kit.pin(turn_box, 1.0, 1.0, 0, -4)
	turn_box.alignment = BoxContainer.ALIGNMENT_END
	context = Kit.hbox(turn_box, 8)
	context.alignment = BoxContainer.ALIGNMENT_END
	actions = Kit.hbox(turn_box, 12)
	actions.alignment = BoxContainer.ALIGNMENT_END

	# Правый столбец: персонаж и сделки.
	var side = Kit.vbox(hud, 10)
	Kit.pin(side, 1.0, 1.0, 0, -184)
	deal_button = Kit.tile(side, "deal", "Сделки", Kit.PURPLE, Callable())
	interaction_button = Kit.tile(side, "seat", "Сесть", Kit.BLUE, interact_bench)
	emotions_button = Kit.tile(side, "smile", "Эмоции", Kit.BLUE, toggle_emotions)
	jump_button = Kit.tile(side, "jump", "Прыжок", Kit.ORANGE, jump)
	interaction_button.hide()

	fps_label = Kit.label(hud, "", 18, Kit.WHITE)
	fps_label.add_theme_color_override("font_outline_color", Kit.INK)
	fps_label.add_theme_constant_override("outline_size", 5)
	Kit.pin(fps_label, 1.0, 0.0, 0, 88)
	fps_label.hide()

	hud.hide()

func make_catalog():
	var w = Kit.window(root_ui, "city", "", Kit.BLUE, 780, close_catalog)
	catalog = w.root
	catalog_window = w
	Kit.tile(w.tools, "left", "", Kit.SAND, select_lot.bind(-1), 74, 60)
	Kit.tile(w.tools, "right", "", Kit.SAND, select_lot.bind(1), 74, 60)
	details = w.body

func close_catalog():
	catalog.hide()

func make_stats():
	var w = Kit.window(root_ui, "chart", "Итоги города", Kit.PURPLE, 860, func(): stats.hide())
	stats = w.root
	stats_box = Kit.vbox(w.body, 10)
	var r = Kit.hbox(w.body, 12)
	for b in [Kit.button(r, "save", "Сохранить", Kit.GREEN, save_game),
			Kit.button(r, "home", "В главное меню", Kit.RED, return_menu)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func make_stick():
	stick_base = Panel.new()
	stick_knob = Panel.new()

	stick_base.size = Vector2(170, 170)
	stick_knob.size = Vector2(76, 76)

	stick_base.add_theme_stylebox_override("panel", Kit.box(Color(0.14, 0.2, 0.35, 0.4), 85, 4))
	stick_knob.add_theme_stylebox_override("panel", Kit.box(Color(1, 1, 1, 0.9), 38, 4))

	for object in [stick_base, stick_knob]:
		object.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(object)
		object.hide()

func refresh_ui():
	Kit.clear(actions)
	Kit.clear(context)

	var current = state.order[state.turn]
	var p = state.people[self_id]

	round_label.text = str(state.round)
	dice_label.text = str(state.dice)
	message.text = state.message
	refresh_player_cards()

	if state.phase == "finished":
		action("home", "В меню", Kit.BLUE, return_menu)
		return

	if not state.trade.is_empty():
		var t = state.trade
		Kit.chip(context, "users", state.people[t.buyer].name, Kit.CREAM)
		Kit.chip(context, "city", Economy.TITLES[t.lot], Kit.CREAM)
		Kit.chip(context, "coin", str(t.price), Kit.CREAM, Kit.ORANGE)

		if self_id == t.seller:
			action("check", "Принять", Kit.GREEN, send.bind("accept"))
			action("close", "Отказать", Kit.RED, send.bind("cancel"))
		elif self_id == t.buyer:
			action("close", "Отменить", Kit.RED, send.bind("cancel"))

	elif state.phase == "auction":
		var a = state.auction
		var bidder = a.list[a.index]
		Kit.chip(context, "hammer", Economy.TITLES[a.lot], Kit.CREAM, Kit.PURPLE)
		Kit.chip(context, "coin", str(a.price), Kit.CREAM, Kit.ORANGE, 28)
		Kit.chip(context, "user", state.people[bidder].name, Kit.CREAM)

		if bidder == self_id:
			var cash = state.people[self_id].cash
			action("plus", "10", Kit.ORANGE, send.bind("bid10")).disabled = cash < a.price + 10
			action("plus", "50", Kit.ORANGE, send.bind("bid50")).disabled = cash < a.price + 50
			action("close", "Пас", Kit.RED, send.bind("pass"))

	elif current == self_id:
		match state.phase:
			"jail":
				Kit.chip(context, "jail", "Вы задержаны: нужно 5 или 6", Kit.CREAM)
				action("coin", "90", Kit.BLUE, send.bind("jail_pay")).disabled = p.cash < 90
				action("dice", "Попытка", Kit.ORANGE, send.bind("jail_try"))
				if p.free_cards > 0:
					action("card", "Карточка", Kit.GREEN, send.bind("jail_card"))

			"roll":
				action("dice", "Бросить кубик", Kit.ORANGE, send.bind("roll"), 300)

			"buy":
				var lot = state.lots[p.pos]
				Kit.chip(context, "city", Economy.TITLES[p.pos], Kit.CREAM, CityScript.Palette[int(p.pos / 4.0)])
				Kit.chip(context, "tag", "аренда " + str(int(lot.price * Economy.RENT[0])), Kit.CREAM)
				action("check", "Купить  " + str(lot.price), Kit.GREEN, send.bind("buy"), 250).disabled = p.cash < lot.price
				action("hammer", "Аукцион", Kit.ORANGE, send.bind("auction"))

			"end":
				action("check", "Завершить ход", Kit.GREEN, send.bind("end"), 300)

	if catalog.visible:
		refresh_catalog()

	if stats.visible:
		refresh_stats()

func action(glyph, title, color, callback, width = 180):
	var b = Kit.button(actions, glyph, title, color, callback, width, 100, 27)
	b.pressed.connect(button_sound)
	return b

func toggle_catalog():
	stats.hide()
	catalog.visible = not catalog.visible
	reset_fingers()
	refresh_catalog()

func select_lot(direction):
	selected = posmod(selected + direction, 32)
	refresh_catalog()

func refresh_catalog():
	if state.is_empty():
		return

	var i = selected
	var special = i % 4 == 0
	var color = Kit.ORANGE if special else CityScript.Palette[int(i / 4.0)].darkened(0.12)
	catalog_window.head.bg_color = color
	catalog_window.title.text = Economy.TITLES[i]
	catalog_window.icon.texture = Kit.icon(special_icon(i) if special else "city")
	Kit.clear(details)

	if special:
		var big = Kit.picture(details, special_icon(i), 120, color)
		big.custom_minimum_size.y = 140
		var about = Kit.label(details, special_description(i), 28, Kit.INK, true)
		about.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		about.custom_minimum_size = Vector2(720, 90)
		return

	var lot = state.lots[i]
	var owner = "Свободно"
	if lot.owner != 0:
		owner = state.people[lot.owner].name

	var rent_amount = int(lot.price * Economy.RENT[lot.level])
	var complete = lot.owner != 0
	var group = int(i / 4.0) * 4

	for n in range(group + 1, group + 4):
		if state.lots[n].owner != lot.owner or state.lots[n].mortgage:
			complete = false

	if lot.mortgage:
		rent_amount = 0
	elif complete:
		rent_amount = int(rent_amount * 1.35)

	var facts = Kit.hbox(details, 12)
	Kit.stat(facts, "tag", str(lot.price), "цена", Kit.BLUE)
	Kit.stat(facts, "coin", str(rent_amount), "аренда +35%" if complete and not lot.mortgage else "аренда", Kit.ORANGE)
	Kit.stat(facts, "lock" if lot.mortgage else "user", "залог" if lot.mortgage else owner, "владелец" if lot.owner != 0 else "статус", Kit.PURPLE, 230)

	var level_row = Kit.hbox(details, 8)
	level_row.alignment = BoxContainer.ALIGNMENT_CENTER
	for n in range(5):
		Kit.picture(level_row, "star" if n < lot.level else "starline", 46, Kit.GOLD if n < lot.level else Kit.GREY)
	var stage = Kit.label(level_row, "  " + Economy.STAGES[lot.level], 22)
	stage.custom_minimum_size.y = 50

	var mine = lot.owner == self_id and state.phase != "finished"
	var owing = not state.debt.is_empty() and state.debt.player == self_id
	var turn = state.order[state.turn] == self_id
	var free = state.trade.is_empty() and state.deal.is_empty() and state.phase in ["roll", "buy", "end"]
	var can = mine and (owing or (turn and free))
	var cash = state.people[self_id].cash
	var upgrade = int(lot.price * (0.50 + 0.16 * lot.level))
	var refund = 0
	if lot.level > 0:
		refund = int(int(lot.price * (0.50 + 0.16 * (lot.level - 1))) * 0.6)

	var work = Kit.hbox(details, 12)
	var options = [
		["build", "Строить  " + (str(upgrade) if lot.level < 5 else "—"), Kit.GREEN, "build",
			can and not owing and lot.level < 5 and not lot.mortgage and cash >= upgrade],
		["sell", "Продать  +" + str(refund), Kit.ORANGE, "sell_level", can and lot.level > 0],
		["lock", "Залог  +" + str(int(lot.price * 0.5)), Kit.RED, "mortgage",
			can and lot.level == 0 and not lot.mortgage],
		["unlock", "Выкуп  " + str(int(lot.price * 0.6)), Kit.BLUE, "redeem",
			can and not owing and lot.mortgage and cash >= int(lot.price * 0.6)]
	]
	for o in options:
		var b = Kit.tile(work, o[0], o[1], o[2], property.bind(o[3]), 0, 106, 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.disabled = not o[4]

	if lot.owner != 0 and lot.owner != self_id:
		var buy_row = Kit.hbox(details, 10)
		Kit.tile(buy_row, "minus", "", Kit.SAND, change_offer.bind(-50), 76, 68)
		var value = Kit.chip(buy_row, "coin", str(offer_price), Kit.WHITE, Kit.ORANGE, 28)
		value.custom_minimum_size.x = 90
		Kit.tile(buy_row, "plus", "", Kit.SAND, change_offer.bind(50), 76, 68)
		var ask = Kit.button(buy_row, "deal", "Предложить выкуп", Kit.PURPLE, offer, 0, 68)
		ask.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ask.disabled = not (turn and free) or offer_price > cash

func change_offer(step):
	offer_price = clampi(offer_price + step, 50, 100000)
	refresh_catalog()

func property(cmd):
	send(cmd, {"lot": selected})
	refresh_catalog()

func offer():
	catalog.hide()
	send("offer", {"lot": selected, "price": offer_price})

func toggle_stats():
	catalog.hide()
	stats.visible = not stats.visible
	reset_fingers()
	refresh_stats()

func refresh_stats():
	if state.is_empty():
		return

	Kit.clear(stats_box)

	for id in state.order:
		var p = state.people[id]
		var properties = 0

		for l in state.lots:
			if l.owner == id:
				properties += 1

		var line = Kit.card(stats_box, Kit.WHITE if p.alive else Color("#d8d3de"), 16, 6)
		var r = Kit.hbox(line, 12)
		badge(r, id, 44)
		var name_label = Kit.label(r, p.name if p.alive else p.name + " (банкрот)", 22)
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		name_label.clip_text = true
		for entry in [["coin", str(p.cash), Kit.ORANGE], ["home", str(properties), Kit.BLUE], ["trophy", str(release_ui.calculate_wealth(id)), Kit.PURPLE]]:
			Kit.picture(r, entry[0], 30, entry[2])
			Kit.label(r, entry[1], 22).custom_minimum_size.x = 76

	var totals = Kit.hbox(stats_box, 12)
	Kit.chip(totals, "gift", "Фонд  " + str(state.get("city_fund", 0)), Kit.WHITE, Kit.GREEN)
	Kit.chip(totals, "card", "Карточки  " + str(state.people[self_id].get("free_cards", 0)), Kit.WHITE, Kit.BLUE)

	var start = maxi(0, state.history.size() - 3)

	for i in range(state.history.size() - 1, start - 1, -1):
		var l = Kit.label(stats_box, "• " + state.history[i], 18, Color("#6a5f7c"))
		l.clip_text = true

func badge(parent, id, size = 52):
	var index = state.order.find(id)
	var p = state.people[id]
	var circle = Kit.card(parent, CityScript.Players[index % 4] if p.alive else Kit.GREY, int(size / 2.0), 7)
	circle.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	Kit.picture(circle, Kit.TOKENS[p.piece % 4], size - 14, Kit.WHITE)

func make_player_cards():
	player_cards = Kit.hbox(hud, 10)
	Kit.pin(player_cards, 0.0, 0.0)

func refresh_player_cards():
	if player_cards == null or state.is_empty():
		return

	Kit.clear(player_cards)
	var current = state.order[state.turn]

	for id in state.order:
		var p = state.people[id]
		var active = current == id
		var index = state.order.find(id)

		var cardbox = Kit.card(player_cards, Color("#ffe27a") if active else Kit.CREAM, 20, 8, 5 if active else 3)
		cardbox.custom_minimum_size = Vector2(250, 86)
		var r = Kit.hbox(cardbox, 8)
		badge(r, id)
		var v = Kit.vbox(r, 0)
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var title = Kit.label(v, p.name, 17, CityScript.Players[index % 4].darkened(0.45))
		title.clip_text = true
		title.custom_minimum_size.x = 174
		var money = Kit.hbox(v, 6)
		if not p.alive:
			Kit.label(money, "Банкрот", 22, Kit.RED)
		else:
			Kit.picture(money, "coin", 24, Kit.ORANGE)
			Kit.label(money, str(p.cash), 26)
			if p.get("jail", 0) > 0:
				Kit.picture(money, "jail", 24, Kit.INK)

func make_event_panel():
	event_panel = Kit.card(root_ui, Kit.CREAM, 24, 14, 4)
	event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	Kit.pin(event_panel, 0.5, 0.0, 0, 164)

	var r = Kit.hbox(event_panel, 16)
	event_icon = Kit.picture(r, "gift", 72, Kit.PURPLE)
	var v = Kit.vbox(r, 2)
	event_title = Kit.label(v, "", 28)
	event_text = Kit.label(v, "", 20)
	event_text.custom_minimum_size.x = 420
	event_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	event_panel.hide()

func show_event(title, description):
	event_title.text = title
	event_text.text = description
	var index = Economy.TITLES.find(title)
	event_icon.texture = Kit.icon(special_icon(index) if index >= 0 else "bell")
	event_timer = 3.8

	Kit.pin(event_panel, 0.5, 0.0, 0, 164)
	event_panel.show()
	event_panel.modulate.a = 0.0

	var tween = create_tween()
	tween.tween_property(event_panel, "modulate:a", 1.0, 0.20)

func update_layout():
	if menu == null:
		return

	Kit.fit_screen(root_ui)

func special_icon(i):
	match i:
		0: return "flag"
		4, 28: return "gift"
		8: return "jail"
		12: return "coin"
		16: return "tree"
		20: return "music"
		24: return "lock"
		_: return "city"

func special_description(i):
	match i:
		0:
			return "Круг: +280\nТочно на клетку: ещё +120"
		4:
			return "Карточка городского события"
		8:
			return "Просто в гостях — без задержания"
		12:
			return "Взнос в городской фонд: до 110"
		16:
			return "Заберите весь городской фонд"
		20:
			return "Праздничные выплаты или карточка"
		24:
			return "Фишка отправляется в тюрьму"
		28:
			return "Случайное приключение"
		_:
			return ""

func make_emotions_panel():
	var w = Kit.window(root_ui, "smile", "Эмоции", Kit.ORANGE, 640, func(): emotions_panel.hide())
	emotions_panel = w.root
	var r = Kit.hbox(w.body, 12)
	for entry in [["wave", "Привет", "wave"], ["music", "Танец", "dance"], ["heart", "Радость", "happy"], ["spin", "Вертушка", "spin"], ["bounce", "Прыжки", "bounce"]]:
		var b = Kit.tile(r, entry[0], entry[1], Kit.BLUE, use_emotion.bind(entry[2]), 0, 116, 18)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL

func toggle_emotions():
	catalog.hide()
	stats.hide()
	reset_fingers()

	emotions_panel.visible = not emotions_panel.visible

func slider_row(parent, glyph, title, low, high, step, value):
	var r = Kit.hbox(parent, 14)
	Kit.picture(r, glyph, 40, Kit.PURPLE)
	Kit.label(r, title, 22).custom_minimum_size.x = 220
	var s = HSlider.new()
	s.min_value = low
	s.max_value = high
	s.step = step
	s.value = value
	s.custom_minimum_size = Vector2(380, 60)
	s.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	s.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	r.add_child(s)
	return s

func switch_tile(parent, glyph, title, on):
	var b = Kit.tile(parent, glyph, title, Kit.SAND, Callable(), 0, 108, 19)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.toggle_mode = true
	b.toggled.connect(func(value):
		Kit.paint(b, Kit.GREEN if value else Kit.SAND, 20, 7))
	b.button_pressed = on
	return b

func make_party_interface():
	var w = Kit.window(root_ui, "gear", "Настройки", Kit.PURPLE, 760, apply_settings)
	settings_panel = w.root

	volume_slider = slider_row(w.body, "sound", "Громкость", 0.0, 1.0, 0.01, party.volume)
	sensitivity_slider = slider_row(w.body, "camera", "Поворот камеры", 0.3, 2.5, 0.05, party.sensitivity)
	distance_slider = slider_row(w.body, "zoom", "Дальность камеры", 3.5, 12.0, 0.1, party.camera_distance)

	var r = Kit.hbox(w.body, 12)
	sound_checkbox = switch_tile(r, "sound", "Звук", party.sound_enabled)
	vibration_checkbox = switch_tile(r, "vibrate", "Вибрация", party.vibration)
	fps_checkbox = switch_tile(r, "chart", "FPS", party.show_fps)

	Kit.button(w.body, "check", "Готово", Kit.GREEN, apply_settings)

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

# Кнопка «Назад» на Android закрывает окно, а не всю игру.
func go_back():
	if not playing:
		get_tree().quit()
		return

	if settings_panel.visible:
		apply_settings()
	elif catalog.visible:
		catalog.hide()
	elif stats.visible:
		stats.hide()
	elif emotions_panel.visible:
		emotions_panel.hide()
	elif release_ui.deal_panel.visible:
		release_ui.close_deals()
	elif release_ui.modal():
		pass
	else:
		toggle_stats()

# 3D рисуется не выше 720p в обычном режиме — интерфейс остаётся чётким.
func apply_quality(low):
	var height = maxf(1.0, float(DisplayServer.window_get_size().y))
	var view = get_viewport()
	view.scaling_3d_scale = clampf((680.0 if low else 1080.0) / height, 0.5, 1.0)
	view.msaa_3d = Viewport.MSAA_DISABLED if low else Viewport.MSAA_2X
