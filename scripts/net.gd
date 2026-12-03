extends Node
## Autoload "Net": LAN networking (host + join by IP) and input setup.

const DEFAULT_PORT := 24680
const MAX_PLAYERS := 4

signal net_ready(is_host: bool)
signal net_failed(message: String)
signal server_lost

var player_name := "Mayor"


func _ready() -> void:
	_setup_input()
	multiplayer.connected_to_server.connect(func(): net_ready.emit(false))
	multiplayer.connection_failed.connect(func(): _reset(); net_failed.emit("Could not connect. Check the IP, that the host is running, and the firewall."))
	multiplayer.server_disconnected.connect(func(): _reset(); server_lost.emit())


func host(port: int) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_server(port, MAX_PLAYERS - 1)
	if err != OK:
		return "Could not host on port %d (error %d). Is another game already running?" % [port, err]
	multiplayer.multiplayer_peer = peer
	net_ready.emit.call_deferred(true)
	return ""


func join(ip: String, port: int) -> String:
	var peer := ENetMultiplayerPeer.new()
	var err := peer.create_client(ip.strip_edges(), port)
	if err != OK:
		return "Could not start connecting (error %d)." % err
	multiplayer.multiplayer_peer = peer
	return ""


func is_host() -> bool:
	return multiplayer.has_multiplayer_peer() and multiplayer.is_server()


func _reset() -> void:
	multiplayer.multiplayer_peer = null


## The local network addresses the host can tell friends to join.
func lan_addresses() -> Array:
	var out := []
	for a in IP.get_local_addresses():
		if a.contains(":"):
			continue
		if a.begins_with("192.168.") or a.begins_with("10.") or a.begins_with("172."):
			out.append(a)
	if out.is_empty():
		out.append("127.0.0.1")
	return out


func _setup_input() -> void:
	_bind("move_forward", [KEY_W, KEY_UP])
	_bind("move_back", [KEY_S, KEY_DOWN])
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("jump", [KEY_SPACE])
	_bind("sprint", [KEY_SHIFT])
	_bind("interact", [KEY_E])
	_bind("interact_alt", [KEY_Q])
	_bind("drop", [KEY_G])
	_bind("help", [KEY_F1])
	_bind("render_scale", [KEY_F2])
	_bind("map", [KEY_M])
	_bind("paper", [KEY_N])


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
