extends Node

signal roster_changed
signal snapshot_received(data)
signal request_received(id, cmd, data)
signal movement(id, pos, angle)
signal notice(text)
signal disconnected(id)
signal emotion_received(id, kind)
signal die_transform_received(transform_data, is_final)
signal die_started
signal sitting_received(id, bench_index)

var last_sit_times = {}

var emotion_times = {}

const EMOTIONS = [
	"wave",
	"dance",
	"happy",
	"spin",
	"bounce"
]

const PORT = 27840

var roster = {}
var lobby_options = {}
const PROTOCOL_VERSION = 100
signal options_changed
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
	lobby_options = {
		1: {"piece": 0, "ready": false}
	}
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
	register.rpc_id(1, nickname, PROTOCOL_VERSION)

func _failed():
	notice.emit("Не удалось подключиться.")

func _lost():
	notice.emit("Связь с хозяином потеряна.")

func _left(id):
	if not multiplayer.is_server():
		return

	roster.erase(id)
	lobby_options.erase(id)
	broadcast_options()
	update_roster.rpc(roster)
	roster_changed.emit()

	if started:
		disconnected.emit(id)

@rpc("any_peer", "call_remote", "reliable")
func register(player_name: String, protocol: int):
	if not multiplayer.is_server():
		return

	var id = multiplayer.get_remote_sender_id()

	if started or roster.size() >= 4 or protocol != PROTOCOL_VERSION:
		multiplayer.multiplayer_peer.disconnect_peer(id)
		return

	roster[id] = player_name.left(16)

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
	broadcast_options()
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

	for key in [
		"lot", "price", "power", "angle", "bench",
		"target", "give_cash", "take_cash"
	]:
		if data.has(key) and typeof(data[key]) == TYPE_INT:
			clean[key] = data[key]

	for key in ["give", "take"]:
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
func send_emotion(kind):
	if not started or not EMOTIONS.has(kind):
		return

	if multiplayer.is_server():
		relay_emotion.rpc(1, kind)
	else:
		request_emotion.rpc_id(1, kind)


@rpc("any_peer", "call_remote", "reliable")
func request_emotion(kind: String):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	if not EMOTIONS.has(kind):
		return

	var now = Time.get_ticks_msec()

	if now - emotion_times.get(id, -1000) < 350:
		return

	emotion_times[id] = now

	emotion_received.emit(id, kind)
	relay_emotion.rpc(id, kind)


@rpc("authority", "call_remote", "reliable")
func relay_emotion(id: int, kind: String):
	if id == multiplayer.get_unique_id():
		return

	if not EMOTIONS.has(kind):
		return

	emotion_received.emit(id, kind)
func broadcast_die_start():
	if multiplayer.is_server() and started:
		remote_die_start.rpc()


@rpc("authority", "call_remote", "reliable")
func remote_die_start():
	die_started.emit()


func broadcast_die_pose(pose, final_pose = false):
	if not multiplayer.is_server() or not started:
		return

	if final_pose:
		final_die_pose.rpc(pose)
	else:
		current_die_pose.rpc(pose)


@rpc("authority", "call_remote", "unreliable_ordered")
func current_die_pose(pose: Transform3D):
	if pose.is_finite():
		die_transform_received.emit(pose, false)


@rpc("authority", "call_remote", "reliable")
func final_die_pose(pose: Transform3D):
	if pose.is_finite():
		die_transform_received.emit(pose, true)


func send_sitting(bench_index):
	if not started:
		return

	if multiplayer.is_server():
		relay_sitting.rpc(1, bench_index)
	else:
		request_sitting.rpc_id(1, bench_index)


@rpc("any_peer", "call_remote", "reliable")
func request_sitting(bench_index: int):
	if not multiplayer.is_server() or not started:
		return

	var id = multiplayer.get_remote_sender_id()

	if not roster.has(id):
		return

	if bench_index < -1 or bench_index > 3:
		return

	var now = Time.get_ticks_msec()

	if now - last_sit_times.get(id, -1000) < 150:
		return

	last_sit_times[id] = now

	sitting_received.emit(id, bench_index)
	relay_sitting.rpc(id, bench_index)


@rpc("authority", "call_remote", "reliable")
func relay_sitting(id: int, bench_index: int):
	if id != multiplayer.get_unique_id():
		sitting_received.emit(id, bench_index)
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
