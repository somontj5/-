from pathlib import Path
import re
import textwrap

ROOT = Path("project")


def read(name):
    path = ROOT / name
    if not path.is_file():
        raise FileNotFoundError(f"Missing generated file: {path}")
    return path.read_text(encoding="utf-8")


def write(name, data):
    path = ROOT / name
    path.write_text(data.rstrip() + "\n", encoding="utf-8")
    print("Updated:", path)


def block(data):
    return textwrap.dedent(data).strip("\n") + "\n"


def patch(data, old, new, description):
    if old not in data:
        raise RuntimeError(
            f"Release patch incompatible: {description}"
        )
    return data.replace(old, new, 1)


def function(data, name, replacement):
    pattern = (
        rf"(?ms)^func {re.escape(name)}\([^\n]*\).*?\n"
        rf".*?(?=^func |^@rpc|\Z)"
    )

    result, count = re.subn(
        pattern,
        lambda _: block(replacement) + "\n",
        data,
        count=1,
    )

    if count != 1:
        raise RuntimeError(f"Function not found: {name}")

    return result


print("=" * 60)
print("MILLION CITY 3D — RELEASE CANDIDATE 1.0")
print("=" * 60)

main = read("Main.gd")
eco = read("Economy.gd")
net = read("Network.gd")
city = read("City.gd")
living = read("LivingCity.gd")
physics = read("PartyPhysics.gd")
project = read("project.godot")
presets = read("export_presets.cfg")

if "PartyPhysicsScript" not in main:
    raise RuntimeError("party_physics.py must run before release.py")

if "ReleaseUI" in main:
    raise RuntimeError("Release update already applied")

project = re.sub(
    r'(?m)^config/version=.*$',
    'config/version="1.0.0-rc1"',
    project,
)

if "textures/vram_compression/import_etc2_astc=" not in project:
    project = project.replace(
        "[rendering]",
        "[rendering]\ntextures/vram_compression/import_etc2_astc=true",
    )
else:
    project = re.sub(
        r"(?m)^textures/vram_compression/import_etc2_astc=.*$",
        "textures/vram_compression/import_etc2_astc=true",
        project,
    )

project = project.replace(
    'window/stretch/aspect="keep"',
    'window/stretch/aspect="expand"',
)

presets = re.sub(
    r"(?m)^version/code=.*$",
    "version/code=100",
    presets,
)

presets = re.sub(
    r'(?m)^version/name=.*$',
    'version/name="1.0.0-rc1"',
    presets,
)

write("project.godot", project)
write("export_presets.cfg", presets)

# ----------------------------------------------------------
# Economy: multi-property negotiations and debt management
# ----------------------------------------------------------

eco = patch(
    eco,
    '"version": 3,',
    '"version": 100,\n'
    '\t\t"debt": {},\n'
    '\t\t"deal": {},',
    "new economy fields",
)

eco = function(
    eco,
    "charge",
    r'''
func charge(id, amount, receiver = 0):
	var available = s.people[id].cash
	var paid = mini(amount, available)

	if paid > 0:
		debit(id, paid)

		if receiver != 0:
			credit(receiver, paid)

	var remaining = amount - paid

	if remaining <= 0:
		return

	s.debt = {
		"player": id,
		"receiver": receiver,
		"amount": remaining
	}

	s.phase = "debt"
	note("Задолженность: " + str(remaining) + ". Продайте улучшения или оформите залог.")
''',
)

eco = patch(
    eco,
    '''\tif s.phase == "finished" or not s.people[id].alive:
		return''',
    '''\tif s.phase == "finished" or not s.people[id].alive:
		return

	if not s.debt.is_empty():
		debt_command(id, cmd, data)
		return

	if not s.deal.is_empty():
		deal_command(id, cmd, data)
		return

	if cmd == "create_deal":
		if id == active() and s.trade.is_empty():
			if s.phase == "roll" or s.phase == "end":
				create_deal(id, data)
		return''',
    "transaction interception",
)

eco += block(r'''


func debt_command(id, cmd, data):
	if s.debt.is_empty():
		return

	if s.debt.player != id:
		return

	if cmd == "sell_level" or cmd == "mortgage":
		var i = int(data.get("lot", -1))
		property_action(id, cmd, i)
		return

	if cmd == "declare_bankruptcy":
		s.debt = {}
		bankruptcy(id)
		advance()
		return

	if cmd != "pay_debt":
		return

	var debt = s.debt
	var amount = mini(s.people[id].cash, debt.amount)

	if amount <= 0:
		note("Сначала получите деньги от продажи или залога.")
		return

	debit(id, amount)

	if debt.receiver != 0:
		if s.people.has(debt.receiver):
			if s.people[debt.receiver].alive:
				credit(debt.receiver, amount)

	debt.amount -= amount

	if debt.amount <= 0:
		s.debt = {}
		s.phase = "end"
		note("Задолженность полностью погашена.")
	else:
		note("Осталось погасить: " + str(debt.amount))


func clean_properties(owner, offered):
	if typeof(offered) != TYPE_ARRAY:
		return null

	if offered.size() > 24:
		return null

	var result = []

	for value in offered:
		if typeof(value) != TYPE_INT:
			return null

		var i = int(value)

		if not valid(i):
			return null

		if result.has(i):
			return null

		if s.lots[i].owner != owner:
			return null

		result.append(i)

	return result


func validate_deal(first, second, data):
	if first == second:
		return {}

	if not s.people.has(first) or not s.people.has(second):
		return {}

	if not s.people[first].alive or not s.people[second].alive:
		return {}

	var first_lots = clean_properties(
		first,
		data.get("give", [])
	)

	var second_lots = clean_properties(
		second,
		data.get("take", [])
	)

	if first_lots == null or second_lots == null:
		return {}

	var first_cash = int(data.get("give_cash", 0))
	var second_cash = int(data.get("take_cash", 0))

	if first_cash < 0 or second_cash < 0:
		return {}

	if first_cash > s.people[first].cash:
		return {}

	if second_cash > s.people[second].cash:
		return {}

	if first_lots.is_empty() and second_lots.is_empty():
		if first_cash == second_cash:
			return {}

	return {
		"first": first,
		"second": second,
		"give": first_lots,
		"take": second_lots,
		"give_cash": first_cash,
		"take_cash": second_cash
	}


func create_deal(id, data):
	var target = int(data.get("target", 0))
	var result = validate_deal(id, target, data)

	if result.is_empty():
		note("Проверьте выбранное имущество и суммы.")
		return

	s.deal = result

	note(
		s.people[id].name
		+ " предлагает сделку игроку "
		+ s.people[target].name
	)


func deal_command(id, cmd, data):
	var offer = s.deal

	if id != offer.first and id != offer.second:
		return

	if cmd == "decline_deal":
		s.deal = {}
		note("Переговоры завершены без сделки.")
		return

	if id != offer.second:
		return

	if cmd == "counter_deal":
		var next = validate_deal(id, offer.first, data)

		if next.is_empty():
			note("Некорректное встречное предложение.")
			return

		s.deal = next
		note("Получено встречное предложение.")
		return

	if cmd != "accept_deal":
		return

	var verified = validate_deal(
		offer.first,
		offer.second,
		offer
	)

	if verified.is_empty():
		s.deal = {}
		note("Условия сделки изменились. Сделка отменена.")
		return

	var first = verified.first
	var second = verified.second

	debit(first, verified.give_cash)
	debit(second, verified.take_cash)

	credit(first, verified.take_cash)
	credit(second, verified.give_cash)

	for i in verified.give:
		s.lots[i].owner = second

	for i in verified.take:
		s.lots[i].owner = first

	s.deal = {}

	note("Сделка успешно заключена!")


func wealth(id):
	if not s.people.has(id):
		return 0

	var total = s.people[id].cash

	for i in range(s.lots.size()):
		var lot = s.lots[i]

		if lot.owner != id:
			continue

		total += lot.price

		if lot.mortgage:
			total -= int(lot.price * 0.5)

		for level in range(lot.level):
			total += int(lot.price * (0.50 + level * 0.16))

	if not s.debt.is_empty() and s.debt.player == id:
		total -= s.debt.amount

	return total
''')

eco = patch(
    eco,
    '''\tbankruptcy(id)

	if s.phase == "auction":''',
    '''\ts.deal = {}

	if not s.debt.is_empty():
		if s.debt.player == id:
			s.debt = {}
		elif s.debt.receiver == id:
			s.debt.receiver = 0

	bankruptcy(id)

	if s.phase == "auction":''',
    "disconnect while negotiating",
)

write("Economy.gd", eco)

# ----------------------------------------------------------
# Network lobby and secure deal parameter validation
# ----------------------------------------------------------

net = patch(
    net,
    "var roster = {}",
    """var roster = {}
var lobby_options = {}
const PROTOCOL_VERSION = 100
signal options_changed""",
    "lobby fields",
)

net = patch(
    net,
    "roster = {1: nickname}",
    """roster = {1: nickname}
	lobby_options = {
		1: {"piece": 0, "ready": false}
	}""",
    "host lobby settings",
)

net = net.replace(
    "register.rpc_id(1, nickname)",
    "register.rpc_id(1, nickname, PROTOCOL_VERSION)",
)

net = net.replace(
    "func register(player_name: String):",
    "func register(player_name: String, protocol: int):",
)

net = patch(
    net,
    """\tif started or roster.size() >= 4:
		multiplayer.multiplayer_peer.disconnect_peer(id)""",
    """\tif started or roster.size() >= 4 or protocol != PROTOCOL_VERSION:
		multiplayer.multiplayer_peer.disconnect_peer(id)""",
    "protocol check",
)

net = patch(
    net,
    """\troster[id] = player_name.left(16)
	update_roster.rpc(roster)""",
    """\troster[id] = player_name.left(16)

	var free_piece = 0

	for candidate in range(4):
		var occupied = false

		for other in lobby_options:
			if lobby_options[other].piece == candidate:
				occupied = true

		if not occupied:
			free_piece = candidate
			break

	lobby_options[id] = {
		"piece": free_piece,
		"ready": false
	}

	update_roster.rpc(roster)
	broadcast_options()""",
    "free pawn assignment",
)

net = patch(
    net,
    "\troster.erase(id)\n",
    """\troster.erase(id)
	lobby_options.erase(id)
	broadcast_options()
""",
    "remove lobby options",
)

net = patch(
    net,
    '''for key in ["lot", "price", "power", "angle", "bench"]:''',
    '''for key in [
		"lot", "price", "power", "angle", "bench",
		"target", "give_cash", "take_cash"
	]:''',
    "deal integer parameters",
)

net = patch(
    net,
    "\trequest_received.emit(id, cmd, clean)\n",
    """\tfor key in ["give", "take"]:
		if data.has(key) and typeof(data[key]) == TYPE_ARRAY:
			if data[key].size() > 24:
				return

			var properties = []

			for value in data[key]:
				if typeof(value) != TYPE_INT:
					return

				if value < 0 or value >= 32:
					return

				properties.append(value)

			clean[key] = properties

	request_received.emit(id, cmd, clean)
""",
    "deal array parameters",
)

net += block(r'''


func set_lobby_options(piece, ready_state):
	if started:
		return

	if multiplayer.is_server():
		apply_lobby_options(1, piece, ready_state)
	else:
		request_lobby_options.rpc_id(1, piece, ready_state)


@rpc("any_peer", "call_remote", "reliable")
func request_lobby_options(piece: int, ready_state: bool):
	if not multiplayer.is_server() or started:
		return

	var id = multiplayer.get_remote_sender_id()
	apply_lobby_options(id, piece, ready_state)


func apply_lobby_options(id, piece, ready_state):
	if not roster.has(id):
		return

	if piece < 0 or piece >= 4:
		return

	for other in lobby_options:
		if other != id and lobby_options[other].piece == piece:
			broadcast_options()
			return

	lobby_options[id] = {
		"piece": piece,
		"ready": ready_state
	}

	broadcast_options()


func broadcast_options():
	if not multiplayer.is_server():
		return

	receive_options.rpc(lobby_options)
	options_changed.emit()


@rpc("authority", "call_remote", "reliable")
func receive_options(options: Dictionary):
	lobby_options = options
	options_changed.emit()


func everyone_ready():
	if roster.size() < 2:
		return false

	for id in roster:
		if not lobby_options.has(id):
			return false

		if not lobby_options[id].ready:
			return false

	return true
''')

write("Network.gd", net)

# ----------------------------------------------------------
# Release user interface
# ----------------------------------------------------------

release_ui = block(r'''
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
''')

write("ReleaseUI.gd", release_ui)

# ----------------------------------------------------------
# Connect release UI and fix local player switching.
# ----------------------------------------------------------

main = patch(
    main,
    'const PartyPhysicsScript = preload("res://PartyPhysics.gd")',
    '''const PartyPhysicsScript = preload("res://PartyPhysics.gd")
const ReleaseUI = preload("res://ReleaseUI.gd")''',
    "release module preload",
)

main = patch(
    main,
    "var living\n",
    "var release_ui\nvar living\n",
    "release interface variable",
)

main = patch(
    main,
    "\tmake_party_interface()\n",
    """\tmake_party_interface()

	release_ui = ReleaseUI.new()
	add_child(release_ui)
	release_ui.setup(self)
""",
    "release UI initialization",
)

main = main.replace(
    'const SAVE = "user://millioncity_v3.save"',
    'const SAVE = "user://millioncity_release_100.save"',
)

main = main.replace(
    'data.get("version", 0) != 3',
    'data.get("version", 0) != 100',
)

main = main.replace(
    "PARTY & PHYSICS 0.5",
    "RELEASE CANDIDATE 1.0",
)

main = patch(
    main,
    """\t\telif not state.trade.is_empty():
			self_id = state.trade.seller""",
    """\t\telif not state.deal.is_empty():
			self_id = state.deal.second

		elif not state.debt.is_empty():
			self_id = state.debt.player

		elif not state.trade.is_empty():
			self_id = state.trade.seller""",
    "local negotiation ownership",
)

main = patch(
    main,
    """\tupdate_world_labels()
	refresh_ui()
	update_layout()""",
    """\tupdate_world_labels()
	refresh_ui()
	update_layout()

	if release_ui != null:
		release_ui.refresh()""",
    "release interface refresh",
)

main = patch(
    main,
    """\tif settings_panel.visible:
		axis = Vector2.ZERO""",
    """\tif settings_panel.visible:
		axis = Vector2.ZERO

	if release_ui != null and release_ui.modal():
		axis = Vector2.ZERO""",
    "modal movement prevention",
)

main = patch(
    main,
    """\tif not playing or catalog.visible or stats.visible or emotions_panel.visible:
		return""",
    """\tif not playing or catalog.visible or stats.visible or emotions_panel.visible:
		return

	if release_ui != null and release_ui.modal():
		return""",
    "modal input prevention",
)

main = patch(
    main,
    """\tif party.rolling:
		return

	if cmd == "roll":""",
    """\tif party.rolling:
		return

	if cmd == "roll":
		if not eco.s.deal.is_empty() or not eco.s.debt.is_empty():
			return""",
    "block physics during deal",
)

main = patch(
    main,
    """\tif local_roll_pending:
		return false""",
    """\tif local_roll_pending:
		return false

	if not state.deal.is_empty() or not state.debt.is_empty():
		return false""",
    "avoid rolling during negotiations",
)

main = function(
    main,
    "network_start",
    r'''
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
''',
)

main = patch(
    main,
    "start_button.disabled = net.roster.size() < 2",
    "start_button.disabled = not net.everyone_ready()",
    "network readiness",
)

main = patch(
    main,
    """\t\tif not catalog.visible and not stats.visible:
					if not emotions_panel.visible and not settings_panel.visible:""",
    """\t\tif not catalog.visible and not stats.visible:
					if not emotions_panel.visible and not settings_panel.visible:""",
    "touch handler compatibility",
) if (
    "\t\tif not catalog.visible and not stats.visible:\n"
    "\t\t\t\t\tif not emotions_panel.visible"
) in main else main

main = patch(
    main,
    """\tvar chosen = party.pick_building(cam, screen_position)""",
    """\tif release_ui != null and release_ui.modal():
		return

	var chosen = party.pick_building(cam, screen_position)""",
    "property selection modal guard",
)

main = patch(
    main,
    """\tif party.rolling or party.remote_rolling:
		return

	if cmd == "roll":""",
    """\tif party.rolling or party.remote_rolling:
		return

	if cmd == "roll":""",
    "verify physics request handler",
)

main += block(r'''


func _notification(what):
	if what == NOTIFICATION_APPLICATION_PAUSED:
		if playing and local and eco != null:
			if party != null and not party.rolling:
				save_game()
''')

write("Main.gd", main)

# ----------------------------------------------------------
# Performance improvements
# ----------------------------------------------------------

living = living.replace(
    "var total = 2 if low else 8",
    "var total = 1 if low else 8",
)

living = living.replace(
    "var total = 12 if low else 25",
    "var total = 8 if low else 25",
)

living = living.replace(
    "var count = 3 if low else 9",
    "var count = 2 if low else 9",
)

living = living.replace(
    "if active_effect_count >= 72:",
    "if active_effect_count >= (28 if low else 72):",
)

write("LivingCity.gd", living)

city = city.replace(
    "l.visibility_range_end = 24.0 if low else 43.0",
    "l.visibility_range_end = 19.0 if low else 43.0",
)

write("City.gd", city)

# ----------------------------------------------------------
# Automated economic regression checks for GitHub Actions
# ----------------------------------------------------------

tests = block(r'''
extends SceneTree

const Economy = preload("res://Economy.gd")

var failures = 0


func check(condition, message):
	if condition:
		print("PASS: ", message)
	else:
		printerr("FAIL: ", message)
		failures += 1


func _initialize():
	var e = Economy.new()

	e.create(
		[1, 2, 3],
		{
			1: "Первый",
			2: "Второй",
			3: "Третий"
		}
	)

	check(e.s.people.size() == 3, "Three participants")
	check(e.s.lots.size() == 32, "Board size")
	check(e.s.people[1].cash == 2200, "Initial capital")

	e.roll(1, 1)

	check(e.s.phase == "buy", "Property purchase phase")

	e.action(1, "buy", {})

	check(e.s.lots[1].owner == 1, "Purchase succeeds")
	check(e.s.people[1].cash == 2085, "Purchase price")

	e.action(1, "build", {"lot": 1})

	check(e.s.lots[1].level == 1, "Construction")

	e.action(1, "sell_level", {"lot": 1})

	check(e.s.lots[1].level == 0, "Improvement sale")

	e.s.lots[2].owner = 2
	e.s.lots[3].owner = 1

	var money_before = (
		e.s.people[1].cash
		+ e.s.people[2].cash
	)

	e.action(1, "create_deal", {
		"target": 2,
		"give": [1, 3],
		"take": [2],
		"give_cash": 100,
		"take_cash": 50
	})

	check(not e.s.deal.is_empty(), "Create multi-property deal")

	e.action(2, "accept_deal", {})

	check(e.s.lots[1].owner == 2, "First property transferred")
	check(e.s.lots[3].owner == 2, "Second property transferred")
	check(e.s.lots[2].owner == 1, "Counterparty property transferred")

	var money_after = (
		e.s.people[1].cash
		+ e.s.people[2].cash
	)

	check(money_before == money_after, "Money conserved")

	e.action(1, "create_deal", {
		"target": 2,
		"give": [1],
		"take": [],
		"give_cash": 0,
		"take_cash": 0
	})

	check(e.s.deal.is_empty(), "Reject non-owned property")

	e.s.people[1].cash = 10

	e.charge(1, 100, 2)

	check(e.s.phase == "debt", "Debt management")
	check(e.s.debt.amount == 90, "Remaining debt")

	e.credit(1, 100)

	e.action(1, "pay_debt", {})

	check(e.s.debt.is_empty(), "Debt paid")
	check(e.s.people[1].alive, "Player remains active")

	e.event(1, 24)

	check(e.s.people[1].jail == 2, "Police event")
	check(e.s.people[1].pos == 8, "Jail destination")

	e.s.phase = "jail"
	e.s.people[1].free_cards = 1

	e.action(1, "jail_card", {})

	check(e.s.people[1].jail == 0, "Release card")
	check(e.s.phase == "roll", "Roll after release")

	e.s.people[1].pos = 4
	e.s.phase = "roll"

	e.roll(1, 1)

	e.action(1, "auction", {})

	check(e.s.phase == "auction", "Auction begins")

	e.action(1, "bid10", {})
	e.action(2, "pass", {})
	e.action(3, "pass", {})

	check(e.s.lots[5].owner == 1, "Auction winner")

	print("Economic regression failures: ", failures)

	quit(0 if failures == 0 else 1)
''')

write("ReleaseTests.gd", tests)

readme = read("README.txt")

readme += """

============================================================
ГОРОД МИЛЛИОНЕРОВ 3D
RELEASE CANDIDATE 1.0
============================================================

Проект Godot 4.3 для Android.

Состав обновления:
- многопредметные сделки;
- встречные предложения;
- двухсторонние денежные доплаты;
- проверка права собственности;
- задолженности и погашение долгов;
- индивидуальный выбор сетевой фишки;
- подтверждение готовности;
- сетевой протокол версии 100;
- указатель активной фишки;
- локальное автосохранение;
- отдельный экран результатов;
- проверки экономических правил.

Сетевая игра:

1. Создать общую локальную сеть.
2. Хозяину создать комнату.
3. Остальным участникам подключиться по IP.
4. Всем выбрать свободную фишку и подтвердить готовность.
5. Хозяину начать игру.

Все участники должны использовать одну версию приложения.

Сохранения предыдущих версий не импортируются автоматически.

Постоянная подпись доступна через GitHub Secrets.
Без настроенных ключей создаётся отладочный APK.

Подготовленная сборка требует проверки на реальных устройствах.
"""

write("README.txt", readme)

for name in [
    "Main.gd",
    "City.gd",
    "Economy.gd",
    "Network.gd",
    "LivingCity.gd",
    "PartyPhysics.gd",
    "ReleaseUI.gd",
    "ReleaseTests.gd",
    "Main.tscn",
    "project.godot",
    "export_presets.cfg",
]:
    path = ROOT / name

    if not path.is_file() or path.stat().st_size == 0:
        raise RuntimeError(f"Invalid generated file: {path}")

if "textures/vram_compression/import_etc2_astc=true" not in project:
    raise RuntimeError("ETC2/ASTC compression is missing")

print("=" * 60)
print("Release candidate generation complete")
print("Version: 1.0.0-rc1")
print("Build: 100")
print("Ready for Godot import and verification")
print("=" * 60)