extends RefCounted

const TITLES = [
	"Старт",
	"Мятная лавка",
	"Булочная Пончик",
	"Клубничное кафе",
	"Сюрприз",
	"Лазурная бухта",
	"Морской рынок",
	"Аквапарк Волна",
	"Городская тюрьма",
	"Студия Комета",
	"Парк улыбок",
	"Арена чемпионов",
	"Городская казна",
	"Музей чудес",
	"Золотая галерея",
	"Театр звёзд",
	"Парк отдыха",
	"Сад орхидей",
	"Башня природы",
	"Зелёный отель",
	"Фестиваль",
	"Город роботов",
	"Технопарк",
	"Космическая станция",
	"Полицейский участок",
	"Алмазный салон",
	"Дворец искусств",
	"Отель Облака",
	"Большая ярмарка",
	"Бриллиантовая башня",
	"Деловая столица",
	"Небесная корона"
]

const STAGES = [
	"Маленький магазин",
	"Жилой дом",
	"Торговый центр",
	"Бизнес-центр",
	"Гранд-отель",
	"Мегабашня"
]

const RENT = [0.14, 0.28, 0.48, 0.75, 1.10, 1.55]

var s = {}

func create(ids, names):
	var people = {}

	for id in ids:
		people[id] = {
			"name": names.get(id, "Игрок"),
			"cash": 2200,
			"pos": 0,
			"alive": true,
			"piece": ids.find(id),
			"income": 0,
			"expenses": 0,
			"jail": 0,
			"free_cards": 0
		}

	var lots = []

	for i in range(32):
		lots.append({
			"owner": 0,
			"level": 0,
			"mortgage": false,
			"price": 100 + int(i / 4.0) * 55 + (i % 4) * 15
		})

	s = {
		"version": 100,
		"debt": {},
		"deal": {},
		"city_fund": 0,
		"event_title": "",
		"event_number": 0,
		"teleport_id": 0,
		"order": ids.duplicate(),
		"people": people,
		"lots": lots,
		"turn": 0,
		"round": 1,
		"phase": "roll",
		"dice": 1,
		"roll_id": 0,
		"last_mover": 0,
		"trade": {},
		"auction": {},
		"history": [],
		"message": "Добро пожаловать в город!"
	}

func active():
	return s.order[s.turn]

func valid(i):
	return i >= 0 and i < 32 and i % 4 != 0

func note(text):
	s.message = text
	s.history.append(text)

	if s.history.size() > 40:
		s.history.pop_front()

func rent(i):
	var l = s.lots[i]

	if l.mortgage:
		return 0

	var total = int(l.price * RENT[l.level])
	var group = int(i / 4.0) * 4
	var complete = true

	for n in range(group + 1, group + 4):
		if s.lots[n].owner != l.owner or s.lots[n].mortgage:
			complete = false

	if complete and l.owner != 0:
		total = int(total * 1.35)

	return total

func cost(i):
	var l = s.lots[i]
	return int(l.price * (0.50 + 0.16 * l.level))

func credit(id, amount):
	s.people[id].cash += amount
	s.people[id].income += amount

func debit(id, amount):
	if amount < 0 or s.people[id].cash < amount:
		return false

	s.people[id].cash -= amount
	s.people[id].expenses += amount
	return true

func bankruptcy(id):
	var p = s.people[id]
	p.alive = false
	p.cash = 0

	for l in s.lots:
		if l.owner == id:
			l.owner = 0
			l.level = 0
			l.mortgage = false

	s.trade = {}
	note(p.name + " объявлен банкротом.")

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

func check_finish():
	var alive = []

	for id in s.order:
		if s.people[id].alive:
			alive.append(id)

	if alive.size() <= 1:
		s.phase = "finished"

		if alive.size() == 1:
			note("Победитель: " + s.people[alive[0]].name)
		else:
			note("Партия завершена.")

		return true

	return false

func advance():
	if check_finish():
		return

	s.trade = {}

	for i in range(s.order.size()):
		s.turn = (s.turn + 1) % s.order.size()

		if s.turn == 0:
			s.round += 1

		if s.people[active()].alive:
			break

	s.phase = "roll"
	if s.people[active()].jail > 0:
		s.phase = "jail"
	note("Ходит " + s.people[active()].name)

func event(id, i):
	var p = s.people[id]

	s.event_title = TITLES[i]
	s.event_number += 1

	match i:
		0:
			credit(id, 120)
			note("Точное попадание на старт! Премия 120.")

		4:
			random_event(id)

		8:
			note("Вы посетили городскую тюрьму. Задержания нет.")

		12:
			var fee = mini(110, p.cash)
			debit(id, fee)
			s.city_fund += fee
			note("В городской фонд перечислено " + str(fee) + ".")

		16:
			var prize = s.city_fund
			s.city_fund = 0

			if prize > 0:
				credit(id, prize)
				note("Парк отдыха! Городской фонд: +" + str(prize))
			else:
				credit(id, 35)
				note("Отдых в парке. Небольшая премия: +35.")

		20:
			match randi_range(0, 3):
				0:
					for other in s.order:
						if s.people[other].alive:
							credit(other, 50)
					note("Музыкальный фестиваль! Всем по 50.")

				1:
					credit(id, 170)
					note("Вы выиграли конкурс! +170.")

				2:
					p.free_cards += 1
					note("Получена карточка освобождения!")

				3:
					var total = 0

					for lot in s.lots:
						if lot.owner == id:
							total += 15 + lot.level * 10

					credit(id, total)
					note("Доход от фестиваля: +" + str(total))

		24:
			p.pos = 8
			p.jail = 2
			s.teleport_id += 1
			note("Задержание! Ваша фишка отправлена в тюрьму.")

		28:
			random_event(id)

func roll(id, physical_value = 0):
	var p = s.people[id]
	var amount = int(physical_value)

	if amount < 1 or amount > 6:
		return

	s.dice = amount
	s.roll_id += 1
	s.last_mover = id

	var target = p.pos + amount

	if target >= 32:
		credit(id, 280)

	p.pos = target % 32
	s.phase = "end"

	var i = p.pos

	if not valid(i):
		event(id, i)
	else:
		var l = s.lots[i]

		if l.owner == 0:
			s.phase = "buy"
			note(TITLES[i] + " — цена " + str(l.price))

		elif l.owner == id:
			note("Вы приехали в своё здание: " + TITLES[i])

		elif l.mortgage:
			note("Здание в залоге. Аренды нет.")

		else:
			var payment = rent(i)
			note("Аренда: " + str(payment) + " — " + TITLES[i])
			charge(id, payment, l.owner)

	if not p.alive:
		advance()

func auction_start():
	var bidders = []

	for id in s.order:
		if s.people[id].alive and s.people[id].cash >= 10:
			bidders.append(id)

	if bidders.is_empty():
		s.phase = "end"
		return

	s.phase = "auction"

	s.auction = {
		"lot": s.people[active()].pos,
		"price": 0,
		"leader": 0,
		"list": bidders,
		"index": 0
	}

	note("Аукцион открыт!")

func auction_move(id, increase):
	var a = s.auction

	if a.list.is_empty() or a.list[a.index] != id:
		return

	if increase > 0:
		var new_price = a.price + increase

		if s.people[id].cash < new_price:
			return

		a.price = new_price
		a.leader = id
		a.index = (a.index + 1) % a.list.size()

	else:
		a.list.remove_at(a.index)

		if not a.list.is_empty():
			a.index %= a.list.size()

	if a.list.is_empty():
		s.phase = "end"
		s.auction = {}
		note("Участок остался свободным.")
		return

	if a.list.size() == 1 and a.list[0] == a.leader:
		debit(a.leader, a.price)
		s.lots[a.lot].owner = a.leader
		note(s.people[a.leader].name + " выиграл торги за " + str(a.price))
		s.auction = {}
		s.phase = "end"
		return

	note("Ставка: " + str(a.price))

func property_action(id, cmd, i):
	if not valid(i):
		return

	var l = s.lots[i]

	if l.owner != id:
		return

	match cmd:
		"build":
			if l.level >= 5 or l.mortgage:
				return

			if debit(id, cost(i)):
				l.level += 1
				note(TITLES[i] + ": " + STAGES[l.level])
			else:
				note("Недостаточно денег.")

		"sell_level":
			if l.level <= 0:
				return

			l.level -= 1
			var refund = int(cost(i) * 0.6)
			credit(id, refund)
			note("Продано улучшение. +" + str(refund))

		"mortgage":
			if l.level != 0 or l.mortgage:
				note("Сначала продайте улучшения.")
				return

			l.mortgage = true
			var amount = int(l.price * 0.5)
			credit(id, amount)
			note("Залог оформлен. +" + str(amount))

		"redeem":
			if not l.mortgage:
				return

			if debit(id, int(l.price * 0.6)):
				l.mortgage = false
				note("Залог погашен.")
			else:
				note("Недостаточно денег для выкупа.")

func action(id, cmd, data):
	if s.is_empty() or not s.people.has(id):
		return

	if s.phase == "finished" or not s.people[id].alive:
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
		return

	if s.phase == "jail":
		jail_action(id, cmd)
		return

	if s.phase == "auction":
		match cmd:
			"bid10":
				auction_move(id, 10)
			"bid50":
				auction_move(id, 50)
			"pass":
				auction_move(id, 0)
		return

	if not s.trade.is_empty():
		var t = s.trade

		if cmd == "cancel" and (id == t.buyer or id == t.seller):
			s.trade = {}
			note("Сделка отменена.")
			return

		if cmd == "accept" and id == t.seller:
			var l = s.lots[t.lot]

			if l.owner == id and debit(t.buyer, t.price):
				credit(id, t.price)
				l.owner = t.buyer
				note("Сделка состоялась!")

			s.trade = {}

		return

	if active() != id:
		return

	var p = s.people[id]
	var i = int(data.get("lot", -1))

	match cmd:
		"roll":
			return

		"buy":
			if s.phase != "buy":
				return

			var lot = s.lots[p.pos]

			if lot.owner == 0 and debit(id, lot.price):
				lot.owner = id
				s.phase = "end"
				note("Куплено: " + TITLES[p.pos])
			else:
				note("Недостаточно денег. Начните аукцион.")

		"auction":
			if s.phase == "buy":
				auction_start()

		"build", "sell_level", "mortgage", "redeem":
			property_action(id, cmd, i)

		"offer":
			if not valid(i):
				return

			var seller = s.lots[i].owner
			var price = int(data.get("price", 0))

			if seller == 0 or seller == id:
				return

			if price <= 0 or price > p.cash:
				return

			s.trade = {
				"buyer": id,
				"seller": seller,
				"lot": i,
				"price": price
			}

			note("Предложение о покупке отправлено.")

		"end":
			if s.phase == "end":
				advance()

func remove_player(id):
	if s.is_empty() or not s.people.has(id):
		return

	s.deal = {}

	if not s.debt.is_empty():
		if s.debt.player == id:
			s.debt = {}
		elif s.debt.receiver == id:
			s.debt.receiver = 0

	bankruptcy(id)

	if s.phase == "auction":
		s.auction = {}
		s.phase = "end"

	if not check_finish() and active() == id:
		advance()
func random_event(id):
	var p = s.people[id]
	var card = randi_range(0, 11)

	match card:
		0:
			credit(id, 200)
			note("Премия за лучший бизнес! +200.")

		1:
			credit(id, 85)
			note("Удачная реклама! +85.")

		2:
			var amount = mini(p.cash, 70)
			debit(id, amount)
			s.city_fund += amount
			note("Благотворительная ярмарка: -" + str(amount))

		3:
			p.free_cards += 1
			note("Получена карточка освобождения из тюрьмы.")

		4:
			var amount = randi_range(40, 160)
			credit(id, amount)
			note("Приз за красивый район: +" + str(amount))

		5:
			var payment = 0

			for lot in s.lots:
				if lot.owner == id:
					payment += 12 * lot.level

			payment = mini(payment, p.cash)
			debit(id, payment)
			s.city_fund += payment
			note("Обслуживание зданий: -" + str(payment))

		6:
			credit(id, 130)
			note("Успешное выступление на выставке! +130.")

		7:
			var income = 0

			for other in s.order:
				if other != id and s.people[other].alive:
					var amount = mini(25, s.people[other].cash)
					debit(other, amount)
					income += amount

			credit(id, income)
			note("День рождения! Подарки: +" + str(income))

		8:
			credit(id, 60)
			note("Возврат переплаты: +60.")

		9:
			for other in s.order:
				if s.people[other].alive:
					credit(other, 35)
			note("Городской праздник! Всем по 35.")

		10:
			var count = 0

			for lot in s.lots:
				if lot.owner == id and not lot.mortgage:
					count += 1

			var amount = 30 + count * 25
			credit(id, amount)
			note("Удачная инвестиция: +" + str(amount))

		11:
			var fee = mini(45, p.cash)
			debit(id, fee)
			s.city_fund += fee
			note("Небольшой городской сбор: -" + str(fee))


func jail_action(id, cmd):
	if active() != id or s.phase != "jail":
		return

	var p = s.people[id]

	match cmd:
		"jail_pay":
			if debit(id, 90):
				s.city_fund += 90
				p.jail = 0
				s.phase = "roll"
				note("Освобождение оплачено. Бросайте кубик.")
			else:
				note("Для освобождения требуется 90 монет.")

		"jail_card":
			if p.free_cards > 0:
				p.free_cards -= 1
				p.jail = 0
				s.phase = "roll"
				note("Использована карточка освобождения.")

		"jail_try":
			var result = randi_range(1, 6)
			s.dice = result

			if result >= 5:
				p.jail = 0
				s.phase = "roll"
				note("Выпало " + str(result) + "! Вы свободны.")

			else:
				p.jail -= 1

				if p.jail <= 0:
					p.jail = 0
					s.phase = "roll"
					note("Срок закончился. Вы свободны!")
				else:
					s.phase = "end"
					note("Выпало " + str(result) + ". Попытка не удалась.")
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
