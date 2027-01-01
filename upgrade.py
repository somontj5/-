from pathlib import Path
import re
import textwrap

ROOT = Path("project")


def read(name):
    path = ROOT / name
    if not path.is_file():
        raise FileNotFoundError(f"Missing generated file: {path}")
    return path.read_text(encoding="utf-8")


def write(name, content):
    path = ROOT / name
    path.write_text(content.rstrip() + "\n", encoding="utf-8")
    print("Updated:", path)


def block(content):
    return textwrap.dedent(content).strip("\n") + "\n"


def replace_once(source, old, new, description):
    if old not in source:
        raise RuntimeError(
            f"Cannot apply update: {description}. "
            "Expected version 0.2 source was not found."
        )
    return source.replace(old, new, 1)


def replace_function(source, name, replacement):
    pattern = (
        rf"(?ms)^func {re.escape(name)}\([^\n]*\).*?\n"
        rf".*?(?=^func |^@rpc|\Z)"
    )

    result, count = re.subn(
        pattern,
        lambda _: block(replacement) + "\n",
        source,
        count=1,
    )

    if count != 1:
        raise RuntimeError(f"Function not found: {name}")

    return result


def setting(source, section, key, value):
    header = f"[{section}]"

    if header not in source:
        source += f"\n{header}\n"

    start = source.index(header) + len(header)
    end = source.find("\n[", start)

    if end == -1:
        end = len(source)

    body = source[start:end]

    pattern = rf"(?m)^{re.escape(key)}\s*=.*$"

    if re.search(pattern, body):
        body = re.sub(
            pattern,
            lambda _: f"{key}={value}",
            body,
        )
    else:
        body = body.rstrip() + f"\n{key}={value}\n"

    return source[:start] + body + source[end:]


print("Applying Million City 3D 0.3 update")

project = read("project.godot")

project = setting(
    project,
    "rendering",
    "textures/vram_compression/import_etc2_astc",
    "true",
)

project = setting(
    project,
    "display",
    "window/stretch/aspect",
    '"expand"',
)

project = setting(
    project,
    "rendering",
    "environment/defaults/default_clear_color",
    "Color(0.35, 0.73, 0.96, 1)",
)

project = setting(
    project,
    "rendering",
    "textures/default_filters/use_nearest_mipmap_filter",
    "false",
)

project = setting(
    project,
    "application",
    "config/version",
    '"0.3.0"',
)

write("project.godot", project)

presets = read("export_presets.cfg")

presets = re.sub(
    r"(?m)^version/code=.*$",
    "version/code=3",
    presets,
)

presets = re.sub(
    r"(?m)^version/name=.*$",
    'version/name="0.3.0"',
    presets,
)

write("export_presets.cfg", presets)

economy = read("Economy.gd")

names = {
    "Площадь мечты": "Старт",
    "Городской праздник": "Сюрприз",
    "Городской фонд": "Городская тюрьма",
    "Фестиваль красок": "Городская казна",
    "Лотерея города": "Парк отдыха",
    "День строителя": "Фестиваль",
    "Городской грант": "Полицейский участок",
    "Большая ярмарка": "Большая ярмарка",
}

for old, new in names.items():
    economy = economy.replace(f'"{old}"', f'"{new}"', 1)

economy = replace_once(
    economy,
    '"expenses": 0',
    '"expenses": 0,\n'
    '\t\t\t"jail": 0,\n'
    '\t\t\t"free_cards": 0',
    "player jail state",
)

economy = replace_once(
    economy,
    '"version": 2,',
    '"version": 3,\n'
    '\t\t"city_fund": 0,\n'
    '\t\t"event_title": "",\n'
    '\t\t"event_number": 0,\n'
    '\t\t"teleport_id": 0,',
    "version and city fund",
)

economy = replace_once(
    economy,
    '\ts.phase = "roll"\n\tnote("Ходит " + s.people[active()].name)',
    '\ts.phase = "roll"\n'
    '\tif s.people[active()].jail > 0:\n'
    '\t\ts.phase = "jail"\n'
    '\tnote("Ходит " + s.people[active()].name)',
    "jail turns",
)

economy = replace_function(
    economy,
    "event",
    r'''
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
''',
)

economy += block(r'''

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
''')

economy = replace_once(
    economy,
    '\tif s.phase == "auction":\n\t\tmatch cmd:',
    '\tif s.phase == "jail":\n'
    '\t\tjail_action(id, cmd)\n'
    '\t\treturn\n\n'
    '\tif s.phase == "auction":\n'
    '\t\tmatch cmd:',
    "special jail commands",
)

write("Economy.gd", economy)

city = read("City.gd")

city = replace_once(
    city,
    "var day_timer = 0.0",
    """var day_timer = 0.0
var clouds = []
var lot_labels = {}
var flags = {}
var fountain_drops = []
var park_objects = []
var world_ready = false""",
    "city decoration state",
)

city = city.replace("#7dca68", "#79b982")
city = city.replace("#9bdc72", "#93cf8d")
city = city.replace("#edd5a5", "#e7d2b2")
city = city.replace("#53617a", "#4d586c")
city = city.replace("#78cef9", "#80c9f0")

city = replace_once(
    city,
    "\tcreate_die()\n",
    """\tcreate_die()
	die.scale = Vector3.ONE * 0.62
	die.position.y = 0.94

	make_park()
	make_clouds()
	make_special_tiles()
	make_road_markings()
	make_lot_labels()

	world_ready = true
""",
    "world decoration generation",
)

city = city.replace(
    "Vector3(0, 1.35, 0)",
    "Vector3(0, 0.94, 0)",
)

city = city.replace(
    "ball(die, pos, 0.145, Color(\"#302b48\"))",
    """var dot_color = Color("#e74346") if value == 1 else Color("#302b48")
			var pip = ball(die, pos, 0.138, dot_color)

			if abs(face[0].x) > 0.5:
				pip.scale.x = 0.12
			elif abs(face[0].y) > 0.5:
				pip.scale.y = 0.12
			else:
				pip.scale.z = 0.12""",
)

city = replace_once(
    city,
    "\tlots[i] = b\n",
    """\tdecorate_building(b, i, level, h, color)

	if owner >= 0:
		make_owner_flag(b, owner, h)

	lots[i] = b
""",
    "unique building details",
)

city = replace_once(
    city,
    "\tclock += delta\n",
    "\tclock += delta\n\tanimate_decorations(delta)\n",
    "decorations animation",
)

city += block(r'''

func sign_text(parent, title, pos, size = 38):
	var l = Label3D.new()
	l.text = title
	l.font_size = size
	l.pixel_size = 0.013
	l.position = pos
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.modulate = Color("#fff9df")
	l.outline_modulate = Color("#263452")
	l.outline_size = 8
	l.no_depth_test = false
	parent.add_child(l)
	return l


func make_lot_labels():
	const EconomyData = preload("res://Economy.gd")

	for i in range(32):
		if i % 4 == 0:
			continue

		var pos = tile(i)
		var price = 100 + int(i / 4.0) * 55 + (i % 4) * 15

		var title = EconomyData.TITLES[i]
		var l = sign_text(
			self,
			title + "\n" + str(price),
			pos + Vector3.UP * 1.85,
			30
		)

		l.visibility_range_end = 24.0 if low else 43.0
		lot_labels[i] = l


func update_lot_label(i, owner_name, rent_amount, mortgage):
	if not lot_labels.has(i):
		return

	const EconomyData = preload("res://Economy.gd")

	var title = EconomyData.TITLES[i]

	if owner_name.is_empty():
		var price = 100 + int(i / 4.0) * 55 + (i % 4) * 15
		lot_labels[i].text = title + "\nЦена: " + str(price)

	elif mortgage:
		lot_labels[i].text = title + "\nВ залоге"

	else:
		lot_labels[i].text = title + "\n" + owner_name
		lot_labels[i].text += " • " + str(rent_amount)


func make_owner_flag(parent, owner, height):
	box(parent, Vector3(1.7, height + 1.6, 1.5),
		Vector3(0.09, 2.4, 0.09), Color("#e5e9ed"))

	box(parent, Vector3(2.12, height + 2.38, 1.5),
		Vector3(0.88, 0.68, 0.08), Players[owner % 4])


func decorate_building(parent, i, level, height, color):
	var group = int(i / 4.0)
	var roof_y = height + 0.92

	match group:
		0:
			var icing = Color("#ff8faa")

			box(parent, Vector3(0, 2.35, 2.35),
				Vector3(3.9, 0.25, 0.90), icing)

			if not low:
				for x in [-1.5, -0.75, 0.0, 0.75, 1.5]:
					ball(parent, Vector3(x, 2.15, 2.70),
						0.19, Color("#fff3e1"))

			ball(parent, Vector3(0, roof_y + 0.5, 0),
				0.64, Color("#ff9ab7"))

		1:
			box(parent, Vector3(0, roof_y, 0),
				Vector3(3.3, 0.25, 2.8), Color("#55d8ed"))

			for x in [-1.6, 1.6]:
				box(parent, Vector3(x, roof_y + 0.5, 0),
					Vector3(0.12, 1.2, 0.12), Color.WHITE)

		2:
			for x in [-1.55, 1.55]:
				box(parent, Vector3(x, 2.4, 2.10),
					Vector3(0.22, 3.2, 0.22), Color("#ffc644"))

			ball(parent, Vector3(0, roof_y + 0.55, 0),
				0.55, Color("#ffd55a"))

		3:
			for x in [-1.8, -0.9, 0.9, 1.8]:
				box(parent, Vector3(x, 1.7, 2.25),
					Vector3(0.22, 2.7, 0.32), Color("#f6efe0"))

			box(parent, Vector3(0, 3.03, 2.24),
				Vector3(4.0, 0.22, 0.52), Color("#f3ebdc"))

		4:
			box(parent, Vector3(0, roof_y, 0),
				Vector3(3.6, 0.28, 3.6), Color("#5bbf72"))

			for x in [-1.15, 1.15]:
				ball(parent, Vector3(x, roof_y + 0.4, 0.55),
					0.53, Color("#78d865"))

		5:
			for x in [-1.6, 1.6]:
				box(parent, Vector3(x, height * 0.5 + 0.4, 2.06),
					Vector3(0.15, height, 0.12), Color("#74e5ef"))

			box(parent, Vector3(0, roof_y + 0.8, 0),
				Vector3(0.16, 2.0, 0.16), Color("#dce6ee"))

		6:
			box(parent, Vector3(0, height + 0.7, 0),
				Vector3(4.48, 0.19, 4.48), Color("#f4ce58"))

			for x in [-1.85, 1.85]:
				box(parent, Vector3(x, height * 0.5, 2.08),
					Vector3(0.14, height, 0.18), Color("#edcd76"))

		7:
			box(parent, Vector3(0, roof_y + 0.55, 0),
				Vector3(2.4, 1.0, 2.4), Color("#6788bc"))

			box(parent, Vector3(0, roof_y + 1.3, 0),
				Vector3(1.5, 0.65, 1.5), Color("#9fc9e7"))

	if not low and level >= 2:
		for side in [-1.0, 1.0]:
			box(parent, Vector3(side * 2.09, 1.1, 0),
				Vector3(0.18, 1.6, 3.4), color.darkened(0.1))


func make_special_tiles():
	var special_names = {
		0: "СТАРТ",
		4: "СЮРПРИЗ",
		8: "ТЮРЬМА",
		12: "КАЗНА",
		16: "ОТДЫХ",
		20: "ФЕСТИВАЛЬ",
		24: "ПОЛИЦИЯ",
		28: "ЯРМАРКА"
	}

	for i in special_names:
		var pos = tile(i)
		var sign_pos = pos + Vector3.UP * 2.65

		sign_text(self, special_names[i], sign_pos, 40)

		var mark_color = Color("#fff2a1")

		match i:
			0:
				mark_color = Color("#79e7a3")
			8:
				mark_color = Color("#a2afc5")
			16:
				mark_color = Color("#7ed58a")
			24:
				mark_color = Color("#ff8585")

		box(self, pos + Vector3.UP * 0.405,
			Vector3(3.95, 0.06, 3.95), mark_color)

	make_start_gate()
	make_jail()
	make_police_station()


func make_start_gate():
	var p = tile(0) + outside(0) * 3.2

	for x in [-1.9, 1.9]:
		box(self, p + Vector3(x, 1.9, 0),
			Vector3(0.30, 3.8, 0.30), Color("#ffffff"))

	box(self, p + Vector3.UP * 3.8,
		Vector3(4.2, 0.85, 0.35), Color("#38ae72"))

	for n in range(8):
		var color = Color.WHITE if n % 2 == 0 else Color("#25324d")

		box(self, p + Vector3(-1.75 + n * 0.5, 4.4, 0),
			Vector3(0.5, 0.38, 0.36), color)


func make_jail():
	var p = tile(8) + outside(8) * 7.3
	var jail = Node3D.new()
	add_child(jail)

	jail.position = p
	jail.rotation.y = atan2(-outside(8).x, -outside(8).z)

	box(jail, Vector3(0, 2.1, 0),
		Vector3(4.8, 4.2, 4.6), Color("#8391a7"))

	box(jail, Vector3(0, 4.4, 0),
		Vector3(5.2, 0.45, 5.0), Color("#536377"))

	box(jail, Vector3(0, 1.65, 2.32),
		Vector3(2.8, 2.8, 0.12), Color("#2d394e"))

	for x in [-1.2, -0.8, -0.4, 0.0, 0.4, 0.8, 1.2]:
		box(jail, Vector3(x, 1.65, 2.42),
			Vector3(0.12, 2.85, 0.15), Color("#a8b8c5"))

	sign_text(jail, "ТЮРЬМА", Vector3(0, 5.4, 0), 42)


func make_police_station():
	var p = tile(24) + outside(24) * 7.3

	var station = Node3D.new()
	add_child(station)

	station.position = p
	station.rotation.y = atan2(-outside(24).x, -outside(24).z)

	box(station, Vector3(0, 2, 0),
		Vector3(4.7, 4, 4.5), Color("#4787d3"))

	box(station, Vector3(0, 4.15, 0),
		Vector3(5.1, 0.34, 4.8), Color("#f6f7fa"))

	box(station, Vector3(0, 1.3, 2.33),
		Vector3(1.25, 2.4, 0.15), Color("#31527e"))

	for x in [-1.4, 1.4]:
		box(station, Vector3(x, 2.05, 2.34),
			Vector3(0.85, 1.05, 0.12), Color("#caeaff"))

	ball(station, Vector3(-0.45, 4.65, 0),
		0.34, Color("#ff5b5b"))

	ball(station, Vector3(0.45, 4.65, 0),
		0.34, Color("#5d9dff"))

	sign_text(station, "ПОЛИЦИЯ", Vector3(0, 5.6, 0), 42)


func bench(pos, angle):
	var seat = Node3D.new()
	add_child(seat)

	seat.position = pos
	seat.rotation.y = angle

	for x in [-0.85, 0.85]:
		box(seat, Vector3(x, 0.4, 0),
			Vector3(0.15, 0.8, 0.58), Color("#536077"))

	box(seat, Vector3(0, 0.78, 0),
		Vector3(2.25, 0.15, 0.72), Color("#b87949"))

	box(seat, Vector3(0, 1.13, 0.32),
		Vector3(2.25, 0.56, 0.15), Color("#cd915e"))


func make_park():
	bench(Vector3(-6, 0.22, -9), PI * 0.5)
	bench(Vector3(6, 0.22, -9), -PI * 0.5)
	bench(Vector3(-7, 0.22, 8), 0.0)
	bench(Vector3(7, 0.22, 8), 0.0)

	for x in [-8, 8]:
		for z in [-6, 6]:
			box(self, Vector3(x, 0.38, z),
				Vector3(2.7, 0.32, 1.5), Color("#bb845e"))

			box(self, Vector3(x, 0.58, z),
				Vector3(2.5, 0.25, 1.3), Color("#58ae65"))

			var count = 2 if low else 5

			for n in range(count):
				var color = Palette[(n + 2) % 8]

				ball(self, Vector3(
					x - 0.8 + n * 1.6 / maxf(1, count - 1),
					0.85,
					z
				), 0.19, color)

	var drop_count = 4 if low else 12

	for i in range(drop_count):
		var drop = ball(self, Vector3.ZERO,
			0.11, Color("#b7ecff"))

		fountain_drops.append(drop)


func make_clouds():
	var count = 4 if low else 9

	for i in range(count):
		var cloud = Node3D.new()
		add_child(cloud)

		cloud.position = Vector3(
			-49.0 + i * 12.0,
			23.0 + (i % 3) * 3.0,
			-32.0 + (i % 4) * 19.0
		)

		for n in range(3):
			var part = ball(
				cloud,
				Vector3(-2.2 + n * 2.2, 0.5 if n == 1 else 0.0, 0),
				2.0 if n == 1 else 1.55,
				Color("#edf7fc")
			)

			part.scale = Vector3(1.4, 0.65, 1.0)

		clouds.append(cloud)


func make_road_markings():
	var count = 8 if low else 14

	for k in range(count):
		var n = -21.0 + k * 42.0 / maxf(1.0, count - 1.0)

		for side in [-1.0, 1.0]:
			box(self, Vector3(n, 0.15, side * 23.45),
				Vector3(1.35, 0.035, 0.13), Color("#e9e9d9"))

			box(self, Vector3(side * 23.45, 0.15, n),
				Vector3(0.13, 0.035, 1.35), Color("#e9e9d9"))


func animate_decorations(delta):
	for i in range(clouds.size()):
		var cloud = clouds[i]
		cloud.position.x += delta * (0.25 + float(i % 3) * 0.08)

		if cloud.position.x > 60.0:
			cloud.position.x = -60.0

	for i in range(fountain_drops.size()):
		var angle = TAU * i / fountain_drops.size()
		var t = fposmod(clock * 0.75 + float(i) * 0.18, 1.0)
		var radius = t * 1.8

		fountain_drops[i].position = Vector3(
			cos(angle) * radius,
			0.8 + sin(t * PI) * 2.3,
			-8.0 + sin(angle) * radius
		)
''')

write("City.gd", city)

main = read("Main.gd")

main = main.replace(
    'const SAVE = "user://millioncity_v2.save"',
    'const SAVE = "user://millioncity_v3.save"',
)

main = main.replace(
    'data.get("version", 0) != 2',
    'data.get("version", 0) != 3',
)

main = main.replace(
    "Версия 0.2 • 2–4 игрока • Android",
    "CITY EXPANSION 0.3 • 2–4 игрока",
)

main = main.replace(
    "Vector3(0, 1.35, 0)",
    "Vector3(0, 0.94, 0)",
)

main = replace_once(
    main,
    "var network_started = false",
    """var network_started = false
var player_cards
var event_panel
var event_title
var event_text
var event_timer = 0.0
var menu_world
var menu_clock = 0.0
var current_screen = Vector2.ZERO
var last_walk = 0.0""",
    "additional interface state",
)

main = replace_once(
    main,
    "\tmake_stick()\n",
    """\tmake_stick()
	make_player_cards()
	make_event_panel()
	make_menu_background()
	update_layout()
	get_viewport().size_changed.connect(update_layout)
""",
    "additional interface initialization",
)

main = replace_once(
    main,
    "\tcity = CityScript.new()\n",
    """\tif menu_world != null:
		menu_world.queue_free()
		menu_world = null

	city = CityScript.new()
""",
    "remove preview before game",
)

main = replace_once(
    main,
    "\tEngine.max_fps = 30 if city.low else 60\n",
    """\tEngine.max_fps = 30 if city.low else 60

	if city.low:
		get_viewport().scaling_3d_scale = 0.72
	else:
		get_viewport().scaling_3d_scale = 1.0
""",
    "adaptive 3D resolution",
)

main = replace_once(
    main,
    "\tplaying = true\n",
    """\tplaying = true
	player_cards.show()
	update_layout()
""",
    "activate responsive game interface",
)

main = replace_once(
    main,
    '\tif not playing or not city.avatars.has(self_id):\n'
    '\t\treturn\n\n'
    '\tanimation_lock = maxf',
    '''\tif event_timer > 0.0:
		event_timer -= delta

		if event_timer <= 0.0:
			event_panel.hide()

	if not playing:
		animate_menu(delta)
		return

	if not city.avatars.has(self_id):
		return

	animation_lock = maxf''',
    "menu background animation",
)

main = replace_once(
    main,
    "\trefresh_ui()\n\nfunc server_action",
    """\tif not old.is_empty():
		if old.get("event_number", 0) != state.get("event_number", 0):
			show_event(state.event_title, state.message)

		if old.get("teleport_id", 0) != state.get("teleport_id", 0):
			teleport_after_roll(state.last_mover, state.dice)

	update_world_labels()
	refresh_ui()
	update_layout()

func server_action""",
    "event notifications and police transfer",
)

main = replace_once(
    main,
    '\tmessage.text = state.message\n\n'
    '\tbutton(actions, "Город", toggle_catalog)',
    '''\tmessage.text = state.message
	refresh_player_cards()

	button(actions, "Город", toggle_catalog)''',
    "player dashboard",
)

main = replace_once(
    main,
    '''\t\tmatch state.phase:
			"roll":''',
    '''\t\tmatch state.phase:
			"jail":
				button(actions, "Заплатить 90", send.bind("jail_pay"))
				button(actions, "Попытка", send.bind("jail_try"))

				if p.free_cards > 0:
					button(actions, "Карточка", send.bind("jail_card"))

			"roll":''',
    "prison action buttons",
)

main = replace_once(
    main,
    '\tout += "\\nПоследние события:\\n"',
    '''\tout += "\\nГородской фонд: " + str(state.get("city_fund", 0))
	out += "\\nКарточки освобождения: "
	out += str(state.people[self_id].get("free_cards", 0))
	out += "\\nПоследние события:\\n"''',
    "fund and cards in stats",
)

main = replace_once(
    main,
    '''\tif i % 4 == 0:
		details.text += "\\nГородское событие"
		details.text += "\\nЭтот участок не продаётся."
		return''',
    '''\tif i % 4 == 0:
		details.text += "\\nСпециальная клетка"
		details.text += "\\n" + special_description(i)
		details.text += "\\nЭтот участок не продаётся."
		return''',
    "special tile descriptions",
)

main = main.replace(
    'event.position.x < 600',
    'event.position.x < get_viewport().get_visible_rect().size.x * 0.47',
)

main = main.replace(
    'avatar.position + Vector3.UP * 2.2',
    'avatar.position + Vector3.UP * 1.75',
)

main = replace_function(
    main,
    "button",
    r'''
func button(parent, title, callback, width = 105):
	var b = Button.new()
	b.text = title

	b.custom_minimum_size = Vector2(width, 52)
	b.add_theme_font_size_override("font_size", 18)

	var color = Color("#3973c8")

	if title.contains("Купить") or title.contains("Принять"):
		color = Color("#24a96a")

	elif title.contains("кубик") or title.contains("Попытка"):
		color = Color("#da8a25")

	elif title.contains("Аукцион") or title.begins_with("+"):
		color = Color("#c77632")

	elif title.contains("Отказ") or title.contains("Пас"):
		color = Color("#d74d5d")

	elif title.contains("Продолжить"):
		color = Color("#23a985")

	elif title.contains("Новая игра"):
		color = Color("#24a66a")

	elif title.contains("комнату"):
		color = Color("#7956c5")

	elif title.contains("Сохранить"):
		color = Color("#2bada2")

	var normal = style(color, 15)
	normal.shadow_color = Color(0.02, 0.05, 0.12, 0.32)
	normal.shadow_size = 3
	normal.shadow_offset = Vector2(0, 3)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", style(color.lightened(0.12), 15))
	b.add_theme_stylebox_override("pressed", style(color.darkened(0.2), 15))
	b.add_theme_stylebox_override("disabled", style(Color("#536680"), 15))

	b.pressed.connect(callback)
	parent.add_child(b)

	return b
''',
)

main += block(r'''

func make_menu_background():
	menu_world = CityScript.new()
	menu_world.low = true
	add_child(menu_world)
	menu_world.generate()

	for i in [1, 3, 6, 9, 14, 18, 23, 26, 29, 31]:
		var level = 1 + (i % 4)
		menu_world.build(i, level, -1, false)

	cam.position = Vector3(31, 23, 37)
	cam.look_at(Vector3(0, 3, 0))


func animate_menu(delta):
	if menu_world == null:
		return

	menu_clock += delta

	var angle = menu_clock * 0.035

	cam.position = Vector3(
		sin(angle + 0.68) * 46.0,
		24.0 + sin(menu_clock * 0.32) * 1.6,
		cos(angle + 0.68) * 46.0
	)

	cam.look_at(Vector3(0, 3, 0))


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
	event_panel = panel(Vector2(350, 150), Vector2(580, 120))
	event_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var v = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_panel.add_child(v)

	event_title = text(v, "", 26)
	event_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

	event_text = text(v, "", 19)
	event_text.custom_minimum_size = Vector2(540, 52)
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
		maxf(8.0, (size.y - 680.0) * 0.5)
	)

	hud.position = Vector2(margin, 91)
	hud.custom_minimum_size.x = minf(1050.0, size.x - margin * 2.0)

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

	if event_panel != null:
		event_panel.position = Vector2(
			(size.x - 580.0) * 0.5,
			190.0
		)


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

	var pawn = city.pawns[id]
	var index = state.order.find(id)

	var destination = city.tile(8) + city.offset(index)

	var tween = create_tween()
	tween.tween_property(pawn, "scale", Vector3.ONE * 0.15, 0.17)
	tween.tween_property(pawn, "position", destination, 0.18)
	tween.tween_property(pawn, "scale", Vector3.ONE, 0.24)\
		.set_trans(Tween.TRANS_BACK)\
		.set_ease(Tween.EASE_OUT)
''')

write("Main.gd", main)

readme = read("README.txt")

readme += """

------------------------------------------------------------
ОБНОВЛЕНИЕ 0.3 — CITY EXPANSION
------------------------------------------------------------

Новые специальные клетки:

0 — Старт.
4 — Сюрприз.
8 — Городская тюрьма.
12 — Казна.
16 — Парк отдыха.
20 — Фестиваль.
24 — Полицейский участок.
28 — Большая ярмарка.

Задержание:
Оплатите 90 монет, используйте карточку освобождения
или попробуйте получить результат 5 или 6.
После двух неудачных попыток задержание заканчивается.

Добавлен городской фонд.

Визуальные изменения:
- Город на фоне главного меню.
- Движущиеся облака.
- Дополнительные детали зданий.
- Улучшенный фонтан.
- Скамейки и клумбы.
- Дорожная разметка.
- Цветные флаги владельцев.
- Обозначения участков.
- Панели участников.
- Всплывающие карточки событий.

Сохранения версии 0.2 не загружаются автоматически.
Создайте новую партию после обновления.

Для Android используется Godot 4.3 и JDK 17.
"""

write("README.txt", readme)

required_checks = {
    "project.godot": [
        "textures/vram_compression/import_etc2_astc=true",
        'window/stretch/aspect="expand"',
    ],
    "Economy.gd": [
        "func jail_action(",
        "func random_event(",
        '"city_fund": 0',
    ],
    "City.gd": [
        "func make_clouds(",
        "func make_jail(",
        "func make_police_station(",
    ],
    "Main.gd": [
        "func make_menu_background(",
        "func update_layout(",
        "func refresh_player_cards(",
    ],
}

for name, markers in required_checks.items():
    content = read(name)

    for marker in markers:
        if marker not in content:
            raise RuntimeError(
                f"Upgrade validation failed: {name}: {marker}"
            )

print()
print("Million City 3D update 0.3 generated.")
print("ETC2/ASTC enabled.")
print("New rules and graphical changes applied.")
print("Ready for Godot import and Android export.")