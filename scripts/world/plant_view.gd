class_name PlantView
extends StaticBody3D
## A utility plant you can walk into. The machines show what the plant is doing (they spin
## faster under load, lamps go amber or red) and the controls inside are what you use to run it:
##   - the main valve or lever sets the output (hold E to open, Q to close)
##   - the district board connects each area of the village (E on a valve, breaker or patch jack)
##   - worn parts are swapped by carrying a spare from the shelf to the machine
##   - fuel/chemicals are carried as sacks from the pile to the hopper
##   - the manager's office desk opens the plant's dashboard

const S := Layout.PLANT_SIZE

var world: World
var lot: Dictionary
var kind: String
var info: Dictionary
var _rotors: Array = []          # [Node3D, axis, factor]
var _blinkers: Array = []        # StandardMaterial3D, flicker with load
var _status_mat: StandardMaterial3D
var _part_lamps: Array = []
var _part_labels: Array = []
var _switches := {}              # district -> {node, lamp, label, cable}
var _wheel: Node3D
var _needle: Node3D
var _hopper_fill: MeshInstance3D
var _sacks: Array = []
var _spares: Array = []
var _smoke: Array = []
var _items := {}                 # interactable dicts by name
var _load := 0.0
var _running := false
var _broken := false
var _t := 0.0


func setup(w: World, def: Dictionary, k: String) -> PlantView:
	world = w
	lot = def
	kind = k
	info = Infra.PLANTS[k]
	name = "Plant_" + def["id"]
	position = Layout.to3(def["pos"])
	rotation.y = def["rot"]
	return self


func _ready() -> void:
	var wall: Color = {"waterworks": Color("d6e9f7"), "power_plant": Color("e9dccb"), "gasworks": Color("f3e3c2"), "datacenter": Color("dfe6f0"), "exchange": Color("e7def4")}[kind]
	var roof: Color = Infra.UTIL_COLOR[info["util"]].darkened(0.15)
	Build.hollow(self, S, wall, roof, 3.2, 3.4)
	Build.box(self, Vector3(S.x - 0.8, 0.04, S.z - 0.8), Vector3(0, 0.03, 0), Color("8f97a8"), false, Vector3.ZERO, false)
	for i in 3:
		Build.box(self, Vector3(0.25, 0.045, S.z - 1.2), Vector3(-4.0 + i * 4.0, 0.035, 0), Color("f2c94c"), false, Vector3.ZERO, false)
	var front := S.z / 2
	Build.box(self, Vector3(9, 1.2, 0.2), Vector3(0, S.y - 1.0, front + 0.05), roof.darkened(0.2))
	Build.label(self, info["name"].to_upper(), Vector3(0, S.y - 1.0, front + 0.17), 70, Color.WHITE, roof.darkened(0.5))
	Build.label(self, "LOT " + lot["id"], Vector3(4.0, 3.9, front + 0.17), 28, Color.WHITE, roof.darkened(0.5))
	var wk := Kit.new()
	for x in [-5.5, 5.5]:
		wk.window(2.6, 1.6, Vector3(x, 2.4, front), Models.FRAME_DARK, Kit.WINDOW, 3, Models.GLASS_BLUE, true)
	wk.commit(self, "Windows")
	_status_mat = Build.mat(Color("4fbf6a"), 0.3, 2.5).duplicate()
	Build.put(self, Build.sphere_mesh(0.3), Vector3(0, 4.0, front + 0.3), _status_mat, Vector3.ZERO, false)
	Build.put(self, Build.sphere_mesh(0.35), Vector3(0, S.y - 0.6, -S.z / 2 + 1.0), _status_mat, Vector3.ZERO, false)
	var light := OmniLight3D.new()
	light.position = Vector3(0, S.y - 1.3, 0)
	light.omni_range = 13.0
	light.light_energy = 1.0
	light.light_color = Color(1.0, 0.96, 0.88)
	add_child(light)
	match kind:
		"waterworks":
			_make_water()
		"power_plant":
			_make_power()
		"gasworks":
			_make_gas()
		_:
			_make_racks()
	_make_parts()
	_make_console()
	_make_board()
	if info["feed_rate"] > 0.0:
		_make_feed()
	_make_shelf()
	_make_office()


# ---------------------------------------------------------------- helpers

func _gp(local: Vector3) -> Vector3:
	return to_global(local) if is_inside_tree() else Layout.to3(lot["pos"]) + Basis(Vector3.UP, lot["rot"]) * local


func _interact(name_: String, local: Vector3, kind_: String, text: String, radius := 2.2, aim := true) -> Dictionary:
	var it := world._add_interact(_gp(local), kind_, "pc:%s:%s" % [lot["id"], name_], text, radius)
	it["aim"] = aim
	it["lot"] = lot["id"]
	_items[name_] = it
	return it


func _rotor(node: Node3D, axis: Vector3, factor: float) -> void:
	_rotors.append([node, axis, factor])


# ---------------------------------------------------------------- main machines

func _make_water() -> void:
	var blue := Color("4f86d6")
	# two big tanks, a pump with a flywheel and pipes into the wall
	for x in [-5.0, 5.0]:
		Build.put(self, Build.cyl_mesh(1.3, 1.3, 3.6, 24), Vector3(x, 1.8, -4.3), Build.mat(Color("cfe3f7")))
		Build.put(self, Build.sphere_mesh(1.3, 1.0), Vector3(x, 3.6, -4.3), Build.mat(Color("cfe3f7")))
		Build.add_cyl_shape(self, 1.3, 3.6, Vector3(x, 1.8, -4.3))
		var bub := Build.mat(Color("7cc7f0"), 0.1, 1.2).duplicate()
		Build.put(self, Build.box_mesh(Vector3(0.3, 2.4, 0.05)), Vector3(x, 1.8, -2.98), bub, Vector3.ZERO, false)
		_blinkers.append(bub)
	Build.box(self, Vector3(4.2, 1.4, 1.8), Vector3(0, 0.7, -4.4), Color("3b4a7a"), true)
	Build.put(self, Build.cyl_mesh(0.7, 0.7, 1.6, 20), Vector3(0, 1.9, -4.4), Build.mat(blue), Vector3(0, 0, PI / 2))
	var fly := Node3D.new()
	fly.position = Vector3(1.0, 1.9, -4.4)
	add_child(fly)
	Build.put(fly, Build.cyl_mesh(1.0, 1.0, 0.15, 20), Vector3.ZERO, Build.mat(Color("8a93a6"), 0.4), Vector3(0, 0, PI / 2))
	for i in 3:
		Build.box(fly, Vector3(0.18, 1.9, 0.18), Vector3(0.1, 0, 0), Color("e0483f"), false, Vector3(i * PI / 3, 0, 0), false)
	_rotor(fly, Vector3.RIGHT, 6.0)
	for y in [0.6, 2.8]:
		Build.put(self, Build.cyl_mesh(0.22, 0.22, 2.6), Vector3(-2.2, y, -4.4), Build.mat(blue), Vector3(0, 0, PI / 2), false)
		Build.put(self, Build.cyl_mesh(0.22, 0.22, 2.6), Vector3(2.2, y, -4.4), Build.mat(blue), Vector3(0, 0, PI / 2), false)
	# rooftop water tower
	Build.put(self, Build.cyl_mesh(1.6, 1.6, 2.2, 20), Vector3(4.5, S.y + 1.6, -2.0), Build.mat(Color("cfe3f7")))
	Build.put(self, Build.cyl_mesh(0.0, 1.8, 0.9, 20), Vector3(4.5, S.y + 3.15, -2.0), Build.mat(blue))


func _make_power() -> void:
	# boiler with a glowing fire window, turbine with a spinning shaft, generator
	Build.box(self, Vector3(3.0, 3.6, 2.4), Vector3(-4.6, 1.8, -4.4), Color("8a5a3c").lightened(0.1), true)
	var fire := Build.mat(Color("ff8a3c"), 0.3, 3.0).duplicate()
	Build.put(self, Build.box_mesh(Vector3(1.4, 0.8, 0.05)), Vector3(-4.6, 1.0, -3.18), fire, Vector3.ZERO, false)
	_blinkers.append(fire)
	Build.put(self, Build.capsule_mesh(1.0, 4.4), Vector3(0.6, 1.4, -4.4), Build.mat(Color("8a93a6"), 0.4), Vector3(0, 0, PI / 2))
	Build.add_box_shape(self, Vector3(4.4, 2.0, 2.0), Vector3(0.6, 1.4, -4.4))
	var shaft := Node3D.new()
	shaft.position = Vector3(3.6, 1.4, -4.4)
	add_child(shaft)
	Build.put(shaft, Build.cyl_mesh(0.18, 0.18, 1.6), Vector3.ZERO, Build.mat(Color("c9ccd6"), 0.3), Vector3(0, 0, PI / 2))
	for i in 4:
		Build.box(shaft, Vector3(0.1, 1.6, 0.3), Vector3.ZERO, Color("f2b632"), false, Vector3(i * PI / 4, 0, 0), false)
	_rotor(shaft, Vector3.RIGHT, 9.0)
	Build.box(self, Vector3(1.8, 2.0, 2.0), Vector3(5.6, 1.0, -4.4), Color("f2b632"), true)
	Build.label(self, "GENERATOR", Vector3(5.6, 1.4, -3.38), 22, Color.WHITE, Color("8a5a1c"))
	Build.put(self, Build.cyl_mesh(0.3, 0.3, 3.4), Vector3(-4.6, 5.3, -4.4), Build.mat(Color("6b6f7a")), Vector3.ZERO, false)
	# chimney through the roof, with smoke when running
	Build.put(self, Build.cyl_mesh(0.8, 1.0, 6.0, 20), Vector3(-5.0, S.y + 3.0, -4.0), Build.mat(Color("b05a45")))
	Build.put(self, Build.cyl_mesh(0.9, 0.9, 0.3, 20), Vector3(-5.0, S.y + 6.0, -4.0), Build.mat(Color("f4f4f4")))
	for i in 6:
		var puff := Build.put(self, Build.sphere_mesh(0.9), Vector3(-5.0, S.y + 6.5, -4.0), Build.mat(Color(0.75, 0.75, 0.78), 1.0), Vector3.ZERO, false)
		_smoke.append([puff, float(i) / 6.0])


func _make_gas() -> void:
	for x in [-4.6, 4.6]:
		Build.put(self, Build.sphere_mesh(1.5), Vector3(x, 1.9, -4.2), Build.mat(Color("f3e3c2").darkened(0.05)))
		Build.add_cyl_shape(self, 1.5, 3.0, Vector3(x, 1.5, -4.2))
		for lx in [-0.9, 0.9]:
			Build.box(self, Vector3(0.15, 0.8, 0.15), Vector3(x + lx, 0.4, -4.2), Color("6b6f7a"), false)
	Build.box(self, Vector3(3.0, 1.2, 1.8), Vector3(0, 0.6, -4.4), Color("e0743f"), true)
	var piston := Node3D.new()
	piston.position = Vector3(0, 1.6, -4.4)
	add_child(piston)
	Build.put(piston, Build.cyl_mesh(0.8, 0.8, 0.2, 20), Vector3.ZERO, Build.mat(Color("8a93a6"), 0.4), Vector3(PI / 2, 0, 0))
	Build.box(piston, Vector3(1.4, 0.15, 0.25), Vector3(0, 0, 0.12), Color("3a3a42"), false, Vector3.ZERO, false)
	_rotor(piston, Vector3.BACK, 7.0)
	for x2 in [-2.2, 2.2]:
		Build.put(self, Build.cyl_mesh(0.18, 0.18, 1.6), Vector3(x2, 1.7, -4.4), Build.mat(Color("f2c94c")), Vector3(0, 0, PI / 2), false)
	# flare stack on the roof
	Build.put(self, Build.cyl_mesh(0.18, 0.25, 5.0), Vector3(5.5, S.y + 2.5, -4.0), Build.mat(Color("c9ccd6")))
	var flame := Build.mat(Color("ff9a3c"), 0.3, 4.0).duplicate()
	var f := Build.put(self, Build.sphere_mesh(0.35, 0.9), Vector3(5.5, S.y + 5.3, -4.0), flame, Vector3.ZERO, false)
	_smoke.append([f, -1.0])
	_blinkers.append(flame)


func _make_racks() -> void:
	var dark := Color("2a3450") if kind == "datacenter" else Color("4a3a6a")
	for i in 5:
		var x := -4.8 + i * 2.4
		Build.box(self, Vector3(1.6, 2.6, 1.1), Vector3(x, 1.3, -4.9), dark, true)
		for row in 6:
			var m := Build.mat(Color("8cf0a0") if (i + row) % 3 != 0 else Color("6fc2ff"), 0.3, 2.5).duplicate()
			Build.put(self, Build.box_mesh(Vector3(0.12, 0.06, 0.02)), Vector3(x - 0.5 + (row % 3) * 0.35, 0.5 + row * 0.35, -4.33), m, Vector3.ZERO, false)
			_blinkers.append(m)
		if kind == "exchange":
			Build.label(self, "%d00-%d99" % [i + 1, i + 1], Vector3(x, 2.45, -4.33), 18, Color.WHITE, dark)
	# a big cooling fan on the side wall
	var fan := Node3D.new()
	fan.position = Vector3(7.5, 3.6, -3.0)
	add_child(fan)
	Build.put(self, Build.cyl_mesh(1.1, 1.1, 0.2, 24), Vector3(7.6, 3.6, -3.0), Build.mat(Color("6b6f7a")), Vector3(0, 0, PI / 2), false)
	for k in 3:
		Build.box(fan, Vector3(0.05, 1.8, 0.35), Vector3(-0.15, 0, 0), Color("c9ccd6"), false, Vector3(k * PI / 3, 0, 0.2), false)
	_rotor(fan, Vector3.RIGHT, 10.0)
	# antenna mast on the roof
	Build.put(self, Build.cyl_mesh(0.08, 0.15, 6.0), Vector3(-5.0, S.y + 3.0, -3.5), Build.mat(Color("c9ccd6")))
	for y in [1.5, 3.0, 4.5]:
		Build.box(self, Vector3(1.2 - y * 0.15, 0.06, 0.06), Vector3(-5.0, S.y + y, -3.5), Color("c9ccd6"), false)
	var tip := Build.mat(Color("e0483f"), 0.3, 3.0).duplicate()
	Build.put(self, Build.sphere_mesh(0.15), Vector3(-5.0, S.y + 6.1, -3.5), tip, Vector3.ZERO, false)
	_blinkers.append(tip)


# ---------------------------------------------------------------- controls

func _make_parts() -> void:
	var spots := [Vector3(-2.3, 1.2, -3.2), Vector3(2.3, 1.2, -3.2)]
	if kind in ["datacenter", "exchange"]:
		spots = [Vector3(-2.4, 1.2, -4.25), Vector3(2.4, 1.2, -4.25)]
	for i in info["parts"].size():
		var p: Vector3 = spots[i]
		var housing := Color("c9ccd6") if i == 0 else Color("8a93a6")
		Build.box(self, Vector3(0.9, 0.7, 0.4), p, housing, false)
		Build.put(self, Build.cyl_mesh(0.22, 0.22, 0.12, 16), p + Vector3(0, 0, 0.25), Build.mat(Color("3a3a42")), Vector3(PI / 2, 0, 0), false)
		var lamp := Build.mat(Color("4fbf6a"), 0.3, 3.0).duplicate()
		Build.put(self, Build.sphere_mesh(0.1), p + Vector3(0.32, 0.45, 0.15), lamp, Vector3.ZERO, false)
		_part_lamps.append(lamp)
		var lbl := Build.label(self, "", p + Vector3(0, 0.75, 0.25), 20, Color("26324d"), Color.WHITE)
		lbl.outline_size = 8
		_part_labels.append(lbl)
		var it := _interact("part%d" % i, p, "pctrl", "", 2.4)
		it["act"] = "part"
		it["idx"] = i


func _make_console() -> void:
	var c := Vector3(0, 0, -0.6)
	Build.box(self, Vector3(2.2, 1.0, 0.9), c + Vector3(0, 0.5, 0), Color("4f7fc4"), true)
	Build.box(self, Vector3(2.2, 0.08, 1.0), c + Vector3(0, 1.04, 0), Color("3b4a7a"), false, Vector3(-0.25, 0, 0), false)
	Build.label(self, info["control"].to_upper(), c + Vector3(0, 0.6, 0.47), 20, Color.WHITE, Color("26324d")).outline_size = 6
	# gauge with a needle that shows the load
	Build.put(self, Build.cyl_mesh(0.32, 0.32, 0.06, 24), c + Vector3(0.6, 1.3, 0.3), Build.mat(Color.WHITE), Vector3(PI / 2, 0, 0), false)
	Build.put(self, Build.cyl_mesh(0.1, 0.1, 0.02, 12), c + Vector3(0.6, 1.3, 0.335), Build.mat(Color("e0483f")), Vector3(PI / 2, 0, 0), false)
	_needle = Node3D.new()
	_needle.position = c + Vector3(0.6, 1.3, 0.345)
	add_child(_needle)
	Build.box(_needle, Vector3(0.03, 0.26, 0.01), Vector3(0, 0.12, 0), Color("e0483f"), false, Vector3.ZERO, false)
	_wheel = Node3D.new()
	_wheel.position = c + Vector3(-0.5, 1.35, 0.3)
	add_child(_wheel)
	if kind in ["datacenter", "exchange"]:
		Build.box(_wheel, Vector3(0.12, 0.6, 0.12), Vector3(0, 0.3, 0), Color("e0483f"), false, Vector3.ZERO, false)
		Build.put(_wheel, Build.sphere_mesh(0.13), Vector3(0, 0.62, 0), Build.mat(Color("2a2a32")), Vector3.ZERO, false)
	else:
		Build.put(_wheel, Build.cyl_mesh(0.42, 0.42, 0.06, 24), Vector3.ZERO, Build.mat(Color("e0483f")), Vector3(PI / 2, 0, 0), false)
		Build.put(_wheel, Build.cyl_mesh(0.32, 0.32, 0.08, 24), Vector3.ZERO, Build.mat(Color("4f7fc4")), Vector3(PI / 2, 0, 0), false)
		for k in 3:
			Build.box(_wheel, Vector3(0.06, 0.8, 0.05), Vector3.ZERO, Color("e0483f"), false, Vector3(0, 0, k * PI / 3), false)
	var it := _interact("throttle", c + Vector3(0, 1.2, 0.2), "pctrl", "", 2.0)
	it["act"] = "throttle"


func _make_board() -> void:
	var x := -S.x / 2 + 0.45
	Build.box(self, Vector3(0.15, 2.4, 6.0), Vector3(x, 1.7, -1.0), Color("e9ecf2"), false)
	Build.label(self, info["board"].to_upper(), Vector3(x + 0.1, 3.15, -1.0), 22, Color("26324d"), Color.WHITE, Vector3(0, PI / 2, 0)).outline_size = 6
	var ids := []
	for p in Layout.PARCELS:
		if p["id"] != "works":
			ids.append(p["id"])
	var telecom := kind in ["datacenter", "exchange"]
	if telecom:
		Build.box(self, Vector3(0.25, 0.5, 5.6), Vector3(x + 0.15, 0.95, -1.0), Color("2a3450"), false, Vector3.ZERO, false)
		Build.label(self, "SWITCH", Vector3(x + 0.3, 0.95, -3.4), 18, Color.WHITE, Color("2a3450"), Vector3(0, PI / 2, 0))
	for i in ids.size():
		var pid: String = ids[i]
		var z := -3.4 + i * 0.95
		var sw := Node3D.new()
		sw.position = Vector3(x + 0.1, 1.9, z)
		add_child(sw)
		var lamp := Build.mat(Color("8a8f9c"), 0.3, 1.0).duplicate()
		Build.put(self, Build.sphere_mesh(0.08), Vector3(x + 0.12, 2.45, z), lamp, Vector3.ZERO, false)
		var cable: Node3D = null
		match kind:
			"power_plant":
				Build.box(self, Vector3(0.12, 0.6, 0.4), Vector3(x + 0.12, 1.9, z), Color("3a3a42"), false, Vector3.ZERO, false)
				Build.box(sw, Vector3(0.25, 0.08, 0.12), Vector3(0.12, 0, 0), Color("f2f2f2"), false, Vector3.ZERO, false)
			"waterworks", "gasworks":
				Build.put(self, Build.cyl_mesh(0.07, 0.07, 1.0), Vector3(x + 0.2, 1.4, z), Build.mat(Infra.UTIL_COLOR[info["util"]]), Vector3.ZERO, false)
				Build.put(sw, Build.cyl_mesh(0.22, 0.22, 0.05, 16), Vector3(0.14, 0, 0), Build.mat(Color("e0483f")), Vector3(0, 0, PI / 2), false)
				Build.box(sw, Vector3(0.05, 0.4, 0.05), Vector3(0.17, 0, 0), Color("e0483f"), false, Vector3.ZERO, false)
			_:
				Build.put(self, Build.cyl_mesh(0.07, 0.07, 0.05, 12), Vector3(x + 0.1, 1.9, z), Build.mat(Color("1d1d26")), Vector3(0, 0, PI / 2), false)
				cable = Node3D.new()
				add_child(cable)
				var len := 1.0
				Build.box(cable, Vector3(0.05, len, 0.05), Vector3(x + 0.18, 1.9 - len * 0.5, z), Color("f2b632") if kind == "datacenter" else Color("4fa3e0"), false, Vector3.ZERO, false)
				Build.box(cable, Vector3(0.1, 0.1, 0.1), Vector3(x + 0.18, 1.9, z), Color("2a2a32"), false, Vector3.ZERO, false)
		var lbl := Build.label(self, String(Layout.parcel_by_id(pid)["name"]).replace(" ", "\n"), Vector3(x + 0.12, 2.8, z), 14, Color("26324d"), Color.WHITE, Vector3(0, PI / 2, 0))
		lbl.outline_size = 6
		_switches[pid] = {"node": sw, "lamp": lamp, "cable": cable, "on": null}
		var it := _interact("d_" + pid, Vector3(x + 0.2, 1.9, z), "pctrl", "", 2.2)
		it["act"] = "district"
		it["district"] = pid


func _make_feed() -> void:
	# hopper at the back right, pile of sacks by the door
	var hp := Vector3(5.6, 0, -1.6)
	Build.box(self, Vector3(1.6, 1.2, 1.6), hp + Vector3(0, 0.6, 0), Color("6b6f7a"), true)
	Build.put(self, Build.cyl_mesh(1.1, 0.5, 0.9, 4), hp + Vector3(0, 1.65, 0), Build.mat(Color("8a93a6"), 0.5), Vector3(0, PI / 4, 0))
	_hopper_fill = Build.box(self, Vector3(1.3, 1.0, 0.05), hp + Vector3(0, 0.6, 0.81), Color("c9a479"), false, Vector3.ZERO, false)
	Build.label(self, "HOPPER: " + info["feed"].to_upper(), hp + Vector3(0, 2.4, 0.4), 20, Color("26324d"), Color.WHITE).outline_size = 6
	var it := _interact("hopper", hp + Vector3(0, 1.3, 0.5), "pctrl", "", 2.4)
	it["act"] = "hopper"
	var pp := Vector3(5.6, 0, 3.6)
	var sack_col: Color = {"chlorine": Color("e9f3ff"), "fuel pellets": Color("8a5a3c"), "biomass": Color("7fb069")}.get(info["feed"], Color("c9a479"))
	for i in 8:
		var s := Build.put(self, Build.capsule_mesh(0.3, 0.9), pp + Vector3(-0.6 + (i % 4) * 0.4 + (0.2 if i >= 4 else 0.0), 0.3 + int(i / 4) * 0.45, 0.3 * ((i % 2) - 0.5)), Build.mat(sack_col), Vector3(PI / 2, 0, 0), false)
		_sacks.append(s)
	Build.label(self, info["feed"].to_upper() + " DELIVERIES", pp + Vector3(0, 1.6, 0), 18, Color("26324d"), Color.WHITE).outline_size = 6
	var it2 := _interact("pile", pp + Vector3(0, 0.8, 0), "pctrl", "", 2.2)
	it2["act"] = "pile"


func _make_shelf() -> void:
	var sp := Vector3(7.2, 0, 1.0) if info["feed_rate"] > 0.0 else Vector3(6.6, 0, 1.0)
	Build.box(self, Vector3(0.6, 2.0, 1.8), sp + Vector3(0, 1.0, 0), Color("d8c3a5"), true)
	for y in [0.7, 1.4]:
		Build.box(self, Vector3(0.7, 0.05, 1.8), sp + Vector3(-0.05, y, 0), Color("a8774f"), false, Vector3.ZERO, false)
	for i in 4:
		var b := Build.box(self, Vector3(0.4, 0.3, 0.35), sp + Vector3(-0.35, 0.88 + int(i / 2) * 0.7, -0.45 + (i % 2) * 0.9), Color("4f7fc4"), false, Vector3.ZERO, false)
		_spares.append(b)
	Build.label(self, "SPARE PARTS", sp + Vector3(-0.35, 2.2, 0), 18, Color("26324d"), Color.WHITE, Vector3(0, -PI / 2, 0)).outline_size = 6
	var it := _interact("shelf", sp + Vector3(-0.4, 1.2, 0), "pctrl", "", 2.0)
	it["act"] = "shelf"


func _make_office() -> void:
	# manager's office: a glass booth in the front left corner with a desk and a screen
	var o := Vector3(-5.6, 0, 3.6)
	Build.put(self, Build.box_mesh(Vector3(4.0, 2.6, 0.08)), o + Vector3(0, 1.3, -1.8), Build.glass(Color(0.8, 0.9, 1.0, 0.25)), Vector3.ZERO, false)
	Build.add_box_shape(self, Vector3(4.0, 2.6, 0.08), o + Vector3(0, 1.3, -1.8))
	Build.put(self, Build.box_mesh(Vector3(0.08, 2.6, 2.2)), o + Vector3(2.0, 1.3, -0.7), Build.glass(Color(0.8, 0.9, 1.0, 0.25)), Vector3.ZERO, false)
	Build.add_box_shape(self, Vector3(0.08, 2.6, 1.6), o + Vector3(2.0, 1.3, -1.0))
	Build.box(self, Vector3(4.2, 0.1, 3.8), o + Vector3(0, 2.6, 0), Color("e9ecf2"), false)
	Build.label(self, "MANAGER", o + Vector3(0, 2.25, -1.75), 22, Color("26324d"), Color.WHITE).outline_size = 6
	Build.box(self, Vector3(2.0, 0.8, 0.9), o + Vector3(-0.4, 0.4, -0.6), Color("a8774f"), true)
	Build.box(self, Vector3(0.9, 0.6, 0.06), o + Vector3(-0.4, 1.15, -0.85), Color("2a3450"), false)
	Build.put(self, Build.box_mesh(Vector3(0.8, 0.5, 0.02)), o + Vector3(-0.4, 1.15, -0.81), Build.mat(Color("6fc2ff"), 0.3, 2.2), Vector3.ZERO, false)
	Build.box(self, Vector3(0.6, 0.9, 0.6), o + Vector3(-0.4, 0.45, 0.3), Color("3b4a7a"), false)
	var it := _interact("office", o + Vector3(-0.4, 1.0, 0.2), "plant_office", "Open the plant manager's dashboard", 1.8, false)
	it["id2"] = lot["id"]


# ---------------------------------------------------------------- live state

func apply(b: Dictionary, parcels: Dictionary, carrying: Dictionary) -> void:
	var pl: Dictionary = b["plant"]
	_load = clampf(pl["load"], 0.0, 1.2)
	_broken = pl["broken"]
	_running = not _broken and (pl["given"] + pl["exported"]) > 0.0
	var worst := 1.0
	for p in pl["parts"]:
		worst = minf(worst, p["cond"])
	var low_feed: bool = info["feed_rate"] > 0.0 and pl["hopper"] < 5.0
	var col := Color("4fbf6a")
	if _broken:
		col = Color("e0483f")
	elif worst < 0.25 or low_feed or not _running:
		col = Color("f2b632")
	_status_mat.albedo_color = col
	_status_mat.emission = col
	var held: String = carrying.get("item", "")
	for i in pl["parts"].size():
		var part: Dictionary = pl["parts"][i]
		var c: float = part["cond"]
		var lc := Color("4fbf6a") if c > 0.5 else (Color("f2b632") if c > 0.2 else Color("e0483f"))
		_part_lamps[i].albedo_color = lc
		_part_lamps[i].emission = lc
		(_part_labels[i] as Label3D).text = "%s  %d%%" % [part["name"], int(c * 100)]
		var t := "%s: %d%% condition" % [part["name"], int(c * 100)]
		if held == "spare":
			t = "Fit the spare part as a new %s (now %d%%)" % [part["name"].to_lower(), int(c * 100)]
		elif c <= 0.0:
			t = "The %s is broken! Grab a spare from the shelf to fix it" % part["name"].to_lower()
		elif c < 0.5:
			t += ". Worn: grab a spare from the shelf"
		_items["part%d" % i]["text"] = t
	var thr: float = pl["throttle"]
	_wheel.rotation.z = -thr * TAU * (0.25 if kind in ["datacenter", "exchange"] else 1.0)
	if kind in ["datacenter", "exchange"]:
		_wheel.rotation.z = -thr * 1.4 + 0.7
	_needle.rotation.z = lerpf(1.2, -1.2, clampf(_load, 0.0, 1.0))
	_items["throttle"]["text"] = "%s %d%%  (hold E to open, Q to close)%s" % [info["control"], int(thr * 100), "  Above 80%% the parts wear fast!" if thr > 0.8 else ""]
	var util_name: String = Infra.UTIL_NAME[info["util"]].to_lower()
	for pid in _switches:
		var on: bool = pl["districts"].get(pid, false)
		var sw: Dictionary = _switches[pid]
		var hooked: bool = parcels.get(pid, {}).get("hook", {}).get(info["util"], false)
		var lamp: StandardMaterial3D = sw["lamp"]
		var lcol := Color("4fbf6a") if on and hooked else (Color("f2b632") if on else Color("8a8f9c"))
		lamp.albedo_color = lcol
		lamp.emission = lcol
		var node: Node3D = sw["node"]
		match kind:
			"power_plant":
				node.rotation.z = 0.6 if on else -0.6
			"waterworks", "gasworks":
				node.rotation.x = PI / 2 if on else 0.0
			_:
				(sw["cable"] as Node3D).visible = on
		var pname: String = Layout.parcel_by_id(pid)["name"]
		var verb: String = {"power_plant": "breaker", "waterworks": "valve", "gasworks": "valve"}.get(kind, "cable")
		var txt := "%s %s for %s: %s" % [("Flip the" if verb == "breaker" else ("Turn the" if verb == "valve" else "Patch the")), verb, pname, "ON" if on else "off"]
		if not hooked:
			txt += "  (no %s hookup there yet: use the planning table)" % util_name
		_items["d_" + pid]["text"] = txt
	if info["feed_rate"] > 0.0:
		var f := clampf(pl["hopper"] / Infra.HOPPER_SIZE, 0.0, 1.0)
		_hopper_fill.scale = Vector3(1, maxf(0.02, f), 1)
		_hopper_fill.position.y = 0.1 + 0.5 * f
		var n := int(ceil(pl["pile"] / Infra.SACK))
		for i in _sacks.size():
			(_sacks[i] as Node3D).visible = i < n
		var ht := "Hopper %d / %d %s" % [int(pl["hopper"]), int(Infra.HOPPER_SIZE), info["feed"]]
		_items["hopper"]["text"] = ("Tip your sack into the hopper (%d / %d)" % [int(pl["hopper"]), int(Infra.HOPPER_SIZE)]) if held == "feed" else ht + (". Bring a sack from the pile by the door" if pl["hopper"] < Infra.HOPPER_SIZE - 9.0 else "")
		_items["pile"]["text"] = ("Put the sack back on the pile" if held == "feed" else ("Pick up a sack of %s (%d left)" % [info["feed"], int(pl["pile"])] if pl["pile"] >= 1.0 else "No %s left: order more in the manager's office" % info["feed"]))
	for i in _spares.size():
		(_spares[i] as Node3D).visible = i < pl["spares"]
	_items["shelf"]["text"] = "Put the spare part back" if held == "spare" else ("Take a spare part (%d on the shelf)" % pl["spares"] if pl["spares"] > 0 else "No spare parts: buy some in the manager's office")


func _process(delta: float) -> void:
	_t += delta
	var spd := 0.0 if not _running else (0.3 + _load)
	for r in _rotors:
		var n: Node3D = r[0]
		n.rotate_object_local(r[1], delta * spd * r[2])
	var blink := 1.0 if _running else 0.15
	for i in _blinkers.size():
		var m: StandardMaterial3D = _blinkers[i]
		m.emission_energy_multiplier = blink * (1.5 + 1.5 * absf(sin(_t * (2.0 + _load * 6.0) + i * 1.3)))
	if _broken:
		_status_mat.emission_energy_multiplier = 3.0 if fmod(_t, 0.8) < 0.4 else 0.2
	else:
		_status_mat.emission_energy_multiplier = 2.5
	for s in _smoke:
		var puff: MeshInstance3D = s[0]
		if s[1] < 0.0:
			puff.visible = _running
			puff.scale = Vector3.ONE * (0.8 + 0.3 * sin(_t * 12.0) + _load * 0.6)
			continue
		var ph := fmod(_t * 0.25 + s[1], 1.0)
		puff.visible = _running
		puff.position = Vector3(-5.0 + ph * 3.0, S.y + 6.5 + ph * 7.0, -4.0 + ph * 1.5)
		puff.scale = Vector3.ONE * (0.6 + ph * 1.6) * (0.5 + _load)


func remove_interacts() -> void:
	for it in _items.values():
		world._remove_interact(it["id"])
