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
