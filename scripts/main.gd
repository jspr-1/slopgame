extends Node
## Game flow and networking glue.
## The host runs the Simulation and sends snapshots; everyone (host included) shows them.
## Command line (after "--"): --host, --join=IP, --name=NAME, --port=N, --autotest=SECONDS

const SPAWN := Vector3(0, 0.2, 4.5)

var world: World
var sim: Simulation
var player: Player
var hud: HUD
var panel: MayorPanel
var menu: Menu
var ui: CanvasLayer
var state := {}
var names := {}
var port := Net.DEFAULT_PORT
var _client_hour := 7.0
var _client_speed := 1.0
var _dyn_timer := 0.0
var _state_timer := 0.0
var _send_timer := 0.0
var _interact_target = null
var _autotest := -1.0
var _start_speed := 1.0
var _shot_path := ""
var _shot_at := 6.0
var _pose := []
var _start_hour := -1.0
var _shot_panel := ""
var _scale_i := 0


func _ready() -> void:
	ui = CanvasLayer.new()
	ui.layer = 5
	add_child(ui)
	var root_ui := Control.new()
	root_ui.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root_ui.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root_ui.theme = UITheme.make()
	root_ui.name = "UI"
	ui.add_child(root_ui)
	Net.net_ready.connect(_on_net_ready)
	Net.net_failed.connect(func(m): if menu: menu.set_status(m))
	Net.server_lost.connect(func(): _back_to_menu("The host closed the game."))
	multiplayer.peer_connected.connect(_on_peer_connected)
	multiplayer.peer_disconnected.connect(_on_peer_disconnected)
	_show_menu()
	_parse_args()


func _ui_root() -> Control:
	return ui.get_node("UI")


func _parse_args() -> void:
	var host := false
	var join_ip := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--name="):
			Net.player_name = a.substr(7)
		elif a.begins_with("--port="):
			port = a.substr(7).to_int()
		elif a == "--host":
			host = true
		elif a.begins_with("--join="):
			join_ip = a.substr(7)
		elif a.begins_with("--shot="):
			_shot_path = a.substr(7)
		elif a.begins_with("--shot-at="):
			_shot_at = a.substr(10).to_float()
		elif a.begins_with("--pose="):
			_pose = Array(a.substr(7).split_floats(","))
		elif a.begins_with("--panel="):
			_shot_panel = a.substr(8)
		elif a.begins_with("--hour="):
			_start_hour = a.substr(7).to_float()
		elif a.begins_with("--speed="):
			_start_speed = a.substr(8).to_float()
		elif a.begins_with("--autotest="):
			_autotest = a.substr(11).to_float()
	if host:
		_host(Net.player_name, port)
	elif join_ip != "":
		_join(Net.player_name, join_ip, port)


func _show_menu() -> void:
	menu = Menu.new()
	_ui_root().add_child(menu)
	menu.host_pressed.connect(_host)
	menu.join_pressed.connect(_join)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _host(pname: String, p: int) -> void:
	if pname != "":
		Net.player_name = pname
	port = p
	var err := Net.host(p)
	if err != "" and menu:
		menu.set_status(err)
	if err != "":
		print("HOST ERROR: ", err)


func _join(pname: String, ip: String, p: int) -> void:
	if pname != "":
		Net.player_name = pname
	port = p
	var err := Net.join(ip, p)
	if menu:
		menu.set_status(err if err != "" else "Connecting to %s:%d ..." % [ip, p], err == "")


func _on_net_ready(is_host: bool) -> void:
	if menu:
		menu.queue_free()
		menu = null
	world = World.new()
	world.name = "World"
	add_child(world)
	if is_host:
		sim = Simulation.new()
		sim.name = "Sim"
		add_child(sim)
		sim.speed = _start_speed
		if _start_hour >= 0.0:
			sim.minutes = _start_hour * 60.0
	player = Player.new()
	player.name = "LocalPlayer"
	add_child(player)
	player.global_position = SPAWN + Vector3(randf_range(-3, 3), 0, randf_range(0, 2))
	player.yaw = 0.0
	hud = HUD.new()
	_ui_root().add_child(hud)
	panel = MayorPanel.new()
	_ui_root().add_child(panel)
	panel.action.connect(send_action)
	panel.closed.connect(_on_panel_closed)
	if is_host:
		hud.set_host_info(Net.lan_addresses(), port)
		print("Hosting on ", Net.lan_addresses(), " port ", port)
	else:
		print("Connected to host as ", Net.player_name)
	if _pose.size() >= 5:
		player.global_position = Vector3(_pose[0], _pose[1], _pose[2])
		player.yaw = deg_to_rad(_pose[3])
		player.pitch = deg_to_rad(_pose[4])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_window().title = "Village Mayors - " + ("hosting" if is_host else "joined") + " as " + Net.player_name


func _back_to_menu(msg: String) -> void:
	for n in [world, sim, player, hud, panel]:
		if is_instance_valid(n):
			n.queue_free()
	world = null
	sim = null
	player = null
	hud = null
	panel = null
	state = {}
	_show_menu()
	menu.set_status(msg)


# ---------------------------------------------------------------- per frame

func _process(delta: float) -> void:
	if _autotest > 0.0:
		_autotest -= delta
		if _autotest <= 0.0:
			_print_autotest()
			get_tree().quit()
	if world == null:
		return
	if _shot_path != "":
		_shot_at -= delta
		if _shot_panel != "" and _shot_at < 1.0 and not state.is_empty():
			var parts := _shot_panel.split(":")
			_open_panel(parts[0], parts[1] if parts.size() > 1 else "", parts[2] if parts.size() > 2 else "")
			_shot_panel = ""
		if _shot_at <= 0.0:
			get_viewport().get_texture().get_image().save_png(_shot_path)
			print("SHOT saved ", _shot_path)
			_shot_path = ""
			get_tree().quit()
	var peers := multiplayer.get_peers().size() > 0
	if sim:
		var d := sim.dynamic_packet()
		world.set_time(d[0])
		world.apply_npcs(d[1], d[2], d[3], d[4])
		world.apply_trucks(d[5], d[6], d[7], d[8])
		_dyn_timer -= delta
		if peers and _dyn_timer <= 0.0:
			_dyn_timer = 0.1
			_rx_dynamic.rpc(d[0], d[1], d[2], d[3], d[4], d[5], d[6], d[7], d[8])
		_state_timer -= delta
		if _state_timer <= 0.0 or (sim.dirty and _state_timer < 0.8):
			_state_timer = 1.0
			sim.dirty = false
			var s := sim.public_state()
			_apply_state(s)
			if peers:
				_rx_state.rpc(s)
	else:
		_client_hour = fmod(_client_hour + delta * Simulation.GAME_MIN_PER_SEC * _client_speed / 60.0, 24.0)
		world.set_time(_client_hour)
	if player:
		_send_timer -= delta
		if peers and _send_timer <= 0.0:
			_send_timer = 0.05
			_rx_player.rpc(player.global_position, player.yaw, Net.player_name)
		_update_interaction()


func _update_interaction() -> void:
	if panel.visible:
		hud.set_prompt("")
		_interact_target = null
		return
	var p := player.global_position
	var best = null
	var best_d := 1e9
	for it in world.interactables:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d < it["radius"] and absf(p.y + 1.0 - ip.y) < 3.0 and d < best_d:
			best = it
			best_d = d
	_interact_target = best
	hud.set_prompt(("[E]  " + best["text"]) if best != null else "")


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if event.is_action_pressed("ui_cancel"):
		if panel.visible:
			panel.close_panel()
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not panel.visible and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact") and not panel.visible and _interact_target != null:
		_interact(_interact_target)
	elif event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("render_scale"):
		_scale_i = (_scale_i + 1) % 3
		var sc: float = [1.0, 0.77, 0.59][_scale_i]
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if sc == 1.0 else Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = sc
		hud.toast("Render scale %d%%" % int(sc * 100), 2.0)


func _interact(it: Dictionary) -> void:
	match it["kind"]:
		"dashboard":
			_open_panel("Overview")
		"business":
			_open_panel("Businesses", it["id"])
		"lot":
			_open_panel("Build", "", it["id"])
		_:
			hud.toast(it["text"], 4.0)


func _open_panel(tab: String, biz := "", lot := "") -> void:
	if state.is_empty():
		hud.toast("Waiting for the village data from the host...", 3.0)
		return
	panel.update_state(state)
	panel.open(tab, biz, lot)
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _on_panel_closed() -> void:
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_state(s: Dictionary) -> void:
	state = s
	_client_hour = s["hour"]
	_client_speed = s["speed"]
	world.apply_state(s)
	hud.update_state(s)
	panel.update_state(s)


func send_action(a: Dictionary) -> void:
	if multiplayer.is_server():
		if sim:
			sim.apply_action(a, Net.player_name)
	else:
		_rx_action.rpc_id(1, a)


# ---------------------------------------------------------------- network messages

func _on_peer_connected(id: int) -> void:
	if sim:
		_rx_state.rpc_id(id, sim.public_state())
	if hud:
		hud.toast("A mayor joined the village.", 4.0)


func _on_peer_disconnected(id: int) -> void:
	if world:
		world.remove_remote(id)
	if hud:
		hud.toast("%s left the village." % names.get(id, "A mayor"), 4.0)
	names.erase(id)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rx_dynamic(h: float, ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, vis: PackedByteArray, tids: PackedInt32Array, tpos: PackedVector3Array, tyaw: PackedFloat32Array, tkind: PackedByteArray) -> void:
	if world == null:
		return
	if absf(h - _client_hour) > 0.05 and absf(h - _client_hour) < 23.0:
		_client_hour = h
	world.apply_npcs(ids, pos, yaw, vis)
	world.apply_trucks(tids, tpos, tyaw, tkind)


@rpc("authority", "call_remote", "reliable")
func _rx_state(s: Dictionary) -> void:
	if world:
		_apply_state(s)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rx_player(pos: Vector3, yaw: float, pname: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	names[id] = pname
	if world:
		world.update_remote(id, pos, yaw, pname)


@rpc("any_peer", "call_remote", "reliable")
func _rx_action(a: Dictionary) -> void:
	if multiplayer.is_server() and sim:
		sim.apply_action(a, names.get(multiplayer.get_remote_sender_id(), "A mayor"))


func _print_autotest() -> void:
	print("AUTOTEST is_host=", multiplayer.is_server(), " has_state=", not state.is_empty())
	if world:
		print("AUTOTEST npcs_visible_to_me=", world.npc_views.size(), " trucks=", world.truck_views.size(), " remote_mayors=", world.remote_views.size(), " interactables=", world.interactables.size())
	if not state.is_empty():
		print("AUTOTEST ", state["clock"], " pop=", state["pop"], "/", state["cap"], " treasury=", int(state["treasury"]), " happy=", snappedf(state["happiness"], 0.01), " employed=", state["employed"], "/", state["jobs_total"])
		var st: Dictionary = state["biz"]["store"]
		print("AUTOTEST store cash=", int(st["cash"]), " prices=", st["prices"], " stock=", st["stock"], " sold_today=", st["sold_today"])
		print("AUTOTEST depot stock=", state["biz"]["warehouse"]["stock"], " cash=", int(state["biz"]["warehouse"]["cash"]))
		print("AUTOTEST farm cash=", int(state["biz"]["farm"]["cash"]), " produced=", state["biz"]["farm"]["produced_today"])
		for e in state["events"].slice(-8):
			print("AUTOTEST event ", e["t"], " ", e["text"])
