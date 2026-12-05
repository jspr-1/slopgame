extends "res://scripts/city_hall/city_hall_scene.gd"
## Level 1: the mayor's first term in the Civic Loggia (hall tier 3). The day runs from 08:30 in the
## mayor's office: read the Town Courier and the briefing, sign decrees at the desk, walk to appointments
## (visitors in the office, the commissioner down the hall, lunch at the café table outside), trade on the
## offer board, go home through the hall entrance. Day 28 at 12:00 is the vote.
## The simulation (scripts/sim) is plain logic; this script only places it in the world.
##   E interact   T wait for the next appointment   M diary   F3 debug   Esc free the mouse

const SAVE := "user://mayor_save.json"

var data: SimData
var sim: Sim
var anchors := {}
var hooks: WorldHooks
var ui: CanvasLayer
var ghud: GameHud
var fade: ColorRect
var modal: Control
var visitors := {}            # appointment id -> Npc
var assistant: Npc
var marker: Node3D
var fast := false
var fast_target := 0
var _busy := false            # fading between days
var _interact := {}           # what E does right now
var _last_next := ""
var _night_cur := -1.0
var _cmds: Array = []         # scripted review run (--game-shots=)
var _cmd_wait := 0


func _ready() -> void:
	showcase = false
	stage = 3
	super()
	_hud.visible = false
	data = SimData.load_level()
	stage = int(data.config["hall_tier"])
	set_stage(stage)
	_make_anchors()
	hooks = WorldHooks.new()
	add_child(hooks)
	hooks.setup(anchors)
	_make_marker()
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	ghud = GameHud.new()
	ui.add_child(ghud)
	ghud.cam = player.cam
	fade = ColorRect.new()
	fade.color = Color(0.06, 0.07, 0.09, 0.0)
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(fade)
	_spawn_assistant()
	if "--lite" in OS.get_cmdline_user_args():
		env.sdfgi_enabled = false
		env.ssil_enabled = false
		env.ssao_enabled = false
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--game-shots="):
			for line in FileAccess.get_file_as_string(a.substr(13)).split("\n", false):
				if not line.begins_with("#"):
					_cmds.append(line.split(" ", false))
	if not _cmds.is_empty():
		player.controls_enabled = false
		player.hover = true
		_start(Sim.create(1, data))
		return
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var m := Screens.title(ui, FileAccess.file_exists(SAVE), _new_game, _continue)
	_set_modal(m)


# ------------------------------------------------------------------ setup

func _make_anchors() -> void:
	var root := Node3D.new()
	root.name = "Anchors"
	add_child(root)
	var space := get_world_3d().direct_space_state
	for n in data.anchors:
		var a: Dictionary = data.anchors[n]
		var node := Node3D.new()
		node.name = n
		root.add_child(node)
		var p := Vector3(float(a["pos"][0]), float(a["pos"][1]), float(a["pos"][2]))
		if a.get("snap", false):
			p.y = Toon.ground(space, p.x, p.z, p.y + 6.0, p.y)
		node.position = p
		node.rotation.y = deg_to_rad(float(a.get("yaw", 0.0)))
		node.set_meta("radius", float(a.get("radius", 2.4)))
		anchors[n] = node


func _anchor_pos(n: String) -> Vector3:
	var a := anchors.get(n) as Node3D
	return a.global_position if a else Vector3.ZERO


func _make_marker() -> void:
	marker = Node3D.new()
	add_child(marker)
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = Vector3(0.32, 0.4, 0.32)
	m.mesh = pm
	m.rotation.z = PI
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.74, 0.25)
	mat.emission_enabled = true
	mat.emission = Color(0.95, 0.74, 0.25)
	mat.emission_energy_multiplier = 0.6
	m.material_override = mat
	marker.add_child(m)
	marker.visible = false


func _spawn_assistant() -> void:
	var a: Dictionary = data.actor["assistant"]
	assistant = Npc.new()
	add_child(assistant)
	assistant.setup({"kit": a["kit"]}, Npc.Mode.STAND, "Idle")
	assistant.global_position = _anchor_pos("AssistantSpot")
	assistant.face((anchors["AssistantSpot"] as Node3D).rotation.y)
	assistant.player = player
	assistant.look_target = player.cam


func _new_game() -> void:
	var seed_ := randi()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--seed="):
			seed_ = a.substr(7).to_int()
	_start(Sim.create(seed_, data))


func _continue() -> void:
	var s := Sim.load_save(SAVE, data)
	_start(s if s else Sim.create(randi(), data))


func _start(s: Sim) -> void:
	sim = s
	ghud.sim = sim
	set_stage(int(data.config["hall_tier"]))
	for id in visitors:
		(visitors[id] as Node).queue_free()
	visitors.clear()
	_morning(true)


# ------------------------------------------------------------------ the day

func _morning(first := false) -> void:
	player.global_position = _anchor_pos("PlayerSpawn")
	player.velocity = Vector3.ZERO
	player.yaw = (anchors["PlayerSpawn"] as Node3D).rotation.y
	player.pitch = deg_to_rad(-8)
	fast = false
	ghud.fast = false
	_night_cur = -1.0
	_set_dusk()
	hooks.apply(sim.world())
	sim.save(SAVE)
	if sim.day() in data.config.get("autosave_days", []).map(func(x): return int(x)):
		sim.save(SAVE.replace(".json", "_day%d.json" % sim.day()))
	_sync_visitors()
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.0, 0.8)
	_busy = false
	if not _cmds.is_empty():
		return
	# the morning flow: the paper, then the briefing
	_open_paper(func(): _open_briefing(_first_hint))


func _first_hint() -> void:
	var nx := sim.next_appointment()
	if not nx.is_empty():
		_hint_for(nx)


func _hint_for(a: Dictionary) -> void:
	for h in a.get("hints", []):
		if not sim.state["hints_seen"].has(h):
			sim.state["hints_seen"][h] = true
			ghud.hint(str(data.hints.get(h, {}).get("icon", "star")))
			return


func _end_day() -> void:
	if _busy:
		return
	_busy = true
	fast = false
	ghud.fast = false
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 0.9)
	tw.tween_callback(func():
		sim.end_day()
		for id in visitors:
			(visitors[id] as Node).queue_free()
		visitors.clear()
		_morning())


func _set_dusk() -> void:
	var m := sim.minute() if sim else 600
	var t := clampf((m - 930.0) / 120.0, 0.0, 1.0) * 0.55
	if absf(t - _night_cur) > 0.01:
		_night_cur = t
		_set_night_amount(t)


# ------------------------------------------------------------------ visitors in the world

func _sync_visitors() -> void:
	if sim == null:
		return
	var m := sim.minute()
	for a in sim.state["appointments"]:
		var id: String = a["id"]
		var want: bool = a["status"] in ["pending", "meeting"] and m >= int(a["slot"]) - 10 and a["kind"] in ["visit", "offsite"]
		if want and not visitors.has(id):
			_spawn_visitor(a)
		elif not want and visitors.has(id):
			var n: Npc = visitors[id]
			visitors.erase(id)
			var tw := create_tween()
			tw.tween_interval(1.2)
			tw.tween_callback(n.queue_free)


func _spawn_visitor(a: Dictionary) -> void:
	var actor: Dictionary = data.actor[a["actor"]]
	if str(actor.get("kit", "")) == "":
		return
	var n := Npc.new()
	add_child(n)
	n.setup({"kit": actor["kit"]}, Npc.Mode.SIT, "SitTalk")
	if a["kind"] == "offsite":
		var c := anchors["CafeTable"] as Node3D
		n.global_position = c.global_position + c.global_basis * Vector3(0.85, 0, 0)
		n.face(c.rotation.y - PI / 2)
	else:
		var v := anchors["VisitorChair"] as Node3D
		n.global_position = v.global_position
		n.face(v.rotation.y)
	n.player = player
	n.look_target = player.cam
	visitors[a["id"]] = n


func _appt_anchor(a: Dictionary) -> String:
	return str(a["anchor"])


# ------------------------------------------------------------------ per frame

func _process(delta: float) -> void:
	super(delta)
	if sim == null:
		return
	if not _cmds.is_empty():
		_run_cmds()
	var paused: bool = modal != null or _busy or sim.state["phase"] != "day"
	if not paused:
		var rate := 1.0
		if fast:
			rate = 45.0
		var sigs := sim.advance(delta * rate)
		if fast and sim.minute() >= fast_target:
			fast = false
			ghud.fast = false
		for s in sigs:
			_on_signal(s)
		_set_dusk()
	_sync_visitors()
	_update_interact()
	_update_marker(delta)
	var nx := sim.next_appointment()
	var nid: String = nx.get("id", "")
	if nid != _last_next:
		_last_next = nid
		if not nx.is_empty() and modal == null:
			_hint_for(nx)


func _on_signal(s: String) -> void:
	if s.begins_with("ready:"):
		var a := sim.appointment(s.substr(6))
		ghud.toast("clock", data.actor[a["actor"]])
	elif s.begins_with("missed:"):
		var a := sim.appointment(s.substr(7))
		ghud.toast("cross", data.actor[a["actor"]])
	elif s == "day_over":
		_end_day()
	elif s == "election":
		_show_result()


func _update_marker(delta: float) -> void:
	var nx := sim.next_appointment()
	if nx.is_empty() or modal != null:
		marker.visible = false
		ghud.has_target = false
		return
	var p := _anchor_pos(_appt_anchor(nx))
	ghud.target_pos = p
	ghud.has_target = true
	marker.visible = int(nx["slot"]) - sim.minute() < 60 and player.global_position.distance_to(p) > 5.0
	marker.global_position = p + Vector3(0, 2.6 + sin(Time.get_ticks_msec() / 300.0) * 0.12, 0)
	marker.rotate_y(delta * 1.5)


func _update_interact() -> void:
	_interact = {}
	ghud.prompt_icon = ""
	ghud.prompt_actor = {}
	if modal != null or _busy or sim.state["phase"] != "day":
		return
	var pp := player.global_position
	var fwd := player.look_dir()
	var best := INF
	var cands := []
	cands.append({"anchor": "MayorDesk", "what": "desk", "icon": "decree"})
	cands.append({"anchor": "HomeDoor", "what": "home", "icon": "moon"})
	for a in sim.state["appointments"]:
		if a["status"] == "pending" and sim.minute() >= int(a["slot"]) - 30:
			cands.append({"anchor": _appt_anchor(a), "what": "meet", "id": a["id"], "actor": data.actor[a["actor"]]})
	for c in cands:
		var an := anchors.get(c["anchor"]) as Node3D
		if an == null:
			continue
		var to := an.global_position - pp
		if absf(to.y) > 2.2:
			continue
		to.y = 0.0
		var d := to.length()
		var r := float(an.get_meta("radius", 2.4))
		if d > r:
			continue
		var facing := Vector3(fwd.x, 0, fwd.z).normalized().dot(to.normalized()) if d > 0.6 else 1.0
		if facing < 0.1:
			continue
		var score := d - (1.0 if c["what"] == "meet" else 0.0)
		if score < best:
			best = score
			_interact = c
	if not _interact.is_empty():
		if _interact.has("actor"):
			ghud.prompt_actor = _interact["actor"]
		else:
			ghud.prompt_icon = _interact["icon"]


func _unhandled_input(event: InputEvent) -> void:
	super(event)
	if sim == null or not (event is InputEventKey) or not event.pressed or event.echo:
		return
	if modal != null:
		return
	match event.keycode:
		KEY_E:
			if not _interact.is_empty():
				get_viewport().set_input_as_handled()
				_do_interact(_interact)
		KEY_T:
			if sim.state["phase"] == "day" and not _busy:
				fast = not fast
				fast_target = sim.wait_target()
				ghud.fast = fast
		KEY_M:
			get_viewport().set_input_as_handled()
			_open_desk("diary", false)
		KEY_F3:
			_set_modal(Screens.debug(ui, sim, _debug_skip))


func _do_interact(c: Dictionary) -> void:
	match c["what"]:
		"desk":
			_open_desk("decree", true)
		"home":
			_confirm_home()
		"meet":
			_meet(c["id"])


func _meet(id: String) -> void:
	var a := sim.appointment(id)
	if a.is_empty():
		return
	sim.arrive(id)
	fast = false
	ghud.fast = false
	if a["kind"] == "review":
		var m := Screens.review(ui, sim)
		m.closed.connect(func(): sim.end_meeting(id))
		_set_modal(m)
		return
	var mp := MeetingPanel.open(ui, sim, a)
	mp.finished.connect(func(deal: bool):
		ghud.toast("handshake" if deal else "cross", data.actor[a["actor"]])
		_sync_visitors())
	_set_modal(mp)


func _confirm_home() -> void:
	var m := Modal.new()
	ui.add_child(m)
	var row := UiKit.hbox(30)
	row.add_child(UiKit.glyph("moon", 110))
	var pend := 0
	for a in sim.state["appointments"]:
		if a["status"] == "pending":
			pend += 1
	if pend > 0:
		row.add_child(UiKit.glyph("diary", 60))
		row.add_child(UiKit.number(str(pend), 40, Icons.BAD))
	m.body.add_child(row)
	var row2 := UiKit.hbox(30)
	row2.add_child(IconButton.make("check", 96, func(): m.close(); _end_day()))
	m.body.add_child(row2)
	_set_modal(m)


# ------------------------------------------------------------------ panels

func _set_modal(m: Control) -> void:
	modal = m
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.controls_enabled = false
	m.tree_exited.connect(func():
		if modal == m:
			modal = null
			if _cmds.is_empty():
				player.controls_enabled = true
				Input.mouse_mode = Input.MOUSE_MODE_CAPTURED)


func _may_capture() -> bool:
	return modal == null and sim != null


func _open_desk(tab: String, at_desk: bool) -> void:
	var d := DeskPanel.open(ui, sim, tab)
	_set_modal(d)
	if not at_desk:
		for t in ["decree", "phone"]:
			d._tabs[t].disabled = true
	d.closed.connect(func(): _sync_visitors())


func _open_paper(then: Callable = Callable()) -> void:
	var m := Modal.new()
	ui.add_child(m)
	m.body.add_child(PaperView.build(sim))
	_set_modal(m)
	if then.is_valid():
		m.closed.connect(func(): then.call_deferred())


func _open_briefing(then: Callable = Callable()) -> void:
	var m := Modal.new()
	ui.add_child(m)
	m.body.add_child(BriefingView.build(sim))
	_set_modal(m)
	if then.is_valid():
		m.closed.connect(func(): then.call_deferred())


func _show_result() -> void:
	var won: bool = sim.state["phase"] == "won"
	if won:
		set_stage(4)
	sim.save(SAVE)
	_set_modal(Screens.result(ui, sim, func(): _start(Sim.create(randi(), data))))


func _debug_skip(n: int) -> void:
	for i in n:
		if sim.day() >= int(data.config["term_days"]):
			break
		sim.end_day()
	for id in visitors:
		(visitors[id] as Node).queue_free()
	visitors.clear()
	_morning()


# ------------------------------------------------------------------ scripted review run (--game-shots=file)
# one command per line: pos x y z yaw pitch | day n | minute m | open desk|paper|briefing|diary|phone|meeting <actor>|review|debug|result
# | close | propose | shot out.png | stage n | world

func _run_cmds() -> void:
	_cmd_wait -= 1
	if _cmd_wait > 0:
		return
	if _cmds.is_empty():
		return
	var c: Array = _cmds.pop_front()
	_cmd_wait = 12
	match c[0]:
		"pos":
			player.global_position = Vector3(float(c[1]), float(c[2]), float(c[3]))
			player.yaw = deg_to_rad(float(c[4]))
			player.pitch = deg_to_rad(float(c[5]))
			player.velocity = Vector3.ZERO
			_cmd_wait = 30
		"day":
			while sim.day() < int(c[1]):
				sim.end_day()
			_morning()
			_cmd_wait = 40
		"minute":
			sim.advance(float(c[1]) - float(sim.state.get("minute_f", sim.minute())))
			_sync_visitors()
			_set_dusk()
			_cmd_wait = 30
		"open":
			if modal:
				modal.queue_free()
			match c[1]:
				"desk", "paper", "briefing", "diary", "phone":
					_open_desk("decree" if c[1] == "desk" else c[1], true)
				"meeting":
					for a in sim.state["appointments"]:
						if a["actor"] == c[2] and a["status"] == "pending":
							_meet(a["id"])
							break
				"review":
					_set_modal(Screens.review(ui, sim))
				"debug":
					_set_modal(Screens.debug(ui, sim, _debug_skip))
				"result":
					sim.advance(720 - sim.minute())
					_show_result()
				"morning_paper":
					_open_paper()
			_cmd_wait = 30
		"propose":
			if modal is MeetingPanel:
				(modal as MeetingPanel)._on_propose()
			_cmd_wait = 20
		"close":
			if modal:
				modal.queue_free()
				modal = null
			_cmd_wait = 20
		"stage":
			set_stage(int(c[1]))
			_cmd_wait = 30
		"world":
			hooks.apply(sim.world())
			_cmd_wait = 30
		"approval":
			sim.state["approval"] = float(c[1])
			hooks.apply(sim.world())
			_cmd_wait = 30
		"shot":
			get_viewport().get_texture().get_image().save_png(c[1])
			print("SHOT ", c[1])
		"quit":
			get_tree().quit()
