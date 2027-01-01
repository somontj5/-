from pathlib import Path
from textwrap import dedent

ROOT = Path("project")
ROOT.mkdir(exist_ok=True)


def write(name, content):
    path = ROOT / name
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(dedent(content).strip() + "\n", encoding="utf-8")
    print("Created:", path)


write("project.godot", r'''
config_version=5

[application]

config/name="Город Миллионеров 3D"
config/features=PackedStringArray("4.3", "GL Compatibility")
run/main_scene="res://Main.tscn"
config/icon="res://icon.svg"

[display]

window/size/viewport_width=1280
window/size/viewport_height=720
window/size/window_width_override=1280
window/size/window_height_override=720
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
window/handheld/orientation=0

[physics]

common/physics_ticks_per_second=30

[rendering]

renderer/rendering_method="gl_compatibility"
renderer/rendering_method.mobile="gl_compatibility"
anti_aliasing/quality/msaa_3d=0
textures/vram_compression/import_etc2_astc=true
environment/defaults/default_clear_color=Color(0.35, 0.7, 0.98, 1)
''')

write("Main.tscn", r'''
[gd_scene load_steps=2 format=3]

[ext_resource type="Script" path="res://Main.gd" id="1"]

[node name="MillionCity" type="Node3D"]
script = ExtResource("1")
''')

write("icon.svg", r'''
<svg xmlns="http://www.w3.org/2000/svg" width="512" height="512"
 viewBox="0 0 512 512">
 <rect x="15" y="15" width="482" height="482" rx="110" fill="#2253b6"/>
 <circle cx="360" cy="135" r="75" fill="#ffdb48"/>
 <rect x="70" y="230" width="118" height="190" rx="12" fill="#ff785f"/>
 <rect x="184" y="120" width="145" height="300" rx="15" fill="#56d7e8"/>
 <rect x="315" y="195" width="120" height="225" rx="15" fill="#a484ff"/>
 <path d="M257 57 L257 131" stroke="#fbe6b2" stroke-width="14"/>
 <g fill="#fff5cb">
  <rect x="208" y="150" width="38" height="34" rx="5"/>
  <rect x="266" y="150" width="38" height="34" rx="5"/>
  <rect x="208" y="208" width="38" height="34" rx="5"/>
  <rect x="266" y="208" width="38" height="34" rx="5"/>
  <rect x="208" y="266" width="38" height="34" rx="5"/>
  <rect x="266" y="266" width="38" height="34" rx="5"/>
  <rect x="93" y="260" width="67" height="45" rx="7"/>
  <rect x="339" y="229" width="70" height="46" rx="7"/>
 </g>
 <rect x="47" y="397" width="418" height="40" rx="20" fill="#70db73"/>
 <g transform="translate(255 362) rotate(-17)">
  <rect x="-77" y="-77" width="154" height="154" rx="30" fill="#fff9e7"/>
  <g fill="#302b5d">
   <circle cx="-38" cy="-38" r="13"/>
   <circle cx="38" cy="-38" r="13"/>
   <circle cx="0" cy="0" r="13"/>
   <circle cx="-38" cy="38" r="13"/>
   <circle cx="38" cy="38" r="13"/>
  </g>
 </g>
</svg>
''')

write("export_presets.cfg", r'''
[preset.0]

name="Android"
platform="Android"
runnable=true
dedicated_server=false
custom_features=""
export_filter="all_resources"
include_filter=""
exclude_filter=""
export_path="../result/MillionCity3D.apk"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false

[preset.0.options]

custom_template/debug=""
custom_template/release=""
gradle_build/use_gradle_build=false
gradle_build/export_format=0
architectures/armeabi-v7a=true
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=false
version/code=2
version/name="0.2.0"
package/unique_name="com.millioncity.game3d"
package/name="Город Миллионеров 3D"
package/signed=true
package/show_as_launcher_app=false
package/retain_data_on_uninstall=false
screen/immersive_mode=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
graphics/opengl_debug=false
permissions/internet=true
permissions/access_network_state=true
permissions/access_wifi_state=true
permissions/vibrate=true
''')

write("Economy.gd", r'''
extends RefCounted

const TITLES = [
	"Площадь мечты",
	"Мятная лавка",
	"Булочная Пончик",
	"Клубничное кафе",
	"Городской праздник",
	"Лазурная бухта",
	"Морской рынок",
	"Аквапарк Волна",
	"Городской фонд",
	"Студия Комета",
	"Парк улыбок",
	"Арена чемпионов",
	"Фестиваль красок",
	"Музей чудес",
	"Золотая галерея",
	"Театр звёзд",
	"Лотерея города",
	"Сад орхидей",
	"Башня природы",
	"Зелёный отель",
	"День строителя",
	"Город роботов",
	"Технопарк",
	"Космическая станция",
	"Городской грант",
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
			"expenses": 0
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
		"version": 2,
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
	var paid = mini(amount, s.people[id].cash)
	debit(id, paid)

	if receiver != 0:
		credit(receiver, paid)

	if paid < amount:
		bankruptcy(id)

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
	note("Ходит " + s.people[active()].name)

func event(id, i):
	var p = s.people[id]

	match i:
		0:
			credit(id, 120)
			note("Премия за развитие города: +120")

		4:
			var prize = randi_range(50, 180)
			credit(id, prize)
			note("Фестиваль! Выигрыш: +" + str(prize))

		8:
			note("Взнос в городской фонд: 110")
			charge(id, 110)

		12:
			for other in s.order:
				if s.people[other].alive:
					credit(other, 50)
			note("Фестиваль красок! Всем по 50.")

		16:
			var prize = randi_range(1, 5) * 50
			credit(id, prize)
			note("Удачный билет! +" + str(prize))

		20:
			var fee = 0
			for lot in s.lots:
				if lot.owner == id:
					fee += lot.level * 15
			note("Ремонт зданий: " + str(fee))
			charge(id, fee)

		24:
			credit(id, 200)
			note("Получен городской грант: +200")

		28:
			var gain = 30
			for lot in s.lots:
				if lot.owner == id and not lot.mortgage:
					gain += 20
			credit(id, gain)
			note("Доход ярмарки: +" + str(gain))

func roll(id):
	var p = s.people[id]
	var amount = randi_range(1, 6)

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
			if s.phase == "roll":
				roll(id)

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

	bankruptcy(id)

	if s.phase == "auction":
		s.auction = {}
		s.phase = "end"

	if not check_finish() and active() == id:
		advance()
''')

write("Network.gd", r'''
extends Node

signal roster_changed
signal snapshot_received(data)
signal request_received(id, cmd, data)
signal movement(id, pos, angle)
signal notice(text)
signal disconnected(id)

const PORT = 27840

var roster = {}
var started = false
var nickname = ""
var last_request = {}

func _ready():
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_failed)
	multiplayer.server_disconnected.connect(_lost)
	multiplayer.peer_disconnected.connect(_left)

func host(name_text):
	var peer = ENetMultiplayerPeer.new()

	if peer.create_server(PORT, 3) != OK:
		notice.emit("Не удалось создать комнату.")
		return false

	multiplayer.multiplayer_peer = peer

	nickname = name_text.strip_edges().left(16)

	if nickname.is_empty():
		nickname = "Хозяин"

	roster = {1: nickname}
	roster_changed.emit()
	return true

func join(ip, name_text):
	if not ip.is_valid_ip_address():
		notice.emit("Некорректный IP-адрес.")
		return false

	var peer = ENetMultiplayerPeer.new()

	if peer.create_client(ip, PORT) != OK:
		notice.emit("Ошибка подключения.")
		return false

	nickname = name_text.strip_edges().left(16)

	if nickname.is_empty():
		nickname = "Гость"

	multiplayer.multiplayer_peer = peer
	notice.emit("Подключение...")
	return true

func _connected():
	register.rpc_id(1, nickname)

func _failed():
	notice.emit("Не удалось подключиться.")

func _lost():
	notice.emit("Связь с хозяином потеряна.")

func _left(id):
	if not multiplayer.is_server():
		return

	roster.erase(id)
	update_roster.rpc(roster)
	roster_changed.emit()

	if started:
		disconnected.emit(id)

@rpc("any_peer", "call_remote", "reliable")
func register(player_name: String):
	if not multiplayer.is_server():
		return

	var id = multiplayer.get_remote_sender_id()

	if started or roster.size() >= 4:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return

	roster[id] = player_name.left(16)
	update_roster.rpc(roster)
	roster_changed.emit()

@rpc("authority", "call_remote", "reliable")
func update_roster(data: Dictionary):
	roster = data
	roster_changed.emit()

func publish(data):
	if not multiplayer.is_server():
		return

	started = true
	receive_snapshot.rpc(data)
	snapshot_received.emit(data.duplicate(true))

@rpc("authority", "call_remote", "reliable")
func receive_snapshot(data: Dictionary):
	started = true
	snapshot_received.emit(data)

func request(cmd, data):
	if multiplayer.is_server():
		request_received.emit(1, cmd, data)
	else:
		request_server.rpc_id(1, cmd, data)

@rpc("any_peer", "call_remote", "reliable")
func request_server(cmd: String, data: Dictionary):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	var now = Time.get_ticks_msec()

	if now - last_request.get(id, -1000) < 70:
		return

	last_request[id] = now

	var clean = {}

	for key in ["lot", "price"]:
		if data.has(key) and typeof(data[key]) == TYPE_INT:
			clean[key] = data[key]

	request_received.emit(id, cmd, clean)

func send_move(pos, angle):
	if multiplayer.is_server():
		relay.rpc(1, pos, angle)
	else:
		move_server.rpc_id(1, pos, angle)

@rpc("any_peer", "call_remote", "unreliable_ordered")
func move_server(pos: Vector3, angle: float):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	if not pos.is_finite() or not is_finite(angle):
		return

	pos.x = clampf(pos.x, -17.0, 17.0)
	pos.y = clampf(pos.y, 0.25, 4.0)
	pos.z = clampf(pos.z, -17.0, 17.0)

	movement.emit(id, pos, angle)
	relay.rpc(id, pos, angle)

@rpc("authority", "call_remote", "unreliable_ordered")
func relay(id: int, pos: Vector3, angle: float):
	if id != multiplayer.get_unique_id():
		movement.emit(id, pos, angle)
''')

write("City.gd", r'''
extends Node3D

const Palette = [
	Color("#ff8069"),
	Color("#59bafa"),
	Color("#ffc94c"),
	Color("#ba91ff"),
	Color("#62cf87"),
	Color("#56d7cd"),
	Color("#ff8ebe"),
	Color("#6386fc")
]

const Players = [
	Color("#ff4c54"),
	Color("#4087ff"),
	Color("#ffca32"),
	Color("#42d889")
]

var low = true
var mats = {}
var boxes = {}
var spheres = {}
var lots = {}
var levels = {}
var owner_colors = {}
var mortgaged = {}
var avatars = {}
var pawns = {}
var cars = []
var die
var sun
var environment
var window_material
var clock = 0.0
var day_timer = 0.0

func material(c):
	if mats.has(c):
		return mats[c]

	var m = StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 0.9
	mats[c] = m
	return m

func box(parent, pos, size, color):
	if not boxes.has(size):
		var mesh = BoxMesh.new()
		mesh.size = size
		boxes[size] = mesh

	var obj = MeshInstance3D.new()
	obj.mesh = boxes[size]
	obj.position = pos
	obj.material_override = material(color)
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func ball(parent, pos, radius, color):
	if not spheres.has(radius):
		var mesh = SphereMesh.new()
		mesh.radius = radius
		mesh.height = radius * 2.0
		mesh.radial_segments = 8 if low else 14
		mesh.rings = 5 if low else 8
		spheres[radius] = mesh

	var obj = MeshInstance3D.new()
	obj.mesh = spheres[radius]
	obj.position = pos
	obj.material_override = material(color)
	obj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(obj)
	return obj

func tile(i):
	i = posmod(i, 32)
	var n = i % 8

	match int(i / 8.0):
		0:
			return Vector3(-20 + n * 5, 0, 20)
		1:
			return Vector3(20, 0, 20 - n * 5)
		2:
			return Vector3(20 - n * 5, 0, -20)
		_:
			return Vector3(-20, 0, -20 + n * 5)

func outside(i):
	match int(i / 8.0):
		0:
			return Vector3.BACK
		1:
			return Vector3.RIGHT
		2:
			return Vector3.FORWARD
		_:
			return Vector3.LEFT

func tree(pos):
	box(self, pos + Vector3.UP * 0.9,
		Vector3(0.36, 1.8, 0.36), Color("#925838"))

	ball(self, pos + Vector3.UP * 2.3,
		1.1, Color("#43b867"))

	ball(self, pos + Vector3.UP * 3.0,
		0.80, Color("#83d95e"))

	if not low:
		ball(self, pos + Vector3(0.6, 2.6, 0.3),
			0.7, Color("#72d25c"))

func lamp(pos):
	box(self, pos + Vector3.UP * 1.5,
		Vector3(0.12, 3.0, 0.12), Color("#43516e"))

	ball(self, pos + Vector3.UP * 3.15,
		0.34, Color("#ffe4a3"))

func fountain():
	box(self, Vector3(0, 0.35, -8),
		Vector3(5, 0.5, 5), Color("#b7cbd4"))

	box(self, Vector3(0, 0.65, -8),
		Vector3(4.5, 0.16, 4.5), Color("#42bde9"))

	box(self, Vector3(0, 1.3, -8),
		Vector3(0.7, 1.6, 0.7), Color("#e0eef4"))

	ball(self, Vector3(0, 2.35, -8),
		0.62, Color("#69d7ff"))

	for i in range(8):
		var a = TAU * i / 8.0
		var p = Vector3(cos(a) * 1.5, 1.15, sin(a) * 1.5 - 8)
		ball(self, p, 0.16, Color("#b4efff"))

func car(index):
	var c = Node3D.new()
	add_child(c)

	var color = Palette[index % 8]

	box(c, Vector3(0, 0.55, 0),
		Vector3(1.0, 0.55, 1.8), color)

	box(c, Vector3(0, 0.95, 0),
		Vector3(0.85, 0.45, 1.0), Color("#c7e9f8"))

	for x in [-0.50, 0.50]:
		for z in [-0.55, 0.55]:
			ball(c, Vector3(x, 0.3, z),
				0.23, Color("#293348"))

	cars.append(c)

func generate():
	window_material = StandardMaterial3D.new()
	window_material.albedo_color = Color("#c5ebff")

	box(self, Vector3(0, -0.5, 0),
		Vector3(120, 1, 120), Color("#7dca68"))

	box(self, Vector3(0, 0.02, 0),
		Vector3(50, 0.12, 50), Color("#53617a"))

	box(self, Vector3(0, 0.1, 0),
		Vector3(35, 0.16, 35), Color("#9bdc72"))

	for n in [-12, 0, 12]:
		box(self, Vector3(n, 0.19, 0),
			Vector3(3.2, 0.04, 35), Color("#edd5a5"))

		box(self, Vector3(0, 0.2, n),
			Vector3(35, 0.04, 3.2), Color("#edd5a5"))

	for i in range(32):
		var pos = tile(i)
		var color = Palette[int(i / 4.0)]

		if i % 4 == 0:
			color = Color("#ffe59b")

		box(self, pos + Vector3.UP * 0.19,
			Vector3(4.82, 0.24, 4.82), color)

		box(self, pos + Vector3.UP * 0.33,
			Vector3(4.28, 0.08, 4.28), color.lightened(0.28))

		if i % 4 != 0:
			build(i, 0, -1, false)
		else:
			var marker = tile(i) + outside(i) * 6
			ball(self, marker + Vector3.UP * 1.4,
				1.25, Color("#ffc537"))

	for x in [-15, 15]:
		for z in [-15, -6, 6, 15]:
			tree(Vector3(x, 0.2, z))

	for x in [-9, 9]:
		for z in [-15, 15]:
			tree(Vector3(x, 0.2, z))

	for x in [-10, 10]:
		for z in [-10, 10]:
			lamp(Vector3(x, 0.2, z))

	fountain()

	for i in range(2 if low else 6):
		car(i)

	sun = DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-55, -35, 0)
	sun.light_energy = 1.0
	sun.shadow_enabled = false
	add_child(sun)

	var world = WorldEnvironment.new()
	environment = Environment.new()
	environment.background_mode = Environment.BG_COLOR
	environment.background_color = Color("#78cef9")
	environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	environment.ambient_light_color = Color("#fff1d7")
	environment.ambient_light_energy = 0.7
	world.environment = environment
	add_child(world)

	create_die()

func build(i, level, owner, mortgage):
	if lots.has(i):
		lots[i].queue_free()

	var b = Node3D.new()
	add_child(b)

	b.position = tile(i) + outside(i) * 7.3
	b.rotation.y = atan2(-outside(i).x, -outside(i).z)

	var heights = [2.8, 5.0, 7.8, 11.5, 16.0, 23.0]
	var h = heights[level]
	var color = Palette[int(i / 4.0)]

	if mortgage:
		color = Color("#8d949e")

	box(b, Vector3(0, 0.25, 0),
		Vector3(4.8, 0.5, 4.8), Color("#d3d9d9"))

	box(b, Vector3(0, h * 0.5 + 0.4, 0),
		Vector3(4, h, 4), color.lightened(0.22))

	box(b, Vector3(0, h + 0.5, 0),
		Vector3(4.4, 0.4, 4.4), color.darkened(0.24))

	box(b, Vector3(0, 1.2, 2.05),
		Vector3(0.9, 1.7, 0.1), Color("#435e7a"))

	var rows = level + 1

	for r in range(rows):
		var y = 1.6 + r * ((h - 1.1) / rows)

		for x in [-1.25, 1.25]:
			var window = box(b, Vector3(x, y, 2.04),
				Vector3(0.93, 0.86, 0.1), Color.WHITE)

			window.material_override = window_material

			if not low:
				box(b, Vector3(x, y - 0.55, 2.15),
					Vector3(1.10, 0.12, 0.35), Color.WHITE)

		if not low:
			for x in [-2.03, 2.03]:
				var side = box(b, Vector3(x, y, 0),
					Vector3(0.1, 0.8, 2.6), Color.WHITE)
				side.material_override = window_material

	box(b, Vector3(0, 2.25, 2.23),
		Vector3(2.2, 0.25, 0.8), color.darkened(0.15))

	if owner >= 0:
		box(b, Vector3(0, 0.7, 2.3),
			Vector3(3.9, 0.35, 0.25), Players[owner % 4])

	if level >= 2:
		box(b, Vector3(0, h + 1.1, 0),
			Vector3(2.6, 0.9, 2.5), color)

	if level >= 3:
		box(b, Vector3(0, h + 1.8, 0),
			Vector3(1.8, 0.6, 1.8), color.lightened(0.15))

	if level >= 4:
		box(b, Vector3(0, h + 3.3, 0),
			Vector3(0.20, 3.8, 0.20), Color("#e0e8ef"))

		ball(b, Vector3(0, h + 5.3, 0),
			0.25, Color("#ff524c"))

	if level >= 5:
		for x in [-1.4, 1.4]:
			box(b, Vector3(x, h + 1.9, 0),
				Vector3(0.55, 3.0, 0.6), Color("#ffcf46"))

	if levels.has(i) and level > levels[i]:
		b.scale.y = 0.25
		var tween = create_tween()
		tween.tween_property(b, "scale:y", 1.0, 0.85)\
			.set_trans(Tween.TRANS_BACK)\
			.set_ease(Tween.EASE_OUT)

	lots[i] = b
	levels[i] = level
	owner_colors[i] = owner
	mortgaged[i] = mortgage

func offset(index):
	return Vector3(
		-0.8 if index % 2 == 0 else 0.8,
		0.4,
		-0.8 if index < 2 else 0.8
	)

func player(id, index, piece, start_pos):
	var color = Players[index % 4]
	var a = Node3D.new()
	add_child(a)

	a.position = Vector3(index * 2 - 3, 0.25, 6)

	box(a, Vector3(0, 0.8, 0),
		Vector3(0.72, 0.86, 0.48), color)

	ball(a, Vector3(0, 1.55, 0),
		0.47, Color("#ffd2a8"))

	ball(a, Vector3(0, 1.8, 0.05),
		0.44, color)

	box(a, Vector3(0, 1.78, -0.32),
		Vector3(0.78, 0.12, 0.5), color)

	for x in [-0.17, 0.17]:
		ball(a, Vector3(x, 1.51, -0.435),
			0.065, Color("#243047"))

		box(a, Vector3(x, 0.28, 0),
			Vector3(0.28, 0.53, 0.38), Color("#344467"))

		box(a, Vector3(x, 0.095, -0.07),
			Vector3(0.3, 0.19, 0.5), Color("#f4f3ea"))

	for x in [-0.46, 0.46]:
		box(a, Vector3(x, 0.8, 0),
			Vector3(0.19, 0.68, 0.25), color)

		ball(a, Vector3(x, 0.42, 0),
			0.13, Color("#ffd2a8"))

	avatars[id] = a

	var p = Node3D.new()
	add_child(p)
	p.position = tile(start_pos) + offset(index)

	box(p, Vector3(0, 0.14, 0),
		Vector3(1, 0.28, 1), color)

	match piece % 4:
		0:
			box(p, Vector3(0, 0.5, 0),
				Vector3(1.05, 0.45, 0.65), color)
			box(p, Vector3(0, 0.85, 0),
				Vector3(0.55, 0.32, 0.6), Color.WHITE)

		1:
			ball(p, Vector3(0, 0.75, 0), 0.46, color)
			for x in [-0.24, 0.24]:
				ball(p, Vector3(x, 1.15, 0), 0.19, color)

		2:
			box(p, Vector3(0, 0.8, 0),
				Vector3(0.48, 1.2, 0.48), color)
			ball(p, Vector3(0, 1.42, 0), 0.25, Color.WHITE)

		3:
			ball(p, Vector3(0, 0.7, 0), 0.42, color)
			box(p, Vector3(0, 1.19, 0),
				Vector3(0.74, 0.23, 0.74), Color("#ffd345"))

	pawns[id] = p

func move_pawn(id, start, steps, index):
	if not pawns.has(id):
		return

	var p = pawns[id]
	var tween = create_tween()

	tween.tween_interval(0.9)

	for n in range(1, steps + 1):
		var target = tile(start + n) + offset(index)
		var prev = tile(start + n - 1) + offset(index)
		var middle = prev.lerp(target, 0.5) + Vector3.UP * 1.15

		tween.tween_property(p, "position", middle, 0.13)
		tween.tween_property(p, "position", target, 0.13)

func create_die():
	die = Node3D.new()
	add_child(die)
	die.position = Vector3(0, 1.35, 0)

	box(die, Vector3.ZERO,
		Vector3(2.2, 2.2, 2.2), Color("#fff5db"))

	var faces = [
		[Vector3.UP, Vector3.RIGHT, Vector3.BACK, 1],
		[Vector3.DOWN, Vector3.RIGHT, Vector3.FORWARD, 6],
		[Vector3.BACK, Vector3.RIGHT, Vector3.UP, 2],
		[Vector3.FORWARD, Vector3.RIGHT, Vector3.DOWN, 5],
		[Vector3.RIGHT, Vector3.BACK, Vector3.UP, 3],
		[Vector3.LEFT, Vector3.FORWARD, Vector3.UP, 4]
	]

	for face in faces:
		var value = face[3]
		var dots = []

		if value % 2 == 1:
			dots.append(Vector2.ZERO)

		if value >= 2:
			dots.append(Vector2(-1, -1))
			dots.append(Vector2(1, 1))

		if value >= 4:
			dots.append(Vector2(-1, 1))
			dots.append(Vector2(1, -1))

		if value == 6:
			dots.append(Vector2(-1, 0))
			dots.append(Vector2(1, 0))

		for dot in dots:
			var pos = face[0] * 1.11
			pos += face[1] * dot.x * 0.55
			pos += face[2] * dot.y * 0.55
			ball(die, pos, 0.145, Color("#302b48"))

func throw_die(value):
	var rotations = [
		Vector3.ZERO,
		Vector3.ZERO,
		Vector3(-90, 0, 0),
		Vector3(0, 0, 90),
		Vector3(0, 0, -90),
		Vector3(90, 0, 0),
		Vector3(180, 0, 0)
	]

	die.rotation_degrees = Vector3.ZERO

	var t = create_tween()
	t.set_parallel(true)

	t.tween_property(die, "rotation_degrees",
		rotations[value] + Vector3(720, 720, 360), 0.90)

	t.tween_property(die, "position",
		Vector3(0, 5.6, 0), 0.35)\
		.set_trans(Tween.TRANS_QUAD)\
		.set_ease(Tween.EASE_OUT)

	var fall = create_tween()
	fall.tween_interval(0.35)

	fall.tween_property(die, "position",
		Vector3(0, 1.35, 0), 0.55)\
		.set_trans(Tween.TRANS_BOUNCE)\
		.set_ease(Tween.EASE_OUT)

func _process(delta):
	if sun == null:
		return

	clock += delta
	day_timer += delta

	if day_timer > 0.25:
		day_timer = 0.0

		var daylight = 0.5 + 0.5 * cos(clock / 75.0)
		sun.light_energy = 0.16 + daylight * 0.93

		environment.background_color = Color("#162a51").lerp(
			Color("#78cef9"), daylight)

		environment.ambient_light_energy = 0.34 + 0.38 * daylight

		window_material.albedo_color = Color("#ffe49d").lerp(
			Color("#c5ebff"), daylight)

	for i in range(cars.size()):
		var distance = fposmod(clock * 4.5 + i * 27.0, 188.0)
		var side = int(distance / 47.0)
		var n = fposmod(distance, 47.0)
		var c = cars[i]

		match side:
			0:
				c.position = Vector3(-23.5 + n, 0.12, 23.5)
				c.rotation.y = PI / 2
			1:
				c.position = Vector3(23.5, 0.12, 23.5 - n)
				c.rotation.y = 0
			2:
				c.position = Vector3(23.5 - n, 0.12, -23.5)
				c.rotation.y = PI / 2
			3:
				c.position = Vector3(-23.5, 0.12, -23.5 + n)
				c.rotation.y = 0
''')

write("Main.gd", r'''
extends Node3D

const CityScript = preload("res://City.gd")
const Economy = preload("res://Economy.gd")
const Network = preload("res://Network.gd")

const SAVE = "user://millioncity_v2.save"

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
var pitch = 0.42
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

func _ready():
	randomize()
	Engine.max_fps = 30

	eco = Economy.new()
	net = Network.new()
	add_child(net)

	net.roster_changed.connect(refresh_roster)
	net.snapshot_received.connect(apply_state)
	net.request_received.connect(server_action)
	net.movement.connect(receive_move)
	net.notice.connect(notice)
	net.disconnected.connect(player_left)

	cam = Camera3D.new()
	add_child(cam)
	cam.current = true
	cam.fov = 70
	cam.position = Vector3(0, 35, 40)
	cam.look_at(Vector3.ZERO)

	ui = CanvasLayer.new()
	add_child(ui)

	make_menu()
	make_hud()
	make_catalog()
	make_stats()
	make_stick()

func style(color, radius = 16):
	var s = StyleBoxFlat.new()
	s.bg_color = color
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 12
	s.content_margin_right = 12
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s

func panel(position_2d, size):
	var p = PanelContainer.new()
	p.position = position_2d
	p.custom_minimum_size = size
	p.add_theme_stylebox_override(
		"panel", style(Color(0.075, 0.135, 0.265, 0.96), 22))
	ui.add_child(p)
	return p

func text(parent, value, font_size = 19):
	var l = Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_outline_color", Color("#203154"))
	l.add_theme_constant_override("outline_size", 4)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l

func button(parent, title, callback, width = 105):
	var b = Button.new()
	b.text = title
	b.custom_minimum_size = Vector2(width, 48)

	b.add_theme_font_size_override("font_size", 18)

	b.add_theme_stylebox_override(
		"normal", style(Color("#396fd0"), 14))

	b.add_theme_stylebox_override(
		"hover", style(Color("#558df4"), 14))

	b.add_theme_stylebox_override(
		"pressed", style(Color("#234994"), 14))

	b.add_theme_stylebox_override(
		"disabled", style(Color("#405077"), 14))

	b.pressed.connect(callback)
	parent.add_child(b)
	return b

func row(parent):
	var r = HBoxContainer.new()
	r.add_theme_constant_override("separation", 8)
	parent.add_child(r)
	return r

func make_menu():
	menu = panel(Vector2(310, 18), Vector2(660, 680))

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

	lobby = text(v, "Версия 0.2 • 2–4 игрока • Android", 16)
	lobby.custom_minimum_size = Vector2(610, 60)
	lobby.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func make_hud():
	hud = panel(Vector2(12, 10), Vector2(1020, 86))
	hud.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var v = VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.add_child(v)

	info = text(v, "", 20)
	message = text(v, "", 18)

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
		start_button.disabled = net.roster.size() < 2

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
	if not multiplayer.is_server() or net.roster.size() < 2:
		return

	network_started = true
	eco.create(net.roster.keys(), net.roster)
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

	if data.get("version", 0) != 2:
		notice("Несовместимая версия сохранения.")
		return

	local = true
	eco.s = data
	apply_state(data.duplicate(true))

func initialize():
	city = CityScript.new()
	city.low = not quality.button_pressed
	add_child(city)
	city.generate()

	Engine.max_fps = 30 if city.low else 60

	for id in state.order:
		var p = state.people[id]
		city.player(id, state.order.find(id), p.piece, p.pos)

	menu.hide()
	hud.show()
	actions.show()
	jump_button.show()
	playing = true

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

		city.throw_die(state.dice)
		city.move_pawn(
			mover,
			old.people[mover].pos,
			state.dice,
			state.order.find(mover)
		)

		animation_lock = 0.9 + state.dice * 0.26

		if OS.has_feature("mobile"):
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

	refresh_ui()

func server_action(id, cmd, data):
	if not local and not multiplayer.is_server():
		return

	eco.action(id, cmd, data)

	if local:
		apply_state(eco.s.duplicate(true))
	else:
		net.publish(eco.s)

func send(cmd, data = {}):
	if animation_lock > 0.0:
		return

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

	city.avatars[id].position = pos
	city.avatars[id].rotation.y = angle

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
		details.text += "\nГородское событие"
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
		jump_velocity = 7.4

func reset_fingers():
	finger = -1
	camera_finger = -1
	joystick = Vector2.ZERO

	if stick_base != null:
		stick_base.hide()
		stick_knob.hide()

	if holding_die and city != null:
		city.die.position = Vector3(0, 1.35, 0)

	holding_die = false
	die_finger = -1

func return_menu():
	if multiplayer.multiplayer_peer != null:
		multiplayer.multiplayer_peer.close()

	get_tree().reload_current_scene()

func can_roll():
	return playing and state.phase == "roll" and \
		state.order[state.turn] == self_id and \
		state.trade.is_empty() and animation_lock <= 0.0

func _unhandled_input(event):
	if not playing or catalog.visible or stats.visible:
		return

	if event is InputEventScreenTouch:
		if event.pressed:
			var die_screen = cam.unproject_position(city.die.global_position)

			if can_roll() and not cam.is_position_behind(city.die.global_position) and \
					event.position.distance_to(die_screen) < 95.0:
				holding_die = true
				die_finger = event.index

			elif event.position.x < 600 and finger == -1:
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
			yaw -= event.relative.x * 0.006
			pitch = clampf(pitch + event.relative.y * 0.004, 0.1, 1.2)

	if event is InputEventMouseMotion:
		if Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT):
			yaw -= event.relative.x * 0.006
			pitch = clampf(pitch + event.relative.y * 0.004, 0.1, 1.2)

func _input(event):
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

			if can_roll():
				send("roll")

func _process(delta):
	if not playing or not city.avatars.has(self_id):
		return

	animation_lock = maxf(0.0, animation_lock - delta)

	var avatar = city.avatars[self_id]
	var keyboard = Input.get_vector(
		"ui_left",
		"ui_right",
		"ui_up",
		"ui_down"
	)

	var axis = (joystick + keyboard).limit_length()

	if catalog.visible or stats.visible or not state.people[self_id].alive:
		axis = Vector2.ZERO

	var direction = Vector3(axis.x, 0, axis.y)
	direction = direction.rotated(Vector3.UP, yaw)

	if direction.length() > 0.05:
		var next = avatar.position + direction * delta * 6.5

		next.x = clampf(next.x, -17.0, 17.0)
		next.z = clampf(next.z, -17.0, 17.0)

		if abs(next.x) < 2.9 and abs(next.z + 8.0) < 2.9:
			next.x = avatar.position.x
			next.z = avatar.position.z

		avatar.position = next
		avatar.rotation.y = atan2(-direction.x, -direction.z)

	jump_velocity -= 17.0 * delta
	avatar.position.y += jump_velocity * delta

	if avatar.position.y < 0.25:
		avatar.position.y = 0.25
		jump_velocity = 0.0

	if holding_die:
		var hand = avatar.position + Vector3.UP * 2.2
		hand += Vector3(0.8, 0, -1.6).rotated(Vector3.UP, yaw)

		city.die.position = city.die.position.lerp(
			hand, minf(1.0, delta * 15.0))

		city.die.rotate_y(delta * 2.2)

	send_timer += delta

	if send_timer >= 0.09 and not local:
		send_timer = 0.0
		net.send_move(avatar.position, avatar.rotation.y)

	if overview:
		cam.position = Vector3(0, 48, 38).rotated(Vector3.UP, yaw)
		cam.look_at(Vector3.ZERO)

	else:
		var target = avatar.position + Vector3.UP * 1.45
		var offset = Vector3(0, sin(pitch) * 6.7, cos(pitch) * 6.7)
		offset = offset.rotated(Vector3.UP, yaw)

		cam.position = target + offset
		cam.look_at(target)
''')

write("README.txt", '''
ГОРОД МИЛЛИОНЕРОВ 3D
Версия 0.2

Оригинальная многопользовательская экономическая игра.

Движок: Godot 4.3
Рендерер: Compatibility
Платформа: Android ARM32 / ARM64

Управление:
Левая сторона — перемещение.
Правая сторона — вращение камеры.
Прыжок — подпрыгнуть.
Обзор — общий вид города.
Город — каталог недвижимости.
Финансы — статистика и сохранение.

Игровые правила:
Каждый предприниматель получает 2200 монет.
В начале хода игрок бросает кубик.
Фишка перемещается независимо от персонажа.
За прохождение полного круга начисляется 280 монет.

Свободный участок можно приобрести или выставить на аукцион.
Аренда выплачивается владельцу участка.
Полный район даёт бонус к аренде 35%.
Участок можно улучшить пять раз.

Залог доступен после продажи всех улучшений.
Заложенное имущество не приносит аренду.
Стоимость залога составляет 50% базовой цены.
Стоимость выкупа составляет 60% базовой цены.

Если игрок не может оплатить обязательный платёж,
он объявляется банкротом.
Побеждает последний оставшийся предприниматель.

Мультиплеер:
Хозяин создаёт комнату.
Остальные подключаются к общей сети Wi-Fi.
Для подключения вводится IP-адрес хозяина.
Порт UDP 27840.

Это предварительная версия.
Физическая модель броска заменена анимацией.
В сетевой игре результат определяет хозяин комнаты.
Сохранение доступно для игры на одном устройстве.
''')

print()
print("Million City 3D project generated.")
print("Project directory:", ROOT.resolve())