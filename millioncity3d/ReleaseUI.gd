extends CanvasLayer

const Kit = preload("res://UIKit.gd")
const Toon = preload("res://Toon.gd")

var game
var root_ui
var deal_panel
var deal_window
var partner_row
var balance_row
var first_list
var second_list
var first_money = 0
var second_money = 0
var first_money_label
var second_money_label
var first_checks = {}
var second_checks = {}
var offer_button
var review_panel
var review_box
var accept_button
var counter_button
var decline_button
var waiting_label
var debt_panel
var debt_box
var end_panel
var end_box
var marker
var ready_panel
var ready_list
var ready_button
var ready_pieces = []
var ready_value = false
var counter_mode = false
var current_target = 0
var targets = []
var timer = 0.0
var autosave_time = 0.0
var last_result = false
var toast
var notice_label
var notice_time = 0.0
var debt_key = ""


func clear_list(parent):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()

func property_names(items):
	if items.is_empty():
		return "Нет недвижимости\n"

	var output = ""

	for i in items:
		var lot = game.state.lots[i]

		output += "• " + game.Economy.TITLES[i]
		output += " — уровень " + str(lot.level)

		if lot.mortgage:
			output += " (залог)"

		output += "\n"

	return output

func accept_deal():
	game.send("accept_deal")

func decline_deal():
	game.send("decline_deal")

func pay_debt():
	game.send("pay_debt")

func bankrupt():
	game.send("declare_bankruptcy")

func calculate_wealth(id):
	var total = game.state.people[id].cash

	for lot in game.state.lots:
		if lot.owner != id:
			continue

		total += lot.price

		if lot.mortgage:
			total -= int(lot.price * 0.5)

		for n in range(lot.level):
			total += int(lot.price * (0.50 + n * 0.16))

	return total

func ensure_marker():
	if marker != null or game.city == null:
		return

	marker = Node3D.new()
	game.city.add_child(marker)

	var cone = CylinderMesh.new()
	cone.top_radius = 0.44
	cone.bottom_radius = 0.02
	cone.height = 0.72
	cone.radial_segments = 8

	var object = MeshInstance3D.new()
	object.mesh = cone

	var material = StandardMaterial3D.new()
	material.albedo_color = Color("#ffde51")
	material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	object.material_override = material
	object.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	marker.add_child(object)

func update_marker():
	if game.state.is_empty() or game.city == null:
		return

	ensure_marker()

	var id = game.state.order[game.state.turn]

	if not game.city.pawns.has(id):
		return

	marker.visible = game.state.phase != "finished"

	var pawn = game.city.pawns[id]

	marker.position = pawn.position + Vector3.UP * (
		2.25 + sin(timer * 4.0) * 0.16
	)

	marker.rotation.y += 0.025

func modal():
	return (
		deal_panel.visible
		or review_panel.visible
		or debt_panel.visible
		or end_panel.visible
	)

func setup(controller):
	game = controller
	layer = 4
	root_ui = Kit.screen(self)

	make_lobby()
	make_deals()
	make_debt()
	make_results()

	toast = Kit.card(root_ui, Kit.CREAM, 22, 14, 4)
	Kit.pin(toast, 0.5, 1.0, 0, -130)
	notice_label = Kit.label(toast, "", 22, Kit.INK, true)
	toast.hide()

	game.net.options_changed.connect(refresh_lobby)
	get_viewport().size_changed.connect(layout)
	layout()


func layout():
	Kit.fit_screen(root_ui)


func make_lobby():
	ready_panel = PanelContainer.new()
	root_ui.add_child(ready_panel)
	Kit.pin(ready_panel, 1.0, 0.5, -10, 0)
	ready_panel.custom_minimum_size.x = 420

	var v = Kit.vbox(ready_panel, 10)
	ready_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	var head = Kit.hbox(v)
	Kit.picture(head, "users", 38, Kit.PURPLE)
	Kit.label(head, "Комната", 28)
	ready_list = Kit.vbox(v, 6)

	var pieces = Kit.hbox(v, 8)
	for i in range(4):
		var b = Kit.tile(pieces, Kit.TOKENS[i], "", Kit.SAND, select_piece.bind(i), 0, 72)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ready_pieces.append(b)

	ready_button = Kit.button(v, "check", "Я готов", Kit.GREEN, toggle_ready)
	ready_panel.hide()


func select_piece(index):
	ready_value = false
	game.net.set_lobby_options(index, false)


func toggle_ready():
	ready_value = not ready_value
	var mine = multiplayer.get_unique_id()
	var piece = 0
	if game.net.lobby_options.has(mine):
		piece = game.net.lobby_options[mine].piece
	game.net.set_lobby_options(piece, ready_value)


func refresh_lobby():
	if game.playing or game.net.roster.is_empty():
		ready_panel.hide()
		return

	ready_panel.show()
	Kit.clear(ready_list)
	var mine = multiplayer.get_unique_id()

	for id in game.net.roster:
		var line = Kit.card(ready_list, Kit.WHITE, 14, 6)
		var r = Kit.hbox(line, 10)
		var options = game.net.lobby_options.get(id)
		Kit.picture(r, Kit.TOKENS[options.piece] if options else "user", 34, Kit.PURPLE)
		var title = Kit.label(r, game.net.roster[id], 20)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		var ok = options and options.ready
		Kit.picture(r, "check" if ok else "minus", 30, Kit.GREEN if ok else Kit.GREY)

	var my_piece = -1
	ready_value = false
	if game.net.lobby_options.has(mine):
		my_piece = game.net.lobby_options[mine].piece
		ready_value = game.net.lobby_options[mine].ready

	ready_button.text = "Не готов" if ready_value else "Я готов"
	Kit.paint(ready_button, Kit.RED if ready_value else Kit.GREEN)

	for i in range(4):
		var occupied = false
		for id in game.net.lobby_options:
			if id != mine and game.net.lobby_options[id].piece == i:
				occupied = true
		ready_pieces[i].disabled = occupied
		Kit.paint(ready_pieces[i], Kit.ORANGE if i == my_piece else Kit.SAND, 20, 7)

	if multiplayer.is_server():
		game.start_button.disabled = not game.net.everyone_ready()


func money_stepper(parent, mine):
	var r = Kit.hbox(parent, 8)
	r.alignment = BoxContainer.ALIGNMENT_CENTER
	Kit.tile(r, "minus", "", Kit.SAND, change_money.bind(mine, -50), 78, 62)
	var value = Kit.chip(r, "coin", "0", Kit.WHITE, Kit.ORANGE, 28)
	value.custom_minimum_size.x = 100
	Kit.tile(r, "plus", "", Kit.SAND, change_money.bind(mine, 50), 78, 62)
	return value


func change_money(mine, step):
	var owner = game.self_id if mine else current_target
	var limit = game.state.people[owner].cash
	if mine:
		first_money = clampi(first_money + step, 0, limit)
		first_money_label.text = str(first_money)
	else:
		second_money = clampi(second_money + step, 0, limit)
		second_money_label.text = str(second_money)


func deal_column(parent, title, color):
	var p = Kit.card(parent, color, 20, 10)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = Kit.vbox(p, 8)
	Kit.label(v, title, 24, Kit.INK, true)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(440, 230)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(scroll)
	var list = Kit.vbox(scroll, 6)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return [v, list]


func make_deals():
	deal_window = Kit.window(root_ui, "deal", "Сделка", Kit.PURPLE, 1000, close_deals)
	deal_panel = deal_window.root
	partner_row = Kit.hbox(deal_window.body, 10)

	var r = Kit.hbox(deal_window.body, 12)
	var left = deal_column(r, "Отдаю", Color("#ffdcd6"))
	var right = deal_column(r, "Получаю", Color("#d5f3dd"))
	first_list = left[1]
	second_list = right[1]
	first_money_label = money_stepper(left[0], true)
	second_money_label = money_stepper(right[0], false)

	offer_button = Kit.button(deal_window.body, "check", "Отправить", Kit.GREEN, submit_deal)

	var w = Kit.window(root_ui, "deal", "Предложение сделки", Kit.PURPLE, 880)
	review_panel = w.root
	review_box = Kit.hbox(w.body, 12)
	waiting_label = Kit.label(w.body, "Ждём ответа партнёра…", 22, Kit.INK, true)
	var actions = Kit.hbox(w.body, 12)
	accept_button = Kit.button(actions, "check", "Принять", Kit.GREEN, accept_deal)
	counter_button = Kit.button(actions, "deal", "Изменить", Kit.BLUE, counter_deal)
	decline_button = Kit.button(actions, "close", "Отказать", Kit.RED, decline_deal)
	for b in [accept_button, counter_button, decline_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func close_deals():
	deal_panel.hide()

	if counter_mode:
		review_panel.show()

	counter_mode = false


func open_deals():
	if game.state.is_empty():
		return

	if game.animation_lock > 0.0:
		return

	if game.party.rolling or game.party.remote_rolling:
		return

	if not game.state.deal.is_empty():
		refresh_deal()
		return

	if game.state.order[game.state.turn] != game.self_id:
		notify("Сделки — только в свой ход")
		return

	if game.state.phase not in ["roll", "end"]:
		notify("Сначала завершите текущее действие")
		return

	game.reset_fingers()

	game.catalog.hide()
	game.stats.hide()
	game.emotions_panel.hide()
	game.settings_panel.hide()

	counter_mode = false
	offer_button.text = "Отправить"
	targets.clear()

	for id in game.state.order:
		if id != game.self_id and game.state.people[id].alive:
			targets.append(id)

	if targets.is_empty():
		return

	target_changed(0)
	deal_panel.show()


func show_partners():
	Kit.clear(partner_row)
	for i in range(targets.size()):
		var id = targets[i]
		var p = game.state.people[id]
		var b = Kit.button(partner_row, Kit.TOKENS[p.piece % 4], p.name.left(12) + "  " + str(p.cash),
			Kit.ORANGE if id == current_target else Kit.SAND, target_changed.bind(i), 0, 62, 19)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


func target_changed(index):
	if index < 0 or index >= targets.size():
		return

	current_target = targets[index]
	show_partners()
	populate_properties()


func property_toggle(parent, i):
	var lot = game.state.lots[i]
	var title = game.Economy.TITLES[i] + "   ★" + str(lot.level)
	if lot.mortgage:
		title += " (залог)"
	var b = Kit.button(parent, "city", title, Kit.WHITE, Callable(), 0, 62, 19)
	b.toggle_mode = true
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	var tint = game.CityScript.Palette[int(i / 4.0)]
	for key in ["icon_normal_color", "icon_hover_color", "icon_focus_color"]:
		b.add_theme_color_override(key, tint)
	b.toggled.connect(func(on):
		Kit.paint(b, Kit.BLUE if on else Kit.WHITE)
		b.icon = Kit.icon("check" if on else "city")
		if not on:
			for key in ["icon_normal_color", "icon_hover_color", "icon_focus_color"]:
				b.add_theme_color_override(key, tint))
	return b


func populate_properties():
	Kit.clear(first_list)
	Kit.clear(second_list)

	first_checks.clear()
	second_checks.clear()

	first_money = 0
	second_money = 0
	first_money_label.text = "0"
	second_money_label.text = "0"

	for i in range(game.state.lots.size()):
		var property_data = game.state.lots[i]

		if i % 4 == 0:
			continue

		if property_data.owner == game.self_id:
			first_checks[i] = property_toggle(first_list, i)
		elif property_data.owner == current_target:
			second_checks[i] = property_toggle(second_list, i)

	if first_checks.is_empty():
		Kit.label(first_list, "Пока нет зданий", 20, Kit.GREY, true)

	if second_checks.is_empty():
		Kit.label(second_list, "Пока нет зданий", 20, Kit.GREY, true)


func submit_deal():
	var give = []
	var take = []

	for i in first_checks:
		if first_checks[i].button_pressed:
			give.append(i)

	for i in second_checks:
		if second_checks[i].button_pressed:
			take.append(i)

	if give.is_empty() and take.is_empty():
		if first_money == second_money:
			notify("Выберите здание или сумму")
			return

	var data = {
		"target": current_target,
		"give": give,
		"take": take,
		"give_cash": first_money,
		"take_cash": second_money
	}

	var cmd = "counter_deal" if counter_mode else "create_deal"

	deal_panel.hide()
	counter_mode = false

	game.send(cmd, data)


func deal_side(id, items, money):
	var p = Kit.card(review_box, Kit.WHITE, 20, 12)
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var v = Kit.vbox(p, 6)
	var head = Kit.hbox(v, 10)
	Kit.picture(head, Kit.TOKENS[game.state.people[id].piece % 4], 36, Kit.PURPLE)
	Kit.label(head, game.state.people[id].name + " отдаёт", 21)
	Kit.chip(v, "coin", str(money), Kit.SAND, Kit.ORANGE, 30)
	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(380, 190)
	v.add_child(scroll)
	var list = Kit.vbox(scroll, 4)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for i in items:
		var lot = game.state.lots[i]
		var r = Kit.hbox(list, 8)
		Kit.picture(r, "lock" if lot.mortgage else "city", 28, game.CityScript.Palette[int(i / 4.0)])
		Kit.label(r, game.Economy.TITLES[i] + "   ★" + str(lot.level), 20)


func refresh_deal():
	if game.state.deal.is_empty():
		review_panel.hide()
		return

	var d = game.state.deal

	if game.self_id != d.first and game.self_id != d.second:
		review_panel.hide()
		return

	if deal_panel.visible:
		return

	Kit.clear(review_box)
	deal_side(d.first, d.give, d.give_cash)
	Kit.picture(review_box, "deal", 48, Kit.PURPLE)
	deal_side(d.second, d.take, d.take_cash)

	waiting_label.visible = game.self_id == d.first
	decline_button.text = "Отменить" if game.self_id == d.first else "Отказать"
	accept_button.visible = game.self_id == d.second
	counter_button.visible = game.self_id == d.second
	review_panel.show()


func counter_deal():
	if game.state.deal.is_empty():
		return

	var d = game.state.deal

	current_target = d.first
	counter_mode = true
	targets = [current_target]

	show_partners()
	populate_properties()

	for i in d.take:
		if first_checks.has(i):
			first_checks[i].button_pressed = true

	for i in d.give:
		if second_checks.has(i):
			second_checks[i].button_pressed = true

	first_money = d.take_cash
	second_money = d.give_cash
	first_money_label.text = str(first_money)
	second_money_label.text = str(second_money)

	offer_button.text = "Встречное предложение"

	review_panel.hide()
	deal_panel.show()


func make_debt():
	var w = Kit.window(root_ui, "bell", "Долг", Kit.RED, 760)
	debt_panel = w.root
	debt_box = Kit.hbox(w.body, 12)
	Kit.label(w.body, "Продайте улучшения или заложите здания", 20, Kit.INK, true)
	var r = Kit.hbox(w.body, 12)
	for b in [Kit.button(r, "city", "Здания", Kit.BLUE, open_assets),
			Kit.button(r, "coin", "Погасить", Kit.GREEN, pay_debt),
			Kit.button(r, "close", "Банкрот", Kit.RED, bankrupt)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL


# Открываем каталог сразу на своём здании.
func open_assets():
	debt_panel.hide()
	for i in range(game.state.lots.size()):
		if game.state.lots[i].owner == game.self_id:
			game.selected = i
			break
	game.catalog.show()
	game.refresh_catalog()


func refresh_debt():
	if game.state.debt.is_empty() or game.state.debt.player != game.self_id or game.catalog.visible:
		debt_panel.hide()
		return

	var debt = game.state.debt
	var cash = game.state.people[game.self_id].cash
	var key = str(debt.amount) + "/" + str(cash)

	if key != debt_key:
		debt_key = key
		Kit.clear(debt_box)
		Kit.stat(debt_box, "bell", str(debt.amount), "нужно выплатить", Kit.RED, 250)
		Kit.stat(debt_box, "coin", str(cash), "у вас сейчас", Kit.ORANGE, 250)

	debt_panel.show()


func make_results():
	var w = Kit.window(root_ui, "trophy", "Итоги партии", Kit.ORANGE, 880)
	end_panel = w.root
	end_box = Kit.vbox(w.body, 8)
	Kit.button(w.body, "home", "В главное меню", Kit.GREEN, game.return_menu)


func show_results():
	if last_result:
		return

	last_result = true

	deal_panel.hide()
	review_panel.hide()
	debt_panel.hide()
	game.catalog.hide()
	game.stats.hide()
	game.event_panel.hide()

	Kit.clear(end_box)
	Kit.label(end_box, game.state.message + "  •  раундов: " + str(game.state.round), 24, Kit.INK, true)

	var ranking = game.state.order.duplicate()
	ranking.sort_custom(func(a, b):
		var pa = game.state.people[a]
		var pb = game.state.people[b]
		if pa.alive != pb.alive:
			return pa.alive
		return calculate_wealth(a) > calculate_wealth(b))

	var place = 0
	for id in ranking:
		place += 1
		var p = game.state.people[id]
		var count = 0

		for lot in game.state.lots:
			if lot.owner == id:
				count += 1

		var line = Kit.card(end_box, Color("#ffe27a") if place == 1 else Kit.WHITE, 18, 8)
		var r = Kit.hbox(line, 14)
		Kit.label(r, str(place), 34).custom_minimum_size.x = 34
		game.badge(r, id, 48)
		var title = Kit.label(r, p.name, 23)
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		title.clip_text = true
		for entry in [["trophy", str(calculate_wealth(id)), Kit.PURPLE], ["home", str(count), Kit.BLUE], ["coin", str(p.income), Kit.ORANGE]]:
			Kit.picture(r, entry[0], 30, entry[2])
			Kit.label(r, entry[1], 23).custom_minimum_size.x = 80

	end_panel.show()

	if game.living != null:
		game.living.firework(Vector3(-8, 12, 0))
		game.living.firework(Vector3(8, 12, 0))


func notify(value):
	notice_label.text = value
	Kit.pin(toast, 0.5, 1.0, 0, -130)
	toast.show()
	notice_time = 2.8


func refresh():
	if game.state.is_empty():
		return

	ready_panel.hide()

	if game.state.phase == "finished":
		show_results()
		return

	refresh_deal()
	refresh_debt()


func _process(delta):
	timer += delta

	if notice_time > 0:
		notice_time -= delta

		if notice_time <= 0:
			toast.hide()

	if not game.playing:
		return

	update_marker()

	if not game.state.debt.is_empty():
		refresh_debt()

	if game.local and game.state.phase != "finished":
		autosave_time += delta

		if autosave_time >= 25.0:
			autosave_time = 0.0

			if not game.party.rolling:
				game.save_game()
