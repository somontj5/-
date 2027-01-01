extends Node3D

const CityScript = preload("res://City.gd")
const LivingCityScript = preload("res://LivingCity.gd")
const PartyPhysicsScript = preload("res://PartyPhysics.gd")
const ReleaseUI = preload("res://ReleaseUI.gd")
const Economy = preload("res://Economy.gd")
const Network = preload("res://Network.gd")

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
var count
var piece
var lobby
var start_button
var hud
var info
var message
var actions
var catalog
var details
var offer_price
var selected = 1
var stats
var stats_text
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
var app_theme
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
	app_theme = make_theme()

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
	make_menu_background()
	update_layout()
	get_viewport().size_changed.connect(update_layout)

func style(color, radius = 16):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(3)
	s.border_color = Color("#33254a")
	s.anti_aliasing = true
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func make_theme():
	var t = Theme.new()
	t.default_font = preload("res://fonts/RussoOne-Regular.ttf")
	t.default_font_size = 18
	for kind in ["LineEdit", "OptionButton", "SpinBox"]:
		t.set_stylebox("normal", kind, style(Color("#33497f"), 14))
		t.set_stylebox("hover", kind, style(Color("#40599a"), 14))
		t.set_stylebox("pressed", kind, style(Color("#2b3f70"), 14))
	return t

func panel(position_2d, size):
	var p = PanelContainer.new()
	p.theme = app_theme
	p.position = position_2d
	p.custom_minimum_size = size
	p.add_theme_stylebox_override(
		"panel", style(Color(0.17, 0.23, 0.45, 0.94), 26))
	ui.add_child(p)
	return p

func text(parent, value, font_size = 19):
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color("#33254a"))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(parent, title, callback, width = 105):
	var b = Button.new()
	b.text = title

	b.custom_minimum_size = Vector2(width, 52)
	b.add_theme_font_size_override("font_size", 18)

	var color = Color("#3d8bff")

	if title.contains("Купить") or title.contains("Принять") or title.contains("Новая игра") or title.contains("Продолжить"):
		color = Color("#27c06f")
	elif title.contains("кубик") or title.contains("Попытка") or title.contains("Аукцион") or title.begins_with("+"):
		color = Color("#ff9a1f")
	elif title.contains("Отказ") or title.contains("Пас"):
		color = Color("#ff5566")
	elif title.contains("комнату"):
		color = Color("#9461f0")

	var normal = style(color, 18)
	normal.border_width_bottom = 7
	var pressed = style(color.darkened(0.15), 18)
	pressed.border_width_top = 6

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", style(color.lightened(0.1), 18))
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_theme_stylebox_override("disabled", style(Color("#6b7496"), 18))
	b.add_theme_color_override("font_outline_color", Color("#33254a"))
	b.add_theme_constant_override("outline_size", 5)

	b.pressed.connect(callback)
	b.pressed.connect(button_sound)
	parent.add_child(b)

	return b

func row(parent):
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r

func make_menu():
	menu = panel(Vector2(310, 18), Vector2(660, 0))

	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 7)
	menu.add_child(v)

	var title = text(v, "ГОРОД МИЛЛИОНЕРОВ 3D", 32)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var subtitle = text(v, "Строй город вместе с друзьями", 19)
	subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	nickname = LineEdit.new()
	nickname.text = "Предприниматель"
	nickname.placeholder_text = "Имя"
	nickname.max_length = 16
	nickname.custom_minimum_size.y = 42
	v.add_child(nickname)

	var r = row(v)

	count = OptionButton.new()
	count.custom_minimum_size = Vector2(180, 44)

	for n in range(2, 5):
		count.add_item(str(n) + " игрока")

	r.add_child(count)

	piece = OptionButton.new()
	piece.custom_minimum_size = Vector2(198, 44)

	for title_text in ["Машинка", "Котёнок", "Ракета", "Корона"]:
		piece.add_item(title_text)

	r.add_child(piece)

	quality = CheckBox.new()
	quality.text = "Высокая графика"
	r.add_child(quality)

	button(v, "Новая игра на одном телефоне", local_start)

	var load_button = button(v, "Продолжить сохранённую игру", load_game)
	load_button.disabled = not FileAccess.file_exists(SAVE)

	button(v, "Создать комнату Wi-Fi", host_game)

	address = LineEdit.new()
	address.placeholder_text = "IP-адрес телефона хозяина"
	address.custom_minimum_size.y = 40
	v.add_child(address)

	button(v, "Подключиться к комнате", join_game)

	start_button = button(v, "Начать сетевую партию", network_start)
	start_button.disabled = true

	lobby = text(v, "Версия 1.1 • 2–4 игрока", 16)
	lobby.custom_minimum_size = Vector2(610, 44)
	lobby.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func make_hud():
	hud = panel(Vector2(12, 10), Vector2(0, 0))
	hud.add_theme_stylebox_override("panel", style(Color(0.17, 0.23, 0.45, 0.72), 18))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var v = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(v)

	info = text(v, "", 16)
	message = text(v, "", 16)

	hud.hide()

	actions = HBoxContainer.new()
	actions.position = Vector2(200, 651)
	actions.add_theme_constant_override("separation", 7)
	ui.add_child(actions)
	actions.hide()

	jump_button = button(ui, "Прыжок", jump, 126)
	jump_button.position = Vector2(1135, 545)
	jump_button.hide()

func make_catalog():
	catalog = panel(Vector2(693, 100), Vector2(570, 525))

	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	catalog.add_child(v)

	text(v, "КАТАЛОГ НЕДВИЖИМОСТИ", 23)

	details = text(v, "", 18)
	details.custom_minimum_size = Vector2(525, 174)

	var r = row(v)
	button(r, "Назад", select_lot.bind(-1))
	button(r, "Далее", select_lot.bind(1))
	button(r, "Строить", property.bind("build"))
	button(r, "Продать этаж", property.bind("sell_level"))

	var r2 = row(v)
	button(r2, "Залог", property.bind("mortgage"))
	button(r2, "Выкупить залог", property.bind("redeem"))

	offer_price = SpinBox.new()
	offer_price.min_value = 10
	offer_price.max_value = 100000
	offer_price.step = 10
	offer_price.value = 300
	offer_price.custom_minimum_size = Vector2(180, 44)
	r2.add_child(offer_price)

	button(v, "Предложить владельцу выкуп", offer)
	button(v, "Закрыть", catalog.hide)

	catalog.hide()

func make_stats():
	stats = panel(Vector2(275, 92), Vector2(730, 530))

	var v = VBoxContainer.new()
	stats.add_child(v)

	text(v, "ФИНАНСЫ И СОБЫТИЯ", 25)

	stats_text = text(v, "", 18)
	stats_text.custom_minimum_size = Vector2(680, 345)
	stats_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var r = row(v)

	button(r, "Сохранить", save_game)
	button(r, "В главное меню", return_menu)
	button(r, "Закрыть", stats.hide)

	stats.hide()

func make_stick():
	stick_base = Panel.new()
	stick_knob = Panel.new()

	stick_base.size = Vector2(150, 150)
	stick_knob.size = Vector2(64, 64)

	stick_base.add_theme_stylebox_override(
		"panel", style(Color(0.14, 0.2, 0.35, 0.5), 75))

	stick_knob.add_theme_stylebox_override(
		"panel", style(Color(1, 1, 1, 0.82), 32))

	for object in [stick_base, stick_knob]:
		object.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ui.add_child(object)
		object.hide()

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

func local_start():
	local = true

	var ids = []
	var names = {}

	for i in range(count.selected + 2):
		var id = i + 1
		ids.append(id)
		names[id] = "Игрок " + str(id)

	if not nickname.text.strip_edges().is_empty():
		names[1] = nickname.text.strip_edges()

	eco.create(ids, names)

	for id in ids:
		eco.s.people[id].piece = (piece.selected + id - 1) % 4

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
		stats_text.text = "Партия сохранена.\n\n" + stats_text.text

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

	if city.low:
		get_viewport().scaling_3d_scale = 0.85
	else:
		get_viewport().scaling_3d_scale = 1.0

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
	settings_button.show()

	menu.hide()
	hud.show()
	emotions_button.show()
	actions.show()
	jump_button.show()
	playing = true
	player_cards.show()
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

func refresh_ui():
	for child in actions.get_children():
		actions.remove_child(child)
		child.queue_free()

	var current = state.order[state.turn]
	var p = state.people[self_id]

	info.text = "Раунд " + str(state.round)
	info.text += "  |  " + p.name
	info.text += "  |  Монеты: " + str(p.cash)
	info.text += "  |  Ход: " + state.people[current].name
	info.text += "  |  Кубик: " + str(state.dice)

	message.text = state.message
	refresh_player_cards()

	button(actions, "Город", toggle_catalog)
	button(actions, "Обзор", toggle_overview)
	button(actions, "Финансы", toggle_stats)

	if state.phase == "finished":
		button(actions, "В меню", return_menu)
		return

	if not state.trade.is_empty():
		var t = state.trade

		message.text = state.people[t.buyer].name
		message.text += " предлагает " + str(t.price)
		message.text += " за " + Economy.TITLES[t.lot]

		if self_id == t.seller:
			button(actions, "Принять", send.bind("accept"))
			button(actions, "Отказать", send.bind("cancel"))

		elif self_id == t.buyer:
			button(actions, "Отменить", send.bind("cancel"))

	elif state.phase == "auction":
		var a = state.auction
		var bidder = a.list[a.index]

		message.text = "Торги: " + Economy.TITLES[a.lot]
		message.text += " | Цена: " + str(a.price)
		message.text += " | " + state.people[bidder].name

		if bidder == self_id:
			button(actions, "+10", send.bind("bid10"))
			button(actions, "+50", send.bind("bid50"))
			button(actions, "Пас", send.bind("pass"))

	elif current == self_id:
		match state.phase:
			"jail":
				button(actions, "Заплатить 90", send.bind("jail_pay"))
				button(actions, "Попытка", send.bind("jail_try"))

				if p.free_cards > 0:
					button(actions, "Карточка", send.bind("jail_card"))

			"roll":
				button(actions, "Бросить кубик", send.bind("roll"))

			"buy":
				button(actions, "Купить", send.bind("buy"))
				button(actions, "Аукцион", send.bind("auction"))

			"end":
				button(actions, "Завершить ход", send.bind("end"))

	if catalog.visible:
		refresh_catalog()

	if stats.visible:
		refresh_stats()

func toggle_catalog():
	stats.hide()
	catalog.visible = not catalog.visible
	reset_fingers()
	refresh_catalog()

func select_lot(direction):
	selected = posmod(selected + direction, 32)
	refresh_catalog()

func refresh_catalog():
	var i = selected
	details.text = str(i + 1) + ". " + Economy.TITLES[i]

	if i % 4 == 0:
		details.text += "\nСпециальная клетка"
		details.text += "\n" + special_description(i)
		details.text += "\nЭтот участок не продаётся."
		return

	var lot = state.lots[i]
	var owner = "Свободно"

	if lot.owner != 0:
		owner = state.people[lot.owner].name

	var rent_amount = int(lot.price * Economy.RENT[lot.level])

	if lot.mortgage:
		rent_amount = 0
	else:
		var complete = lot.owner != 0
		var group = int(i / 4.0) * 4

		for n in range(group + 1, group + 4):
			if state.lots[n].owner != lot.owner or state.lots[n].mortgage:
				complete = false

		if complete:
			rent_amount = int(rent_amount * 1.35)

	details.text += "\nВладелец: " + owner
	details.text += "\nСтоимость: " + str(lot.price)
	details.text += "   Аренда: " + str(rent_amount)
	details.text += "\nУровень: " + str(lot.level)
	details.text += " — " + Economy.STAGES[lot.level]

	if lot.level < 5:
		var price = int(lot.price * (0.50 + 0.16 * lot.level))
		details.text += "\nУлучшение: " + str(price)
	else:
		details.text += "\nМаксимальный уровень"

	if lot.mortgage:
		details.text += "\nЗалог. Выкуп: " + str(int(lot.price * 0.6))
	else:
		details.text += "\nВозможный залог: " + str(int(lot.price * 0.5))

func property(cmd):
	send(cmd, {"lot": selected})
	refresh_catalog()

func offer():
	catalog.hide()
	send("offer", {
		"lot": selected,
		"price": int(offer_price.value)
	})

func toggle_stats():
	catalog.hide()
	stats.visible = not stats.visible
	reset_fingers()
	refresh_stats()

func refresh_stats():
	var out = ""

	for id in state.order:
		var p = state.people[id]
		var properties = 0

		for l in state.lots:
			if l.owner == id:
				properties += 1

		out += p.name + " — " + str(p.cash) + " монет"
		out += " | Зданий: " + str(properties)

		if not p.alive:
			out += " | Банкрот"

		out += "\n"

	out += "\nГородской фонд: " + str(state.get("city_fund", 0))
	out += "\nКарточки освобождения: "
	out += str(state.people[self_id].get("free_cards", 0))
	out += "\nПоследние события:\n"

	var start = maxi(0, state.history.size() - 6)

	for i in range(start, state.history.size()):
		out += "• " + state.history[i] + "\n"

	stats_text.text = out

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

				stick_base.position = origin - Vector2(75, 75)
				stick_knob.position = origin - Vector2(32, 32)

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

			stick_knob.position = origin + joystick * 65.0
			stick_knob.position -= Vector2(32, 32)

		elif event.index == camera_finger:
			yaw -= event.relative.x * 0.006 * party.sensitivity
			pitch = clampf(pitch + event.relative.y * 0.004 * party.sensitivity, 0.1, 1.2)

	if event is InputEventMouseButton:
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
	release_ui.deal_button.visible = free and state.phase != "finished"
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


func make_player_cards():
	player_cards = HBoxContainer.new()
	player_cards.add_theme_constant_override("separation", 8)
	player_cards.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(player_cards)
	player_cards.hide()


func refresh_player_cards():
	if player_cards == null or state.is_empty():
		return

	for child in player_cards.get_children():
		player_cards.remove_child(child)
		child.queue_free()

	var current = state.order[state.turn]

	for id in state.order:
		var p = state.people[id]
		var index = state.order.find(id)
		var card = PanelContainer.new()

		card.custom_minimum_size = Vector2(195, 66)
		card.mouse_filter = Control.MOUSE_FILTER_IGNORE

		var color = CityScript.Players[index % 4].darkened(0.30)

		if not p.alive:
			color = Color("#596577")

		var design = style(color, 14)

		if current == id:
			design.border_width_left = 3
			design.border_width_top = 3
			design.border_width_right = 3
			design.border_width_bottom = 3
			design.border_color = Color("#ffe585")

		card.add_theme_stylebox_override("panel", design)

		player_cards.add_child(card)

		var v = VBoxContainer.new()
		v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card.add_child(v)

		var title = p.name.left(16)

		if current == id:
			title = "> " + title

		text(v, title, 17)

		var amount = str(p.cash) + " монет"

		if not p.alive:
			amount = "Банкрот"
		elif p.get("jail", 0) > 0:
			amount += " • Тюрьма"

		text(v, amount, 15)


func make_event_panel():
	event_panel = panel(Vector2(350, 150), Vector2(420, 0))
	event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var v = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_panel.add_child(v)

	event_title = text(v, "", 20)
	event_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	event_text = text(v, "", 15)
	event_text.custom_minimum_size = Vector2(390, 0)
	event_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	event_panel.hide()


func show_event(title, description):
	event_title.text = title
	event_text.text = description
	event_timer = 3.8

	event_panel.show()

	event_panel.modulate.a = 0.0

	var tween = create_tween()
	tween.tween_property(event_panel, "modulate:a", 1.0, 0.20)


func update_layout():
	if menu == null:
		return

	var size = get_viewport().get_visible_rect().size
	current_screen = size

	var margin = maxf(16.0, size.x * 0.018)

	menu.position = Vector2(
		maxf(margin, (size.x - 660.0) * 0.16),
		maxf(8.0, (size.y - menu.get_combined_minimum_size().y) * 0.5)
	)

	hud.position = Vector2(margin, 91)
	hud.custom_minimum_size.x = 0.0
	hud.reset_size()

	catalog.position = Vector2(
		size.x - 580.0 - margin,
		maxf(120.0, (size.y - 525.0) * 0.5)
	)

	stats.position = Vector2(
		(size.x - 730.0) * 0.5,
		(size.y - 530.0) * 0.5
	)

	actions.position = Vector2(
		maxf(175.0, (size.x - 850.0) * 0.5),
		size.y - 68.0
	)

	jump_button.position = Vector2(
		size.x - 140.0 - margin,
		size.y - 170.0
	)

	if player_cards != null:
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
		)

	if settings_button != null:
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
		event_panel.position = Vector2(margin, 172.0)


func special_description(i):
	match i:
		0:
			return "За круг: 280. За точное попадание: ещё 120."
		4:
			return "Случайная карточка городского события."
		8:
			return "Обычное посещение не приводит к задержанию."
		12:
			return "Взнос в общий городской фонд: до 110."
		16:
			return "Получите накопленный городской фонд."
		20:
			return "Праздничные выплаты или карточка."
		24:
			return "Фишка перемещается в тюрьму."
		28:
			return "Случайное городское приключение."
		_:
			return ""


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
func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if playing and local and eco != null:
			if party != null and not party.rolling:
				save_game()
