extends CanvasLayer

const NAMES = [
	"Машинка",
	"Котёнок",
	"Ракета",
	"Корона"
]

var game
var deal_panel
var deal_button
var target_selector
var first_list
var second_list
var first_money
var second_money
var first_checks = {}
var second_checks = {}
var offer_button
var negotiation_info
var review_panel
var review_text
var accept_button
var counter_button
var debt_panel
var debt_text
var end_panel
var end_text
var marker
var ready_panel
var ready_text
var ready_button
var ready_piece
var ready_value = false
var counter_mode = false
var current_target = 0
var targets = []
var last_marker_id = -1
var timer = 0.0
var autosave_time = 0.0
var last_deal = {}
var last_result = false
var notice_label
var notice_time = 0.0


func setup(controller):
	game = controller
	layer = 4

	make_lobby()
	make_deals()
	make_debt()
	make_results()

	notice_label = game.text(self, "", 20)
	notice_label.hide()

	game.net.options_changed.connect(refresh_lobby)

	get_viewport().size_changed.connect(layout)
	layout()


func make_panel(size):
	var p = PanelContainer.new()
	p.theme = game.app_theme

	p.custom_minimum_size = size

	p.add_theme_stylebox_override(
		"panel",
		game.style(Color(0.055, 0.115, 0.225, 0.98), 24)
	)

	add_child(p)

	return p


func column(parent):
	var v = VBoxContainer.new()
	v.add_theme_constant_override("separation", 9)
	parent.add_child(v)
	return v


func make_lobby():
	ready_panel = make_panel(Vector2(325, 360))

	var v = column(ready_panel)

	game.text(v, "СЕТЕВАЯ КОМНАТА", 20)

	ready_text = game.text(v, "", 16)
	ready_text.custom_minimum_size = Vector2(285, 140)

	ready_piece = OptionButton.new()
	ready_piece.custom_minimum_size.y = 46

	for title in NAMES:
		ready_piece.add_item(title)

	ready_piece.item_selected.connect(select_piece)

	v.add_child(ready_piece)

	ready_button = game.button(
		v,
		"Я готов",
		toggle_ready
	)

	ready_panel.hide()


func select_piece(index):
	ready_value = false
	game.net.set_lobby_options(index, false)


func toggle_ready():
	ready_value = not ready_value

	game.net.set_lobby_options(
		ready_piece.selected,
		ready_value
	)


func refresh_lobby():
	if game.playing or game.net.roster.is_empty():
		ready_panel.hide()
		return

	ready_panel.show()

	var output = ""

	for id in game.net.roster:
		var name_text = game.net.roster[id].left(13)
		var status = "выбирает"

		if game.net.lobby_options.has(id):
			var options = game.net.lobby_options[id]

			status = NAMES[options.piece]

			if options.ready:
				status += " • готов"

		output += name_text + "\n"
		output += "  " + status + "\n"

	ready_text.text = output

	var mine = multiplayer.get_unique_id()

	if game.net.lobby_options.has(mine):
		var options = game.net.lobby_options[mine]

		ready_piece.select(options.piece)
		ready_value = options.ready

		ready_button.text = (
			"Отменить готовность"
			if ready_value
			else "Я готов"
		)

	for i in range(4):
		var occupied = false

		for id in game.net.lobby_options:
			if id != mine and game.net.lobby_options[id].piece == i:
				occupied = true

		ready_piece.set_item_disabled(i, occupied)

	if multiplayer.is_server():
		game.start_button.disabled = not game.net.everyone_ready()

	layout()


func make_deals():
	deal_button = game.button(
		self,
		"Сделки",
		open_deals,
		125
	)

	deal_button.hide()

	deal_panel = make_panel(Vector2(890, 590))

	var v = column(deal_panel)

	var title = game.text(v, "ЦЕНТР ПЕРЕГОВОРОВ", 26)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	target_selector = OptionButton.new()
	target_selector.custom_minimum_size.y = 44
	target_selector.item_selected.connect(target_changed)

	v.add_child(target_selector)

	negotiation_info = game.text(v, "", 16)

	var r = game.row(v)

	var first = column(r)
	var second = column(r)

	game.text(first, "Я ОТДАЮ", 20)
	game.text(second, "Я ПОЛУЧАЮ", 20)

	var first_scroll = ScrollContainer.new()
	first_scroll.custom_minimum_size = Vector2(415, 240)

	first.add_child(first_scroll)
	first_list = column(first_scroll)

	var second_scroll = ScrollContainer.new()
	second_scroll.custom_minimum_size = Vector2(415, 240)

	second.add_child(second_scroll)
	second_list = column(second_scroll)

	first_money = SpinBox.new()
	first_money.min_value = 0
	first_money.max_value = 1000000
	first_money.step = 1
	first_money.custom_minimum_size.y = 46

	first.add_child(first_money)

	second_money = SpinBox.new()
	second_money.min_value = 0
	second_money.max_value = 1000000
	second_money.step = 1
	second_money.custom_minimum_size.y = 46

	second.add_child(second_money)

	var footer = game.row(v)

	game.button(footer, "Закрыть", close_deals, 180)

	offer_button = game.button(
		footer,
		"Отправить предложение",
		submit_deal,
		320
	)

	deal_panel.hide()

	review_panel = make_panel(Vector2(720, 535))

	var review = column(review_panel)

	var heading = game.text(review, "ПРЕДЛОЖЕНИЕ СДЕЛКИ", 24)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	var scroll = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(670, 350)

	review.add_child(scroll)

	review_text = game.text(scroll, "", 18)
	review_text.custom_minimum_size.x = 630
	review_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var actions = game.row(review)

	accept_button = game.button(
		actions,
		"Принять",
		accept_deal,
		150
	)

	counter_button = game.button(
		actions,
		"Изменить",
		counter_deal,
		150
	)

	game.button(actions, "Отказать", decline_deal, 150)

	review_panel.hide()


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
		notify("Предложение можно сделать во время своего хода.")
		return

	if game.state.phase not in ["roll", "end"]:
		notify("Сначала завершите текущее действие.")
		return

	game.reset_fingers()

	game.catalog.hide()
	game.stats.hide()
	game.emotions_panel.hide()
	game.settings_panel.hide()

	counter_mode = false
	offer_button.text = "Отправить предложение"

	target_selector.disabled = false
	target_selector.clear()
	targets.clear()

	for id in game.state.order:
		if id != game.self_id and game.state.people[id].alive:
			targets.append(id)
			target_selector.add_item(game.state.people[id].name)

	if targets.is_empty():
		return

	target_selector.select(0)
	target_changed(0)

	deal_panel.show()
	layout()


func target_changed(index):
	if index < 0 or index >= targets.size():
		return

	current_target = targets[index]
	populate_properties()


func clear_list(parent):
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()


func populate_properties():
	clear_list(first_list)
	clear_list(second_list)

	first_checks.clear()
	second_checks.clear()

	var mine = game.state.people[game.self_id]
	var other = game.state.people[current_target]

	first_money.max_value = mine.cash
	second_money.max_value = other.cash

	first_money.value = 0
	second_money.value = 0

	negotiation_info.text = (
		"Ваш баланс: " + str(mine.cash)
		+ "     Баланс партнёра: " + str(other.cash)
	)

	for i in range(game.state.lots.size()):
		var property_data = game.state.lots[i]

		if i % 4 == 0:
			continue

		if property_data.owner != game.self_id and property_data.owner != current_target:
			continue

		var checkbox = CheckBox.new()

		checkbox.text = (
			game.Economy.TITLES[i]
			+ " • ур. " + str(property_data.level)
		)

		if property_data.mortgage:
			checkbox.text += " • залог"

		checkbox.custom_minimum_size = Vector2(375, 39)
		checkbox.add_theme_font_size_override("font_size", 16)

		if property_data.owner == game.self_id:
			first_list.add_child(checkbox)
			first_checks[i] = checkbox
		else:
			second_list.add_child(checkbox)
			second_checks[i] = checkbox

	if first_checks.is_empty():
		game.text(first_list, "Нет недвижимости", 17)

	if second_checks.is_empty():
		game.text(second_list, "Нет недвижимости", 17)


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
		if first_money.value == second_money.value:
			notify("Выберите имущество или измените сумму.")
			return

	var data = {
		"target": current_target,
		"give": give,
		"take": take,
		"give_cash": int(first_money.value),
		"take_cash": int(second_money.value)
	}

	var cmd = "counter_deal" if counter_mode else "create_deal"

	deal_panel.hide()
	counter_mode = false

	game.send(cmd, data)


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


func refresh_deal():
	if game.state.deal.is_empty():
		review_panel.hide()
		last_deal = {}
		return

	var d = game.state.deal

	if game.self_id != d.first and game.self_id != d.second:
		review_panel.hide()
		return

	if deal_panel.visible:
		return

	var first = game.state.people[d.first].name
	var second = game.state.people[d.second].name

	var result = first + " передаёт:\n"

	result += property_names(d.give)
	result += "Монеты: " + str(d.give_cash) + "\n\n"

	result += second + " передаёт:\n"
	result += property_names(d.take)
	result += "Монеты: " + str(d.take_cash)

	if game.self_id == d.first:
		result += "\n\nОжидание решения партнёра."

	review_text.text = result

	accept_button.visible = game.self_id == d.second
	counter_button.visible = game.self_id == d.second

	last_deal = d.duplicate(true)
	review_panel.show()


func accept_deal():
	game.send("accept_deal")


func decline_deal():
	game.send("decline_deal")


func counter_deal():
	if game.state.deal.is_empty():
		return

	var d = game.state.deal

	current_target = d.first
	counter_mode = true

	targets = [current_target]

	target_selector.clear()
	target_selector.add_item(game.state.people[current_target].name)
	target_selector.select(0)
	target_selector.disabled = true

	populate_properties()

	for i in d.take:
		if first_checks.has(i):
			first_checks[i].button_pressed = true

	for i in d.give:
		if second_checks.has(i):
			second_checks[i].button_pressed = true

	first_money.value = d.take_cash
	second_money.value = d.give_cash

	offer_button.text = "Встречное предложение"

	review_panel.hide()
	deal_panel.show()


func make_debt():
	debt_panel = make_panel(Vector2(620, 245))

	var v = column(debt_panel)

	game.text(v, "ЗАДОЛЖЕННОСТЬ", 24)

	debt_text = game.text(v, "", 18)
	debt_text.custom_minimum_size = Vector2(570, 95)
	debt_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	var r = game.row(v)

	game.button(r, "Имущество", open_assets, 150)
	game.button(r, "Погасить", pay_debt, 140)
	game.button(r, "Банкротство", bankrupt, 165)

	debt_panel.hide()


func open_assets():
	debt_panel.hide()
	game.catalog.show()
	game.refresh_catalog()


func pay_debt():
	game.send("pay_debt")


func bankrupt():
	game.send("declare_bankruptcy")


func refresh_debt():
	if game.state.debt.is_empty():
		debt_panel.hide()
		return

	var debt = game.state.debt

	if debt.player != game.self_id:
		debt_panel.hide()
		return

	if game.catalog.visible:
		debt_panel.hide()
		return

	debt_text.text = (
		"Необходимо выплатить: " + str(debt.amount)
		+ "\nБаланс: " + str(game.state.people[game.self_id].cash)
		+ "\nПродайте улучшения или заложите имущество."
	)

	debt_panel.show()


func make_results():
	end_panel = make_panel(Vector2(740, 520))

	var v = column(end_panel)

	var title = game.text(v, "ИТОГИ ПАРТИИ", 31)

	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	end_text = game.text(v, "", 19)
	end_text.custom_minimum_size = Vector2(690, 350)
	end_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

	game.button(v, "Вернуться в главное меню", game.return_menu)

	end_panel.hide()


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


func show_results():
	if last_result:
		return

	last_result = true

	deal_panel.hide()
	review_panel.hide()
	debt_panel.hide()

	var output = game.state.message + "\n\n"

	output += "Количество раундов: " + str(game.state.round)
	output += "\n\n"

	for id in game.state.order:
		var p = game.state.people[id]
		var count = 0

		for lot in game.state.lots:
			if lot.owner == id:
				count += 1

		output += p.name + "\n"
		output += "Капитал: " + str(calculate_wealth(id))
		output += " • Объектов: " + str(count)
		output += " • Доходы: " + str(p.income)
		output += "\n\n"

	end_text.text = output
	end_panel.show()

	if game.living != null:
		game.living.firework(Vector3(-8, 12, 0))
		game.living.firework(Vector3(8, 12, 0))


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


func notify(value):
	notice_label.text = value
	notice_label.show()
	notice_time = 2.8


func refresh():
	if game.state.is_empty():
		return

	ready_panel.hide()

	if game.state.phase == "finished":
		deal_button.hide()
		show_results()
		return

	deal_button.visible = true

	refresh_deal()
	refresh_debt()

	layout()


func modal():
	return (
		deal_panel.visible
		or review_panel.visible
		or debt_panel.visible
		or end_panel.visible
	)


func layout():
	var size = get_viewport().get_visible_rect().size

	ready_panel.position = Vector2(
		size.x - 350.0,
		maxf(20.0, (size.y - 360.0) * 0.5)
	)

	deal_panel.position = (size - Vector2(890, 590)) * 0.5

	review_panel.position = (size - Vector2(720, 535)) * 0.5

	debt_panel.position = (size - Vector2(620, 245)) * 0.5

	end_panel.position = (size - Vector2(740, 520)) * 0.5

	deal_button.position = Vector2(
		size.x - 158.0,
		size.y - 374.0
	)

	notice_label.position = Vector2(
		maxf(20.0, (size.x - 610.0) * 0.5),
		size.y - 130.0
	)


func _process(delta):
	timer += delta

	if notice_time > 0:
		notice_time -= delta

		if notice_time <= 0:
			notice_label.hide()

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
