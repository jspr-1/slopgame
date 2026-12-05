class_name PoliticsView
extends Node3D
## Politics in the world: the poll board in the campaign office, posters for the mayors and
## the opponent in campaign season, and rosettes on the doors the staff want knocked on.

var world: World
var _board: SignLabel
var _board_key := ""
var _posters: Node3D
var _poster_key := ""
var _doors := {}        # home -> node

const POSTER_SPOTS := [
	[Vector2(-4.4, -7.4), 0.25], [Vector2(4.4, -7.4), -0.25],     # either side of the Town Hall steps
	[Vector2(-55.0, 9.0), 0.0], [Vector2(-69.0, 9.0), 0.0],    # by the park
	[Vector2(-9.0, 25.0), PI], [Vector2(9.0, 25.0), PI],       # outside the grocery
]


func _init(w: World) -> void:
	world = w
	name = "PoliticsView"


func _ready() -> void:
	var d: Dictionary = Layout.OFFICE
	var hall := Build.body_at(self, d["pos"], d["rot"], "PollBoard")
	# the poll board on the campaign office's back wall
	Build.box(hall, Vector3(0.06, 1.0, 1.6), Vector3(-9.3, 1.75, 8.4), Color("2e3450"), false, Vector3.ZERO, false)
	_board = Build.sign(hall, "50%", Vector3(-9.26, 1.75, 8.4), Vector2(1.4, 0.8), Color("2e3450"), Color.WHITE, Vector3(0, PI / 2, 0))


func apply(s: Dictionary) -> void:
	var pol: Dictionary = s.get("politics", {})
	if pol.is_empty():
		return
	var bk := "%d|%d" % [roundi(float(pol["poll"]) * 100.0), int(ceil(float(pol["days_left"])))]
	if bk != _board_key:
		_board_key = bk
		_board.text = "%d%%  ·  %dd" % [roundi(float(pol["poll"]) * 100.0), maxi(0, int(ceil(float(pol["days_left"]))))]
		_board.refit()
	var mayors: Array = pol["mayors"].values().filter(func(m): return m["office"]).map(func(m): return m["name"])
	var pk := "%s|%s|%s" % [pol["season"], pol["opponent"]["name"], ",".join(mayors)]
	if pk != _poster_key:
		_poster_key = pk
		if is_instance_valid(_posters):
			_posters.queue_free()
		_posters = Node3D.new()
		add_child(_posters)
		if pol["season"]:
			for i in POSTER_SPOTS.size():
				var spot: Array = POSTER_SPOTS[i]
				var mine := i % 2 == 0
				var who: String = (mayors[0] if not mayors.is_empty() else "Mayor") if mine else pol["opponent"]["name"]
				if mine and mayors.size() > 1:
					who = " & ".join(mayors)
				_poster(spot[0], spot[1], who, mine, int(pol["opponent"]["face"]))
	# doors to knock on
	var want := {}
	for h in pol.get("doors", []):
		want[h] = true
	for h in _doors.keys():
		if not want.has(h):
			(_doors[h] as Node).queue_free()
			_doors.erase(h)
			world._remove_interact("kn:" + h)
	for h in want:
		if not _doors.has(h):
			_doors[h] = _rosette(h)


func _poster(pos: Vector2, rot: float, who: String, mine: bool, face: int) -> void:
	var at := Props.find_free(Vector3(pos.x, 0, pos.y), Vector3(1.7, 2.4, 0.2), Basis(Vector3.UP, rot) * Vector3.RIGHT, rot)
	var b := Build.body_at(_posters, Vector2(at.x, at.z), rot, "Poster")
	Props.add("poster", at, Vector3(1.7, 2.4, 0.2), rot, b)
	var col := World.CAMPAIGN_BLUE if mine else World.CAMPAIGN_RED
	for x in [-0.75, 0.75]:
		Build.put(b, Build.cyl_mesh(0.05, 0.05, 2.4), Vector3(x, 1.2, 0), Build.mat(Color("8a6a4a")), Vector3.ZERO, false)
	Build.box(b, Vector3(1.7, 1.9, 0.06), Vector3(0, 1.45, 0), col, false, Vector3.ZERO, false)
	# a portrait: face disc with hair
	var look := People.look(face if not mine else 4242)
	Build.put(b, Build.cyl_mesh(0.34, 0.34, 0.02), Vector3(0, 1.75, 0.05), Build.mat(look["skin"]), Vector3(PI / 2, 0, 0), false)
	Build.put(b, Build.cyl_mesh(0.36, 0.36, 0.02), Vector3(0, 1.92, 0.045), Build.mat(look["hair"]), Vector3(PI / 2, 0, 0), false)
	for x in [-0.11, 0.11]:
		Build.put(b, Build.sphere_mesh(0.04), Vector3(x, 1.78, 0.07), Build.mat(Color("1d1d26")), Vector3.ZERO, false)
	Build.box(b, Vector3(0.22, 0.04, 0.02), Vector3(0, 1.62, 0.065), Color("8a3a3a"), false, Vector3.ZERO, false)
	Build.sign(b, who.to_upper(), Vector3(0, 1.0, 0.03), Vector2(1.5, 0.42), Color.WHITE, col.darkened(0.3))


func _rosette(home: String) -> Node3D:
	var door: Vector3 = Layout.doors().get(home, Vector3.ZERO)
	var n := Node3D.new()
	add_child(n)
	n.position = Props.find_free(door + Vector3(0.9, 0, 0.3), Vector3(0.8, 1.3, 0.2), Vector3.RIGHT)
	Props.add("rosette", n.position, Vector3(0.8, 1.3, 0.2), 0.0, n)
	Build.put(n, Build.cyl_mesh(0.04, 0.04, 1.3), Vector3(0, 0.65, 0), Build.mat(Color("8a6a4a")), Vector3.ZERO, false)
	Build.put(n, Build.box_mesh(Vector3(0.6, 0.4, 0.02)), Vector3(0.32, 1.1, 0), Build.mat(World.CAMPAIGN_BLUE), Vector3.ZERO, false)
	Build.put(n, Build.cyl_mesh(0.13, 0.13, 0.03), Vector3(0.32, 1.1, 0.02), Build.mat(World.CAMPAIGN_RED), Vector3(PI / 2, 0, 0), false)
	var it := world._add_interact(door + Vector3(0, 1.0, 0), "knock", "kn:" + home, "Knock", 2.2)
	it["home"] = home
	return n
