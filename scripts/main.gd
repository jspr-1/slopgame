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
var planning: PlanningTable
var map: RegionMap
var advisor: AdvisorPanel
var paper: Newspaper
var minigame: MiniGame
var profile: ProfileCard
var campaign: CampaignPanel
var _profile_timer := 0.0
var _viewer_timer := 0.0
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
var _hold_timer := 0.0
var _held_kind := ""
var _held_node: Node3D
var _shot_planning := false
var _test_script := ""
var _shot_map := ""
var _shot_hover := ""
var _shot_open := ""
var _cams: Array = []          # --cam=x,y,z,yaw,pitch[,fov] (repeatable): free cameras for screenshots
var _cam_node: Camera3D
var _shot_tip := Vector2(-1, -1)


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
	var tip := Tip.new()
	tip.root = root_ui
	add_child(tip)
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
		elif a.begins_with("--cam="):
			_cams.append(Array(a.substr(6).split_floats(",")))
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
		elif a == "--planning":
			_shot_planning = true
		elif a.begins_with("--map="):
			_shot_map = a.substr(6)
		elif a.begins_with("--tip="):
			var xy := a.substr(6).split_floats(",")
			_shot_tip = Vector2(xy[0], xy[1])
		elif a.begins_with("--open="):
			_shot_open = a.substr(7)
		elif a.begins_with("--script="):
			_test_script = a.substr(9)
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
		sim.politics.join(1, Net.player_name)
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
	planning = PlanningTable.new()
	_ui_root().add_child(planning)
	planning.action.connect(send_action)
	planning.closed.connect(_on_panel_closed)
	map = RegionMap.new()
	_ui_root().add_child(map)
	map.world = world
	map.player = player
	map.action.connect(send_action)
	map.closed.connect(_on_panel_closed)
	advisor = AdvisorPanel.new()
	_ui_root().add_child(advisor)
	advisor.action.connect(send_action)
	advisor.closed.connect(_on_panel_closed)
	paper = Newspaper.new()
	_ui_root().add_child(paper)
	paper.closed.connect(_on_panel_closed)
	minigame = MiniGame.new()
	_ui_root().add_child(minigame)
	minigame.action.connect(send_action)
	minigame.closed.connect(_on_panel_closed)
	profile = ProfileCard.new()
	_ui_root().add_child(profile)
	profile.action.connect(func(a): send_action(a); _profile_timer = 0.3)
	profile.closed.connect(_on_panel_closed)
	campaign = CampaignPanel.new()
	_ui_root().add_child(campaign)
	campaign.action.connect(send_action)
	campaign.closed.connect(_on_panel_closed)
	campaign.open_ui.connect(func(tab): campaign.visible = false; _open_panel(tab))
	panel.stamp.connect(_stamp)
	panel.ui.connect(_ui_request)
	advisor.stamp.connect(_stamp)
	advisor.ui.connect(_ui_request)
	paper.stamp.connect(_stamp)
	map.stamp.connect(_stamp)
	if is_host:
		hud.set_host_info(Net.lan_addresses(), port)
		print("Hosting on ", Net.lan_addresses(), " port ", port)
	else:
		print("Connected to host as ", Net.player_name)
	if _shot_path != "":
		hud.toggle_help()
	if _pose.size() >= 5:
		player.global_position = Vector3(_pose[0], _pose[1], _pose[2])
		player.yaw = deg_to_rad(_pose[3])
		player.pitch = deg_to_rad(_pose[4])
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	get_window().title = "Village Mayors - " + ("hosting" if is_host else "joined") + " as " + Net.player_name


## Screenshots from free cameras: one PNG per --cam, named <shot>_<n>.png. The HUD is hidden.
func _cam_shots() -> void:
	if _cam_node == null:
		_cam_node = Camera3D.new()
		_cam_node.near = 0.05
		_cam_node.far = 900.0
		world.add_child(_cam_node)
		_cam_node.current = true
		hud.visible = false
		_cam_node.set_meta("i", 0)
		_cam_node.set_meta("wait", 0)
	var i: int = _cam_node.get_meta("i")
	var c: Array = _cams[mini(i, _cams.size() - 1)]
	_cam_node.global_position = Vector3(c[0], c[1], c[2])
	_cam_node.rotation = Vector3(deg_to_rad(c[4]), deg_to_rad(c[3]), 0)
	_cam_node.fov = c[5] if c.size() > 5 else 60.0
	if _shot_at > 0.0:
		return
	# give the renderer a few frames at each new pose (shadows, LOD)
	var wait: int = _cam_node.get_meta("wait") + 1
	_cam_node.set_meta("wait", wait)
	if wait < 6:
		return
	_cam_node.set_meta("wait", 0)
	var out := _shot_path.get_basename() + "_%d.png" % i
	get_viewport().get_texture().get_image().save_png(out)
	print("SHOT saved ", out)
	i += 1
	_cam_node.set_meta("i", i)
	if i >= _cams.size():
		_shot_path = ""
		get_tree().quit()


func _back_to_menu(msg: String) -> void:
	for n in [world, sim, player, hud, panel, planning, map, advisor, paper, minigame, profile, campaign]:
		if is_instance_valid(n):
			n.queue_free()
	world = null
	sim = null
	player = null
	hud = null
	panel = null
	planning = null
	map = null
	advisor = null
	paper = null
	minigame = null
	profile = null
	campaign = null
	_held_kind = ""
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
		if _shot_map != "" and _shot_at < 2.5 and not state.is_empty():
			_open_map()
			var parts0 := _shot_map.split(":")
			map.z = 0.0 if parts0[0] == "town" else (float(parts0[0]) if parts0[0].is_valid_float() else 1.0)
			map.cam = Region.BOUNDS.get_center() if map.z > 0.9 else Vector2(0.4, 0.0) * map.z
			if parts0.size() > 1:
				map.selected_node = parts0[1]
				map.update_state(state)
			if parts0.size() > 2:
				_shot_hover = parts0[2]
			_shot_map = ""
		if _shot_hover != "" and _shot_at < 1.5 and map.visible:
			var hp: Vector2
			if _shot_hover == "ship":
				var sh: Dictionary = state["region"]["ships"][0]
				map.hover = {"kind": "ship", "id": sh["id"]}
				hp = map._ship_screen(sh)[0]
			else:
				map.hover = {"kind": "node", "id": _shot_hover}
				hp = map.to_screen(Region.node_pos(_shot_hover))
			Input.warp_mouse(map._canvas.get_global_transform_with_canvas() * hp)
			_shot_hover = ""
		if _shot_planning and _shot_at < 1.0 and not state.is_empty():
			_shot_planning = false
			_open_planning()
		if _shot_open != "" and _shot_at < 1.2 and not state.is_empty():
			_open_for_shot(_shot_open)
			_shot_open = ""
		if _shot_panel != "" and _shot_at < 1.0 and not state.is_empty():
			var parts := _shot_panel.split(":")
			_open_panel(parts[0], parts[1] if parts.size() > 1 else "", parts[2] if parts.size() > 2 else "")
			_shot_panel = ""
		if _shot_tip.x >= 0.0 and _shot_at < 2.0:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			Input.warp_mouse(_shot_tip * Vector2(get_window().size) / get_viewport().get_visible_rect().size)
			_shot_tip = Vector2(-1, -1)
		if not _cams.is_empty():
			_cam_shots()
		elif _shot_at <= 0.0:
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
	if sim and player:
		_viewer_timer -= delta
		if _viewer_timer <= 0.0:
			_viewer_timer = 0.5
			var vw := [player.global_position]
			for rv in world.remote_views.values():
				vw.append(rv["target"])
			sim.people.viewers = vw
	if profile and profile.visible:
		_profile_timer -= delta
		if _profile_timer <= 0.0:
			_profile_timer = 1.0
			_request_profile(profile.person_id)
	if player:
		_send_timer -= delta
		if peers and _send_timer <= 0.0:
			_send_timer = 0.05
			_rx_player.rpc(player.global_position, player.yaw, Net.player_name)
		_update_interaction()
		_update_hold(delta)
		_update_carry()
	if _test_script != "" and not state.is_empty():
		_run_test_script()


func _ui_open() -> bool:
	return panel.visible or planning.visible or map.visible or advisor.visible or paper.visible or minigame.visible or profile.visible or campaign.visible


func _update_interaction() -> void:
	if _ui_open():
		hud.set_prompt("")
		_interact_target = null
		return
	var p := player.global_position
	var eye := player.eye_pos()
	var look := player.look_dir()
	var pid := world.npc_in_view(eye, look)
	if pid >= 0:
		_interact_target = {"kind": "person", "id": pid}
		var nm: String = String(state.get("people", {}).get("names", {}).get(pid, ""))
		hud.set_prompt("[E]  " + (nm if nm != "" else "?"))
		return
	var best = null
	var best_score := 1e9
	for it in world.interactables:
		var ip: Vector3 = it["pos"]
		var d := Vector2(p.x - ip.x, p.z - ip.z).length()
		if d >= it["radius"] or absf(p.y + 1.0 - ip.y) >= 3.0:
			continue
		var ang := rad_to_deg(look.angle_to(ip - eye))
		var score := d * 8.0 + ang * 0.3
		if it.get("aim", false):
			if ang > 30.0:
				continue
			score = ang + d * 4.0
		if score < best_score:
			best = it
			best_score = score
	_interact_target = best
	var prompt := ""
	if best != null:
		var key := "[E]  "
		if best.get("act", "") == "throttle":
			key = "[E] / [Q]  "
		elif best["kind"] in ["help", "worksite"] or best.get("dig", false):
			key = "[hold E]  "
		prompt = key + best["text"]
	hud.set_prompt(prompt)


## Holding E (or Q) on a valve or a work site keeps working it.
func _update_hold(delta: float) -> void:
	_hold_timer -= delta
	if _interact_target == null or _ui_open() or _hold_timer > 0.0:
		return
	var it: Dictionary = _interact_target
	var e := Input.is_action_pressed("interact")
	var q := Input.is_action_pressed("interact_alt")
	if it["kind"] == "worksite" and e:
		_hold_timer = 0.25
		send_action({"type": "work", "work": it["work"]})
	elif it["kind"] == "help" and e:
		_hold_timer = 0.25
		send_action({"type": "help", "biz": it["biz"]})
	elif it["kind"] == "assist" and it.get("dig", false) and e:
		_hold_timer = 0.25
		send_action({"type": "assist", "project": it["project"], "spot": it["spot"]})
	elif it.get("act", "") == "throttle" and (e or q):
		_hold_timer = 0.12
		send_action({"type": "plant_throttle", "lot": it["lot"], "delta": 0.02 if e else -0.02})


func my_carry() -> Dictionary:
	return state.get("carry", {}).get(str(multiplayer.get_unique_id()), {})


## Show what you carry in your hands.
func _update_carry() -> void:
	var c := my_carry()
	var k: String = c.get("item", "")
	if k == _held_kind:
		return
	_held_kind = k
	if is_instance_valid(_held_node):
		_held_node.queue_free()
	hud.set_carry({"feed": "crate", "spare": "wrench", "crate": c.get("good", "crate")}.get(k, "crate"), "" if k == "" else c.get("what", k) + "   [G]")
	if k == "":
		return
	_held_node = Node3D.new()
	_held_node.position = Vector3(0.32, -0.32, -0.62)
	player.cam.add_child(_held_node)
	if k == "crate":
		Build.box(_held_node, Vector3(0.42, 0.3, 0.32), Vector3(0, -0.05, 0), Color("c08f5a"), false, Vector3(0.1, 0.3, 0), false)
		Build.box(_held_node, Vector3(0.36, 0.08, 0.26), Vector3(0, 0.12, 0), World.GOOD_COLORS.get(c.get("good", ""), Color("6cc24a")), false, Vector3(0.1, 0.3, 0), false)
	elif k == "feed":
		Build.put(_held_node, Build.capsule_mesh(0.14, 0.45), Vector3.ZERO, Build.mat(Color("c9a479")), Vector3(PI / 2, 0.3, 0), false)
	else:
		Build.box(_held_node, Vector3(0.22, 0.16, 0.2), Vector3.ZERO, Color("4f7fc4"), false, Vector3(0.2, 0.4, 0), false)
		Build.put(_held_node, Build.cyl_mesh(0.07, 0.07, 0.1), Vector3(0, 0.12, 0), Build.mat(Color("c9ccd6"), 0.3), Vector3.ZERO, false)


func _unhandled_input(event: InputEvent) -> void:
	if world == null:
		return
	if event.is_action_pressed("map") and not event.is_echo():
		if map.visible:
			map.close_panel()
		else:
			_open_map()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("paper") and not event.is_echo() and not minigame.visible:
		if paper.visible:
			paper.close_panel()
		else:
			_open_paper()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_cancel"):
		if minigame.visible:
			minigame.close_game()
		elif profile.visible:
			profile.close_panel()
		elif campaign.visible:
			campaign.close_panel()
		elif paper.visible:
			paper.close_panel()
		elif advisor.visible:
			advisor.close_panel()
		elif map.visible:
			map.close_panel()
		elif planning.visible:
			planning.close_panel()
		elif panel.visible:
			panel.close_panel()
		elif Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		get_viewport().set_input_as_handled()
	elif event is InputEventMouseButton and event.pressed and not _ui_open() and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif event.is_action_pressed("interact") and not _ui_open() and _interact_target != null:
		_interact(_interact_target)
	elif event.is_action_pressed("drop") and not _ui_open() and not my_carry().is_empty():
		send_action({"type": "drop"})
	elif event.is_action_pressed("help"):
		hud.toggle_help()
	elif event.is_action_pressed("render_scale"):
		_scale_i = (_scale_i + 1) % 3
		var sc: float = [1.0, 0.77, 0.59][_scale_i]
		get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR if sc == 1.0 else Viewport.SCALING_3D_MODE_FSR
		get_viewport().scaling_3d_scale = sc
		hud.toast("%d%%" % int(sc * 100), 2.0, "gear")


func _interact(it: Dictionary) -> void:
	match it["kind"]:
		"assist":
			_hold_timer = 0.25
			send_action({"type": "assist", "project": it["project"], "spot": it["spot"]})
		"person":
			profile.open(it["id"])
			_open_ui_common()
			_request_profile(it["id"])
			_profile_timer = 1.0
		"laptop":
			_open_panel("Status")
		"campaign":
			if not state.is_empty():
				campaign.update_state(state)
				campaign.open()
				_open_ui_common()
		"knock":
			_hold_timer = 0.25
			send_action({"type": "knock", "home": it["home"]})
		"advisor":
			_open_advisor(it["id"].substr(4))
		"paper":
			_open_paper()
		"business":
			_open_panel("Business", it["id"])
		"manager":
			_open_panel("Business", it["biz"])
		"lot":
			_open_panel("Build", "", it["id"])
		"planning":
			_open_planning()
		"plant_office":
			_open_panel("Business", it["lot"])
		"strategy":
			var b: Dictionary = state.get("biz", {}).get(it["biz"], {})
			if not b.is_empty() and b["mode"] != "npc":
				var cur: String = b.get("strategy", "balanced")
				send_action({"type": "strategy", "biz": it["biz"], "s": Council.STRATEGIES[(Council.STRATEGIES.find(cur) + 1) % 3]})
		"crate":
			if my_carry().is_empty():
				send_action({"type": "crate_take"})
			else:
				hud.toast("[G]", 2.0, "hand")
		"shelf":
			if my_carry().get("item", "") == "crate":
				send_action({"type": "crate_put"})
			else:
				hud.toast("Depot  >  Grocery", 3.0, "crate")
		"ribbon":
			_open_ui_common()
			minigame.ribbon(it["lot"], MayorPanel.KIND_ICON.get(it["what"], "house"))
		"help":
			_hold_timer = 0.25
			send_action({"type": "help", "biz": it["biz"]})
		"zone_sign":
			_read_zone_sign(it["parcel"])
		"worksite":
			_hold_timer = 0.25
			send_action({"type": "work", "work": it["work"]})
		"pctrl":
			_plant_control(it)
		_:
			hud.toast(it["text"], 4.0)


func _plant_control(it: Dictionary) -> void:
	var held: String = my_carry().get("item", "")
	match it["act"]:
		"district":
			send_action({"type": "plant_district", "lot": it["lot"], "district": it["district"]})
		"part":
			if held == "spare":
				send_action({"type": "plant_use", "lot": it["lot"], "target": "part", "idx": it["idx"]})
			else:
				hud.toast(it["text"], 3.0, "wrench")
		"hopper":
			if held == "feed":
				send_action({"type": "plant_use", "lot": it["lot"], "target": "hopper"})
			else:
				hud.toast(it["text"], 4.0)
		"pile":
			if held == "" or held == "feed":
				send_action({"type": "plant_take", "lot": it["lot"], "item": "feed"})
			else:
				hud.toast("[G]", 2.0, "hand")
		"shelf":
			if held == "" or held == "spare":
				send_action({"type": "plant_take", "lot": it["lot"], "item": "spare"})
			else:
				hud.toast("[G]", 2.0, "hand")
		"throttle":
			_hold_timer = 0.12
			send_action({"type": "plant_throttle", "lot": it["lot"], "delta": 0.02})


func _read_zone_sign(pid: String) -> void:
	if state.is_empty():
		return
	var pc: Dictionary = state["parcels"][pid]
	var parts := []
	for u in Infra.UTILS:
		if pc["hook"][u]:
			parts.append("%s %d%%" % [Infra.UTIL_SHORT[u], int(pc["served"][u] * 100)])
	var zone: String = pc["zone"]
	hud.toast("%s  ·  %s%s   %s" % [pc["name"], zone.capitalize() if zone != "" else "-", " (mixed)" if pc["mixed"] and zone != "" else "", "  ".join(parts)], 5.0, "zone")


## The map opens from anywhere (M). It closes the dashboard or planning table if one is open.
func _open_map() -> void:
	if state.is_empty():
		hud.toast("...", 2.0)
		return
	for p in [panel, planning, advisor, paper]:
		if p.visible:
			p.visible = false
	map.update_state(state)
	map.open()
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_planning() -> void:
	if state.is_empty():
		hud.toast("...", 2.0)
		return
	planning.update_state(state)
	planning.open()
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_panel(tab: String, biz := "", lot := "") -> void:
	if state.is_empty():
		hud.toast("...", 2.0)
		return
	panel.update_state(state)
	panel.open(tab, biz, lot)
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


## Am I still in office? Out-of-office mayors keep playing hands-on.
func _my_office(s: Dictionary) -> bool:
	var m: Dictionary = s.get("politics", {}).get("mayors", {})
	var me := str(multiplayer.get_unique_id())
	return m.get(me, {}).get("office", true)


func _open_ui_common() -> void:
	player.controls_enabled = false
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func _open_advisor(id: String) -> void:
	if state.is_empty():
		return
	advisor.update_state(state)
	advisor.open(id)
	_open_ui_common()


func _open_paper() -> void:
	if state.is_empty():
		return
	paper.update_state(state)
	paper.open()
	_open_ui_common()
	hud.set_paper(false)


func _stamp(form: Dictionary, a: Dictionary) -> void:
	minigame.stamp(form, a)
	_open_ui_common()


## Panels ask for other screens: "paper", "map", "Build", "Business:<id>", "talk:<biz>:<cand>", "crate".
func _ui_request(what: String) -> void:
	if what == "paper":
		_open_paper()
	elif what == "map":
		advisor.visible = false
		_open_map()
	elif what == "crate":
		hud.toast("Depot  >  Grocery", 4.0, "crate")
		_on_panel_closed()
	elif what.begins_with("talk:"):
		var bits := what.split(":")
		for c in state.get("council", {}).get("candidates", []):
			if c["id"] == int(bits[2]):
				minigame.talk(c, bits[1], state["biz"][bits[1]]["name"])
				_open_ui_common()
	elif what == "Build" or what.begins_with("Business"):
		_open_panel("Status")
		panel.show_tab("Build" if what == "Build" else "Business", what.substr(9) if what.begins_with("Business:") else "")


func _open_for_shot(what: String) -> void:
	var bits := what.split(":")
	match bits[0]:
		"paper":
			if sim:
				sim.council._publish_paper()
				state = sim.public_state()
				_apply_state(state)
			_open_paper()
		"advisor":
			_open_advisor(bits[1] if bits.size() > 1 else "econ")
		"stamp":
			_stamp({"icon": "bread", "title": "Bakery", "lines": [["hammer", "L3"], ["coin", "$3,000"]], "cost": 3000.0}, {})
		"ribbon":
			_open_ui_common()
			minigame.ribbon("L3", "bread")
		"campaign":
			campaign.update_state(state)
			campaign._sel = 1
			campaign.open()
			_open_ui_common()
		"profile":
			var best := -1
			var bd := 1e9
			for id in world.npc_views:
				var n: Node3D = world.npc_views[id]["node"]
				var dd := n.position.distance_to(player.global_position)
				if n.visible and dd < bd:
					bd = dd
					best = id
			if best >= 0:
				profile.open(best)
				_open_ui_common()
				_request_profile(best)
		"talk":
			var cs: Array = state["council"]["candidates"]
			minigame.talk(cs[0], "store", "Corner Grocery")
			_open_ui_common()


func _on_panel_closed() -> void:
	if _ui_open():
		return
	player.controls_enabled = true
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED


func _apply_state(s: Dictionary) -> void:
	state = s
	_client_hour = s["hour"]
	_client_speed = s["speed"]
	world.apply_state(s)
	hud.update_state(s)
	panel.update_state(s)
	planning.update_state(s)
	map.update_state(s)
	advisor.update_state(s)
	campaign.update_state(s)
	hud.set_politics(s.get("politics", {}), _my_office(s))
	paper.update_state(s)
	hud.set_paper(paper.has_unread())


func send_action(a: Dictionary) -> void:
	if multiplayer.is_server():
		if sim:
			sim.apply_action(a, Net.player_name, 1)
	else:
		_rx_action.rpc_id(1, a)


# ---------------------------------------------------------------- network messages

func _on_peer_connected(id: int) -> void:
	if sim:
		_rx_state.rpc_id(id, sim.public_state())
	if hud:
		hud.toast("+1", 4.0, "person")


func _on_peer_disconnected(id: int) -> void:
	if sim:
		sim.infra.forget_peer(id)
		sim.politics.leave(id)
	if world:
		world.remove_remote(id)
	if hud:
		hud.toast("%s  -1" % names.get(id, ""), 4.0, "person")
	names.erase(id)


@rpc("authority", "call_remote", "unreliable_ordered")
func _rx_dynamic(h: float, ids: PackedInt32Array, pos: PackedVector3Array, yaw: PackedFloat32Array, vis: PackedByteArray, tids: PackedInt32Array, tpos: PackedVector3Array, tyaw: PackedFloat32Array, tkind: PackedByteArray) -> void:
	if world == null:
		return
	if absf(h - _client_hour) > 0.05 and absf(h - _client_hour) < 23.0:
		_client_hour = h
	world.apply_npcs(ids, pos, yaw, vis)
	world.apply_trucks(tids, tpos, tyaw, tkind)


## Profiles are sent only to the player who asked, so hundreds of villagers cost nothing.
func _request_profile(id: int) -> void:
	if id < 0:
		return
	if multiplayer.is_server():
		if sim:
			profile.show_profile(sim.people.profile(id))
	else:
		_rx_profile_req.rpc_id(1, id)


@rpc("any_peer", "call_remote", "reliable")
func _rx_profile_req(id: int) -> void:
	if multiplayer.is_server() and sim:
		_rx_profile.rpc_id(multiplayer.get_remote_sender_id(), sim.people.profile(id))


@rpc("authority", "call_remote", "reliable")
func _rx_profile(p: Dictionary) -> void:
	if profile:
		profile.show_profile(p)


@rpc("authority", "call_remote", "reliable")
func _rx_state(s: Dictionary) -> void:
	if world:
		_apply_state(s)


@rpc("any_peer", "call_remote", "unreliable_ordered")
func _rx_player(pos: Vector3, yaw: float, pname: String) -> void:
	var id := multiplayer.get_remote_sender_id()
	if sim and not names.has(id):
		sim.politics.join(id, pname)
	names[id] = pname
	if world:
		world.update_remote(id, pos, yaw, pname)


@rpc("any_peer", "call_remote", "reliable")
func _rx_action(a: Dictionary) -> void:
	if multiplayer.is_server() and sim:
		sim.apply_action(a, names.get(multiplayer.get_remote_sender_id(), "A mayor"), multiplayer.get_remote_sender_id())


func _print_autotest() -> void:
	print("AUTOTEST is_host=", multiplayer.is_server(), " has_state=", not state.is_empty())
	if world:
		print("AUTOTEST npcs_visible_to_me=", world.npc_views.size(), " trucks=", world.truck_views.size(), " remote_mayors=", world.remote_views.size(), " interactables=", world.interactables.size())
	if not state.is_empty():
		print("AUTOTEST ", state["clock"], " pop=", state["pop"], "/", state["cap"], " treasury=", int(state["treasury"]), " happy=", snappedf(state["happiness"], 0.01), " employed=", state["employed"], "/", state["jobs_total"])
		var pp: Dictionary = state["people"]
		print("AUTOTEST people adults=", pp["adults"], " kids=", pp["kids"], " retired=", pp["retired"], " households=", pp["households"], " bodies=", pp["bodies"], " grid(cls x edu)=", pp["grid"], " school=", pp["school"])
		if state.has("politics"):
			var pol: Dictionary = state["politics"]
			print("AUTOTEST politics poll=", pol["poll"], " days_left=", pol["days_left"], " budget=", pol["budget"], " lobbies=", pol["lobbies"].values().map(func(l): return l["mood"]), " groups=", pol["groups"].map(func(g): return "%d:%s" % [g["size"], g["appr"]]))
		print("AUTOTEST owners=", pp["keys"].map(func(k): return "%s:%s rel=%s" % [k["name"], k["owns"], k["rel"]]))
		if sim:
			for v in sim.villagers.slice(0, 6):
				var pr: Dictionary = sim.people.profile(v["id"])
				print("AUTOTEST profile %s age=%d cls=%d edu=%d job=%s/%s rank=%d study=%s home=%s fam=%s traits=%s hire=%s" % [pr["name"], pr["age"], pr["cls"], pr["edu"], pr["job"], pr["owns"], pr["rank"], pr["study"], pr["home"], pr["fam"].map(func(m): return "%s %d" % [m["name"], m["age"]]), pr["traits"], pr["hire"].map(func(h): return h["id"])])
		var st: Dictionary = state["biz"]["store"]
		print("AUTOTEST store cash=", int(st["cash"]), " prices=", st["prices"], " stock=", st["stock"], " sold_today=", st["sold_today"])
		print("AUTOTEST depot stock=", state["biz"]["warehouse"]["stock"], " cash=", int(state["biz"]["warehouse"]["cash"]))
		print("AUTOTEST farm cash=", int(state["biz"]["farm"]["cash"]), " produced=", state["biz"]["farm"]["produced_today"])
		for u in Infra.UTILS:
			var ut: Dictionary = state["utils"][u]
			print("AUTOTEST util %s demand=%.1f local=%.1f imported=%.1f short=%.1f price=%.3f" % [u, ut["demand"], ut["local"], ut["imported"], ut["unserved"], ut["price"]])
		for b in state["biz"].values():
			if b.has("plant"):
				var pl: Dictionary = b["plant"]
				print("AUTOTEST plant %s %s given=%.1f exp=%.1f hopper=%.1f pile=%.1f parts=%s broken=%s districts=%s cash=%d" % [b["id"], b["type"], pl["given"], pl["exported"], pl["hopper"], pl["pile"], pl["parts"].map(func(p): return snappedf(p["cond"], 0.01)), pl["broken"], pl["districts"], int(b["cash"])])
		for pid in state["parcels"]:
			var pc: Dictionary = state["parcels"][pid]
			print("AUTOTEST parcel %s zone=%s mixed=%s served=%s" % [pid, pc["zone"], pc["mixed"], pc["served"]])
		print("AUTOTEST roads=", state["roads"], " works=", state["works"].size(), " carry=", state["carry"])
		print("AUTOTEST import prices=", state["import"], " export=", state["export"])
		var reg: Dictionary = state["region"]
		print("AUTOTEST region hub=", reg["hub"], " standing=", reg["standing"].size(), " ships=", reg["ships"].size())
		for sh in reg["ships"]:
			print("AUTOTEST ship #%d %s %s %s %s mode=%s status=%s dist=%.1f/%.1f eta=%.2fh value=%.1f fee=%.1f" % [sh["id"], sh["dir"], sh["node"], sh["cargo"], sh["owner_name"], sh["mode"], sh["status"], sh["dist"], sh["total"], sh["eta"], sh["value"], sh["fee"]])
		var co: Dictionary = state["council"]
		print("AUTOTEST council stage=", co["stage"], " goals=", co["goals"].map(func(g): return "%s:%s" % [g["id"], g["done"]]), " decision=", co["decision"].get("text", ""), " cands=", co["candidates"].size())
		for k in co["advisors"]:
			print("AUTOTEST advisor ", k, " ", co["advisors"][k]["issues"].map(func(i): return i["text"]))
		if not co["paper"].is_empty():
			print("AUTOTEST paper lead=", co["paper"]["lead"]["text"], " stories=", co["paper"]["stories"].map(func(x): return x["text"]), " numbers=", co["paper"]["numbers"].map(func(x): return x["v"]))
		print("AUTOTEST chatter=", co["chatter"].values())
		for b in state["biz"].values():
			if b.has("strategy") or b.has("manager"):
				print("AUTOTEST biz %s strategy=%s manager=%s jobs=%d wage=%d targets=%s" % [b["id"], b.get("strategy", ""), b.get("manager", {}), b["jobs"], int(b["wage"]), b["targets"]])
		print("AUTOTEST taxes=", state["taxes"], " lots=", state["lots"].filter(func(l): return l["kind"] != "").map(func(l): return "%s:%s ribbon=%s" % [l["id"], l["kind"], l.get("ribbon", false)]))
		for e in state["events"].slice(-14):
			print("AUTOTEST event ", e["t"], " ", e["text"])


## --script=NAME runs a scripted scenario on the host, for automated tests (see README).
var _script_step := 0
var _script_wait := 0.0
var _script_budget := 0.0

func _run_test_script() -> void:
	_script_wait -= get_process_delta_time()
	if _script_wait > 0.0:
		return
	if sim == null and not _test_script.begins_with("client"):
		return
	match _test_script:
		"hall_walk":
			# walk from the street through the Town Hall door to the mayor's laptop, then check the prompt
			var o := Layout.to3(Layout.OFFICE["pos"])
			match _script_step:
				0:
					player.global_position = Vector3(o.x, 0.2, -3.0)
					player.yaw = 0.0
					Input.action_press("move_forward")
					_script_wait = 0.2
				_:
					var p := player.global_position
					if p.z < o.z - 5.2 or _script_step > 400:
						Input.action_release("move_forward")
						_update_interaction()
						var t = _interact_target
						print("HALL walk end=", p.snapped(Vector3.ONE * 0.1), " steps=", _script_step, " target=", t["id"] if t is Dictionary and t.has("id") else t)
						get_tree().quit()
						return
					_script_wait = 0.05
			_script_step += 1
		"season":
			sim.politics.next_election = sim.day() + 1
			sim.politics.hour_tick(10)
			sim.politics._mark_doors()
			sim.politics._offer_deal()
			sim.dirty = true
			_test_script = ""
			return
		"politics":
			var ps: PoliticsSim = sim.politics
			match _script_step:
				0:
					var pol: Dictionary = state["politics"]
					print("POL poll=", pol["poll"], " days_left=", pol["days_left"], " groups=", pol["groups"].map(func(g): return "%d:%s" % [g["size"], g["appr"]]))
					print("POL lobbies=", pol["lobbies"], " suggest=", pol["suggest"].map(func(x): return x["label"]))
					send_action({"type": "campaign", "kind": "rally"})
					send_action({"type": "campaign", "kind": "flyers", "g": 3})
					send_action({"type": "promise", "kind": "food", "g": 3})
					ps._offer_deal()
					send_action({"type": "deal", "yes": true})
					ps.lobbies["retail"]["mood"] = 0.1
					ps.lobbies["retail"]["mods"] = [{"amt": -0.6, "until": sim.minutes + 600.0}]
					for g in 9:
						ps.groups[g]["appr"] = 0.2
					ps._restless(10)
					ps._start_protest(1)
					_script_wait = 2.0
				1:
					var pol: Dictionary = state["politics"]
					var pick := sim.villagers.filter(func(v): return v["loc"] in ["protest", "picket", "park"] and v.get("flag", 0) > 0).size()
					print("POL budget=", pol["budget"], " promises=", pol["promises"].size(), " strikes=", pol["strikes"], " protest=", pol["protest"], " flagged=", pick, " shady=", ps.shady.size())
					ps.next_election = sim.day()
					ps.hour_tick(Politics.ELECTION_HOUR)
					print("POL result=", ps.result.get("share"), " mayors=", ps.result.get("mayors"), " game_over=", ps.game_over, " next=", ps.next_election)
					ps.mayors["1"]["office"] = false
					sim.apply_action({"type": "tax", "key": "income", "delta": 0.05}, "x", 1)
					print("POL blocked tax now=", sim.taxes["income"])
					_test_script = ""
					return
			_script_step += 1
		"client_politics":
			match _script_step:
				0:
					if not state.has("politics"):
						_script_wait = 0.5
						return
					_script_budget = float(state["politics"]["budget"])
					print("CLIENT politics poll=", state["politics"]["poll"], " mayors=", state["politics"]["mayors"].values().map(func(m): return m["name"]))
					send_action({"type": "campaign", "kind": "ads"})
					_script_wait = 2.5
				1:
					print("CLIENT politics budget ", _script_budget, " -> ", state["politics"]["budget"])
					_test_script = ""
					return
			_script_step += 1
		"client_people":
			match _script_step:
				0:
					var nm: Dictionary = state.get("people", {}).get("names", {})
					if nm.is_empty():
						_script_wait = 0.5
						return
					var id := int(nm.keys()[0])
					profile.open(id)
					_request_profile(id)
					_script_wait = 1.5
				1:
					print("CLIENT profile=", profile.data.get("name", "?"), " age=", profile.data.get("age", -1), " fam=", profile.data.get("fam", []).size(), " views=", world.npc_views.size())
					profile.close_panel()
					_test_script = ""
					return
			_script_step += 1
		"client_trade":
			match _script_step:
				0:
					send_action({"type": "trade", "node": "hollin", "good": "milk", "qty": 10, "dir": "in"})
					send_action({"type": "standing", "node": "weald", "good": "wheat", "qty": 20, "dir": "in"})
					_open_map()
					_script_wait = 2.0
				1:
					var reg: Dictionary = state["region"]
					print("CLIENT region ships=", reg["ships"].map(func(x): return "%s %s %s eta=%.2f" % [x["dir"], x["node"], x["cargo"], x["eta"]]), " standing=", reg["standing"].size(), " map_open=", map.visible, " hollin_milk=", reg["nodes"]["hollin"]["sells"]["milk"])
					_test_script = ""
					return
			_script_step += 1
		"client":
			match _script_step:
				0:
					if not state["biz"].has("U1"):
						_script_wait = 0.5
						return
					send_action({"type": "plant_take", "lot": "U1", "item": "feed"})
					_script_wait = 1.0
				1:
					print("CLIENT carry after take: ", my_carry())
					send_action({"type": "plant_use", "lot": "U1", "target": "hopper"})
					send_action({"type": "plant_take", "lot": "U1", "item": "spare"})
					_script_wait = 1.0
				2:
					print("CLIENT carry after second take: ", my_carry())
					send_action({"type": "plant_use", "lot": "U1", "target": "part", "idx": 0})
					send_action({"type": "plant_district", "lot": "U1", "district": "farmland"})
					send_action({"type": "zone", "parcel": "south", "zone": "commercial"})
					_script_wait = 1.5
				3:
					var pl: Dictionary = state["biz"]["U1"]["plant"]
					print("CLIENT sees U1 hopper=", pl["hopper"], " parts=", pl["parts"], " farmland=", pl["districts"]["farmland"], " south zone=", state["parcels"]["south"]["zone"], " carry=", my_carry())
					_test_script = ""
					return
			_script_step += 1
		"council":
			match _script_step:
				0:
					sim.treasury = 30000.0
					var c0: Dictionary = sim.council.candidates[0]
					send_action({"type": "strategy", "biz": "store", "s": "cheap"})
					send_action({"type": "mode", "biz": "farm", "mode": "mayor"})
					send_action({"type": "hire", "biz": "farm", "cand": c0["id"], "offer": c0["ask"] * 0.5})
					send_action({"type": "hire", "biz": "farm", "cand": c0["id"], "offer": c0["ask"]})
					send_action({"type": "tax_set", "key": "income", "value": 0.125})
					send_action({"type": "build", "lot": "L3", "kind": "bakery"})
					send_action({"type": "build", "lot": "L1", "kind": "house"})
					send_action({"type": "crate_take"})
					send_action({"type": "help", "biz": "farm"})
					_script_wait = 1.0
				1:
					print("SCRIPT carry=", my_carry())
					send_action({"type": "crate_put"})
					sim.council._ask("harvest_bad", "Bad harvest", [{"label": "Import", "icon": "truck", "cost": 0}, {"label": "Subsidize", "icon": "coin", "cost": 400}])
					sim.dirty = true
					_script_wait = 1.0
				2:
					send_action({"type": "decide", "id": state["council"]["decision"]["id"], "opt": 1})
					_script_wait = 20.0
				3:
					var rl: Array = sim.lots.filter(func(l): return l.get("ribbon", false))
					print("SCRIPT ribbons=", rl.map(func(l): return l["id"]))
					for l in rl:
						send_action({"type": "ribbon", "lot": l["id"]})
					sim.council._publish_paper()
					sim.dirty = true
					_test_script = ""
					return
			_script_step += 1
		"build":
			match _script_step:
				0:
					sim.treasury = 40000.0
					send_action({"type": "build", "lot": "L1", "kind": "house"})
					send_action({"type": "build", "lot": "L2", "kind": "school"})
					send_action({"type": "road", "road": "north", "mode": "crew"})
					send_action({"type": "hookup", "parcel": "north", "util": "water", "mode": "crew"})
					send_action({"type": "builder_prio", "prio": "town"})
					_script_wait = 3.0
				1:
					send_action({"type": "builder_tier"})
					for p in state["builder"]["projects"]:
						print("BUILD project ", p["label"], " state=", p["state"], " prog=", p["progress"], " waiting=", p["waiting"])
					_script_wait = 4.0
				2:
					for p in sim.builder.projects:
						if p["state"] == "active":
							for i in 10:
								send_action({"type": "assist", "project": p["id"], "spot": p["spot"]})
							print("BUILD assisted ", p["label"], " -> ", snappedf(p["progress"], 0.001))
							break
					_script_wait = 1.0
				3:
					var c: Dictionary = state["biz"]["builder"]
					print("BUILD company tier=", c.get("tier"), " cash=", int(c["cash"]), " stock=", c["stock"], " pending=", c["pending"], " workers=", c["workers"], " quotes=", state["builder"]["quotes"]["house"], " eta_house=", state["builder"]["etas"]["house"])
					_test_script = ""
					return
			_script_step += 1
		"site":
			match _script_step:
				0:
					sim.treasury = 40000.0
					sim.biz["builder"]["tier"] = 3
					sim.biz["builder"]["teams"] = ["road"]
					sim.biz["builder"]["stock"]["materials"] = 200.0
					send_action({"type": "build", "lot": "L3", "kind": "bakery"})
					send_action({"type": "build", "lot": "L4", "kind": "house"})
					_script_wait = 0.5
				1:
					for p in sim.builder.projects:
						p["state"] = "active"
						sim.builder._advance(p, 0.5 if p["key"] == "L3" else 0.1)
					sim.dirty = true
					_test_script = ""
					return
			_script_step += 1
		"crowd":
			match _script_step:
				0:
					_crowd()
					_script_wait = 6.0
				1:
					var bodies: int = sim.people.body_count()
					var t0 := Time.get_ticks_usec()
					for i in 20:
						sim._process(0.05)
					var per := (Time.get_ticks_usec() - t0) / 20.0
					print("CROWD pop=", sim.villagers.size(), " households=", sim.people.households.size(), " bodies=", bodies, " views=", world.npc_views.size(), " sim_step_ms=", snappedf(per / 1000.0, 0.01), " fps=", Engine.get_frames_per_second())
					var jl := sim.villagers.filter(func(v): return v["job"] == "" and v["age"] >= 18 and v["age"] < 67 and v["owns"] == "")
					var hb: Dictionary = sim.biz["store"]
					hb["mode"] = "mayor"
					if not jl.is_empty():
						send_action({"type": "hire_person", "id": jl[0]["id"], "biz": "store"})
						print("CROWD hire ", jl[0]["name"], " -> ", sim.people.by_id[jl[0]["id"]]["job"])
						send_action({"type": "fire_person", "id": jl[0]["id"]})
						print("CROWD fire -> job=", sim.people.by_id[jl[0]["id"]]["job"], " fired_from=", sim.people.by_id[jl[0]["id"]]["fired_from"])
					var own: Dictionary = sim.people.owner_of("farm")
					if not own.is_empty():
						send_action({"type": "ask", "id": own["id"], "what": "chat"})
						print("CROWD owner ", own["name"], " rel=", own["rel"])
					_test_script = ""
					return
			_script_step += 1
		"showcase":
			_showcase()
			_test_script = ""
			return
		"outage":
			send_action({"type": "util_import", "util": "water", "on": false})
			_test_script = ""
			return
		"trade":
			match _script_step:
				0:
					sim.treasury = 30000.0
					for l in sim.lots:
						if l["id"] == "U2":
							l["kind"] = "transport_hub"
					sim.biz["U2"] = sim.region.make_hub("U2", false)
					sim._assign_jobs()
					sim.biz["warehouse"]["cash"] = 3000.0
					sim.biz["warehouse"]["stock"]["vegetables"] = 90.0
					send_action({"type": "transport", "good": "household", "mode": "firm"})
					send_action({"type": "trade", "node": "weald", "good": "wheat", "qty": 30, "dir": "in"})
					send_action({"type": "trade", "node": "ironford", "good": "household", "qty": 30, "dir": "in"})
					send_action({"type": "trade", "node": "brackwater", "good": "vegetables", "qty": 30, "dir": "out"})
					send_action({"type": "trade", "node": "lowmeadow", "good": "milk", "qty": 30, "dir": "in"})
					send_action({"type": "standing", "node": "hollin", "good": "bread", "qty": 20, "dir": "in"})
					_script_wait = 1.0
				1:
					sim.biz["store"]["stock"]["bread"] = 0.0
					sim.biz["store"]["stock"]["household"] = 0.0
					sim._store_restock()
					_test_script = ""
					return
			_script_step += 1
		"plants":
			match _script_step:
				0:
					sim.treasury = 40000.0
					send_action({"type": "build", "lot": "U1", "kind": "power_plant"})
					send_action({"type": "build", "lot": "U3", "kind": "waterworks"})
					send_action({"type": "build", "lot": "U2", "kind": "datacenter"})
					send_action({"type": "hookup", "parcel": "west", "util": "internet", "mode": "crew"})
					send_action({"type": "hookup", "parcel": "centre", "util": "internet", "mode": "hand"})
					send_action({"type": "road", "road": "north", "mode": "crew"})
					send_action({"type": "zone", "parcel": "north", "zone": "residential"})
					send_action({"type": "release", "parcel": "north", "on": true})
					send_action({"type": "util_import", "util": "power", "on": false})
					_script_wait = 1.0
				1:
					for i in 30:
						var w: Array = state["works"].filter(func(x): return x["mode"] == "hand")
						if not w.is_empty():
							send_action({"type": "work", "work": w[0]["id"]})
					_script_wait = 2.0
				2:
					if sim.biz.has("U1"):
						for d in ["west", "east", "centre", "farmland"]:
							send_action({"type": "plant_district", "lot": "U1", "district": d})
							send_action({"type": "plant_district", "lot": "U3", "district": d})
							send_action({"type": "plant_district", "lot": "U2", "district": d})
						send_action({"type": "plant_take", "lot": "U1", "item": "feed"})
						send_action({"type": "plant_use", "lot": "U1", "target": "hopper"})
						send_action({"type": "plant_take", "lot": "U1", "item": "spare"})
						_script_step += 1
						_script_wait = 1.0
						return
					_script_wait = 0.5
					return
				3:
					sim.biz["U1"]["plant"]["parts"][0]["cond"] = 0.0
					sim.biz["U1"]["plant"]["broken"] = true
					sim.dirty = true
					_script_wait = 1.5
				4:
					send_action({"type": "plant_use", "lot": "U1", "target": "part", "idx": 0})
					_script_wait = 1.0
				_:
					_test_script = ""
					return
			_script_step += 1


## Builds a few finished plants and hookups right away, for screenshots and quick looks.
## Fills the empty lots with apartment blocks and families: a town of a few hundred.
func _crowd() -> void:
	for l in sim.lots:
		if l["kind"] == "":
			l["kind"] = "apartments"
	for i in 120:
		if sim.add_newcomer().is_empty():
			break
	sim._assign_jobs()
	sim.dirty = true


func _showcase() -> void:
	sim.treasury = 30000.0
	var kinds := {"U1": "power_plant", "U3": "waterworks", "U2": "datacenter", "U4": "gasworks"}
	for l in sim.lots:
		if kinds.has(l["id"]):
			l["kind"] = kinds[l["id"]]
			sim.biz[l["id"]] = sim.infra.make_plant(l["id"], l["kind"], false)
	for u in ["gas", "internet"]:
		sim.infra.parcels["west"]["hook"][u] = true
	sim.infra.roads["north"]["built"] = true
	sim.graph = Layout.build_graph(sim.infra.built_roads())
	sim.infra.parcels["north"]["zone"] = "residential"
	for d in ["west", "east", "centre"]:
		for id in kinds:
			sim.biz[id]["plant"]["districts"][d] = true
	sim.biz["U1"]["plant"]["parts"][0]["cond"] = 0.18
	sim.biz["U1"]["plant"]["throttle"] = 0.75
	sim._assign_jobs()
	send_action({"type": "road", "road": "south", "mode": "hand"})
	send_action({"type": "hookup", "parcel": "north", "util": "water", "mode": "crew"})
	sim.infra.hour_tick(8)
	sim.dirty = true
