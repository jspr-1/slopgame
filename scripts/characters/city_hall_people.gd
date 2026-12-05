class_name CityHallPeople
extends Node3D
## The people of the Civic Loggia (tiers 3-5, ground floor): four at desks, an usher at the door, two
## chatting in the lobby, three walking the halls. Seats come from the model's seat__<tag>__<n>__<yaw>
## markers (blender/city_hall/build_city_hall.py); walking routes are below, in metres, y = floor.

const FL := 0.6

# --------------------------------------------------------------- the cast
const RECEPTION := {"head": "head_B_open", "hair": "hair_bun", "top": "top_cardigan_tee_f", "bottom": "bottom_wide", "shoes": "shoes_flat",
	"acc": ["acc_glasses_round", "acc_earrings"],
	"col": {"skin": "#efc19c", "hair": "#4a3226", "top": "#8fb08a", "top2": "#ece0c8", "bottom": "#7a5a48", "shoe": "#c58b56", "trim": "#f2e9d8"}}
const CLERK_W := {"head": "head_A_closed", "hair": "hair_short", "top": "top_shirt_m", "bottom": "bottom_jeans", "shoes": "shoes_sneaker",
	"acc": ["acc_watch"], "pat": {"top": ["check", "#f4f6fb", 0.16]},
	"col": {"skin": "#e2a77f", "hair": "#5a3a26", "top": "#5d8fc4", "bottom": "#3f5f86", "shoe": "#f2f2f2", "sole": "#c58b56", "shoe2": "#1c1c1c", "trim": "#f2f2f2"}}
const CLERK_E := {"head": "head_B_closed", "hair": "hair_bob", "top": "top_turtleneck_f", "bottom": "bottom_skirt_midi", "shoes": "shoes_sneaker",
	"pat": {"bottom": ["stripes", "#ffffff", 0.09]},
	"col": {"skin": "#f6d2b4", "hair": "#1f1a18", "top": "#f2f2f4", "bottom": "#b9d6da", "shoe": "#f4f4f4", "sole": "#2d2d2d", "shoe2": "#dcdce4"}}
const COMMISSIONER := {"head": "head_C_open", "hair": "hair_quiff", "top": "top_blazer_tie_m", "bottom": "bottom_trousers", "shoes": "shoes_oxford",
	"acc": ["acc_watch"], "pat": {"top": ["pinstripe", "#4f6390", 0.11], "bottom": ["pinstripe", "#4f6390", 0.11]},
	"col": {"skin": "#f6d2b4", "hair": "#e3bd72", "top": "#2b3a5c", "top2": "#8fb3cf", "tie": "#7a2a2a", "bottom": "#2b3a5c", "shoe": "#1c1c1c", "sole": "#2a2a2a", "shoe2": "#1c1c1c", "trim": "#2a2a2a", "trim2": "#f2f2f2"}}
const USHER := {"head": "head_A_closed", "hair": "hair_buzz", "top": "top_blazer_shirt_m", "bottom": "bottom_trousers", "shoes": "shoes_oxford",
	"acc": ["acc_lanyard", "acc_watch"],
	"col": {"skin": "#6e4630", "hair": "#1f1a18", "top": "#3a3d48", "top2": "#f4f4f6", "bottom": "#3a3d48", "shoe": "#1c1c1c", "sole": "#2a2a2a", "shoe2": "#1c1c1c", "acc": "#5f9e6e", "trim": "#2a2a2a", "trim2": "#f2f2f2"}}
const CHAT_A := {"head": "head_B_open", "hair": "hair_ponytail", "top": "top_blazer_tee_f", "bottom": "bottom_trousers", "shoes": "shoes_flat",
	"acc": ["acc_glasses_square", "acc_earrings"],
	"col": {"skin": "#f3c9a5", "hair": "#e3bd72", "hair2": "#d4a94e", "top": "#a7c1dc", "top2": "#1d1d22", "bottom": "#a7c1dc", "shoe": "#f4f4f4", "sole": "#e8e8e8", "trim": "#1d1d22"}, "scale": 0.95}
const CHAT_B := {"head": "head_A_open", "hair": "hair_messy", "top": "top_camp_tee_m", "bottom": "bottom_shorts", "shoes": "shoes_sneaker",
	"pat": {"top": ["floral", "#ffffff", 0.26]},
	"col": {"skin": "#e2a77f", "hair": "#1f1a18", "top": "#d8453b", "top2": "#1d1d22", "bottom": "#ddd2c2", "shoe": "#f4f4f4", "sole": "#f0f0f0", "shoe2": "#e0e0e6"}}
const VISITOR := {"head": "head_A_open", "hair": "hair_curly", "top": "top_hoodie_m", "bottom": "bottom_shorts", "shoes": "shoes_loafer",
	"acc": ["acc_watch"],
	"col": {"skin": "#c98b62", "hair": "#3b2a22", "top": "#a27a4e", "bottom": "#d9cbb8", "shoe": "#e8c13d", "sole": "#f4f1ea", "shoe2": "#d9ad2c", "trim": "#2b2b2b", "acc": "#1c1c1c"}}
const RUNNER := {"head": "head_B_open", "hair": "hair_long", "top": "top_blazer_tee_f", "bottom": "bottom_wide", "shoes": "shoes_boot",
	"acc": ["acc_folder", "acc_earrings"],
	"col": {"skin": "#e2a77f", "hair": "#5a3a26", "top": "#d8453b", "top2": "#1d1d22", "bottom": "#6e4c3c", "shoe": "#d9a86a", "sole": "#8a6a48", "acc": "#2f6fb0", "trim": "#f2f2f2"}, "scale": 0.96}
const STROLLER := {"head": "head_C_closed", "hair": "hair_short", "top": "top_hoodie_m", "bottom": "bottom_joggers", "shoes": "shoes_sneaker",
	"acc": ["acc_glasses_round"],
	"col": {"skin": "#82512f", "hair": "#1f1a18", "top": "#f4f4f6", "bottom": "#4f9a63", "shoe": "#f4f4f4", "sole": "#c58b56", "shoe2": "#1c1c1c", "trim": "#c9c9cf"}}


# the same cast as ready-made characters from Quaternius' Ultimate Animated Character Pack (CC0)
const KIT_CAST := {"reception": {"kit": "Casual2_Female"}, "clerk_w": {"kit": "Casual_Male"}, "clerk_e": {"kit": "Casual3_Female"},
	"commissioner": {"kit": "Suit_Male"}, "usher": {"kit": "Casual_Bald"}, "chat_a": {"kit": "Suit_Female"},
	"chat_b": {"kit": "Casual2_Male"}, "visitor": {"kit": "Casual3_Male"}, "runner": {"kit": "Casual_Female"},
	"stroller": {"kit": "OldClassy_Female"}}


static func P(x: float, z: float, wait := 0.0, clip := "", face := NAN) -> Dictionary:
	var d := {"p": Vector3(x, FL, z), "wait": wait}
	if clip != "":
		d["clip"] = clip
	d["face"] = face
	return d


static func visitor_route() -> Array:
	return [P(0.4, 2.3, 3.0, "IdleB", 0.0), P(0.3, -1.2), P(0.5, -6.35, 5.0, "Talk", 180.0), P(2.5, -6.1), P(3.6, -8.4), P(3.7, -10.8),
		P(1.1, -11.7), P(0.95, -15.1, 3.5, "IdleB", 90.0), P(0.95, -21.2), P(1.1, -12.6), P(4.3, -10.9), P(4.1, -8.6), P(2.4, -6.35),
		P(0.8, -5.2), P(0.6, -1.2)]


static func runner_route() -> Array:
	return [P(-0.9, -20.5, 3.0, "IdleB", 270.0), P(-0.9, -13.2), P(-1.1, -12.0), P(-4.2, -11.2), P(-10.1, -10.9), P(-10.1, -8.9), P(-7.7, -8.3),
		P(-7.4, -6.0), P(-5.4, -6.0), P(-3.4, -3.5), P(-1.1, -2.3), P(-0.9, -5.5), P(-0.6, -6.35, 4.0, "Talk", 180.0), P(-2.5, -6.1),
		P(-3.7, -8.5), P(-3.8, -10.7), P(-1.0, -11.8)]


static func stroller_route() -> Array:
	return [P(1.2, -2.0), P(2.2, -3.2), P(3.4, -3.6), P(5.4, -6.0), P(7.4, -6.0), P(7.7, -8.3), P(10.1, -8.9), P(10.1, -10.9),
		P(5.6, -11.2, 3.0, "IdleB", 0.0), P(4.6, -8.6), P(2.6, -6.3), P(1.0, -5.2), P(1.1, -2.4, 2.5, "Idle", 90.0)]


var player: Node3D
var kit := ""                  # "" = our modular characters, "quaternius" = the ready-made pack
var npcs: Array = []
var walkers: Array = []
var _chat: Array = []
var _chat_t := 0.0


func _cast() -> Dictionary:
	if kit == "quaternius":
		return KIT_CAST
	return {"reception": RECEPTION, "clerk_w": CLERK_W, "clerk_e": CLERK_E, "commissioner": COMMISSIONER, "usher": USHER,
		"chat_a": CHAT_A, "chat_b": CHAT_B, "visitor": VISITOR, "runner": RUNNER, "stroller": STROLLER}


func setup(model: Node3D, p: Node3D, look: Node3D, lineup := false, kit_ := "") -> void:
	player = p
	kit = kit_
	var c := _cast()
	var seats := {}
	for m in model.find_children("seat__*", "Node3D", true, false):
		var parts := str(m.name).split("__")
		if parts.size() < 4:
			continue
		var tag := parts[1]
		if not seats.has(tag):
			seats[tag] = []
		seats[tag].append({"pos": (m as Node3D).global_position, "yaw": deg_to_rad(parts[3].to_float())})
	if lineup:
		_lineup(look)
		return
	# seated
	var rec: Array = seats.get("reception", [])
	if rec.size() > 0:
		_sit(c["reception"], rec[0])
	for s in seats.get("openoffice", []):
		_sit(c["clerk_w"] if s["pos"].x < 0 else c["clerk_e"], s)
	var offices: Array = seats.get("office", [])
	var best = null
	for s in offices:
		if s["pos"].x > 0 and (best == null or s["pos"].z > best["pos"].z):
			best = s
	if best:
		_sit(c["commissioner"], best)
	# standing
	_stand(c["usher"], Vector3(-2.6, FL, -1.3), 0.0, "HandsBack")
	var a := _stand(c["chat_a"], Vector3(3.0, FL, -1.55), deg_to_rad(55.0), "Talk")
	var b := _stand(c["chat_b"], Vector3(3.85, FL, -0.95), deg_to_rad(235.0), "Idle")
	_chat = [a, b]
	# walking
	_walk(c["visitor"], visitor_route(), 0)
	_walk(c["runner"], runner_route(), 3)
	_walk(c["stroller"], stroller_route(), 0)
	for n: Npc in npcs:
		n.player = player
		n.look_target = look
		n.walkers = walkers


func _sit(r: Dictionary, seat: Dictionary) -> Npc:
	var n := Npc.new()
	add_child(n)
	n.setup(r, Npc.Mode.SIT, "SitType")
	n.global_position = seat["pos"]
	n.face(seat["yaw"])
	npcs.append(n)
	return n


func _stand(r: Dictionary, pos: Vector3, yaw: float, clip: String) -> Npc:
	var n := Npc.new()
	add_child(n)
	n.setup(r, Npc.Mode.STAND, clip)
	n.global_position = pos
	n.face(yaw)
	npcs.append(n)
	return n


func _walk(r: Dictionary, route: Array, start: int) -> Npc:
	var n := Npc.new()
	add_child(n)
	n.setup(r, Npc.Mode.WALK, "Walk")
	n.route = route
	n._i = (start + 1) % route.size()
	n.global_position = route[start]["p"]
	var nxt: Vector3 = route[n._i]["p"] - route[start]["p"]
	n.face(atan2(nxt.x, nxt.z))
	npcs.append(n)
	walkers.append(n)
	return n


func _process(delta: float) -> void:
	# the two in the lobby take turns talking
	if _chat.size() == 2:
		_chat_t += delta
		if _chat_t > 5.5:
			_chat_t = randf_range(-1.5, 0.5)
			var a: Npc = _chat[0]
			var b: Npc = _chat[1]
			var a_talks: bool = a.body.clip != "Talk"
			a.idle_clip = "Talk" if a_talks else "Idle"
			b.idle_clip = "Idle" if a_talks else "Talk"
			a.body.play(a.idle_clip, 0.6)
			b.body.play(b.idle_clip, 0.6)


func door_openers() -> Array:
	var out := []
	for n: Npc in walkers:
		out.append(n.global_position)
	return out


## Everyone in a row on the plaza, for review shots.
func _lineup(look: Node3D) -> void:
	var c := _cast()
	var cast := [c["visitor"], c["chat_a"], c["commissioner"], c["clerk_e"], c["stroller"], c["runner"], c["usher"], c["chat_b"], c["reception"], c["clerk_w"]]
	var clips := ["Idle", "Talk", "Idle", "IdleB", "Idle", "Idle", "HandsBack", "Talk", "IdleB", "Idle"]
	for i in cast.size():
		var n := Npc.new()
		add_child(n)
		n.setup(cast[i], Npc.Mode.STAND, clips[i])
		n.global_position = Vector3((i - (cast.size() - 1) / 2.0) * 0.82, 0.12, 12.0)
		n.face(0.0)
		n._waved = true
		npcs.append(n)


## Debug (--check-routes): report where a walking route runs into something solid.
func check_routes() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	var space := get_world_3d().direct_space_state
	var q := PhysicsShapeQueryParameters3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.24
	q.shape = sph
	var excl: Array[RID] = []
	for n in find_children("*", "StaticBody3D", true, false):
		excl.append((n as StaticBody3D).get_rid())
	q.exclude = excl
	var names := ["visitor", "runner", "stroller"]
	var routes := [visitor_route(), runner_route(), stroller_route()]
	for r in routes.size():
		var rt: Array = routes[r]
		for i in rt.size():
			var a: Vector3 = rt[i]["p"]
			var b: Vector3 = rt[(i + 1) % rt.size()]["p"]
			var steps := int(ceil(a.distance_to(b) / 0.2))
			for k in steps + 1:
				var p := a.lerp(b, float(k) / steps)
				for h in [0.35, 1.0]:
					q.transform = Transform3D(Basis(), p + Vector3(0, h, 0))
					var hits := space.intersect_shape(q, 4)
					if hits.size() > 0:
						var col: Object = hits[0]["collider"]
						print("ROUTE %s seg %d->%d at (%.2f, %.2f) h%.2f hits %s" % [names[r], i, (i + 1) % rt.size(), p.x, p.z, h, col.get_parent().name if col else "?"])
	print("ROUTE CHECK DONE")
