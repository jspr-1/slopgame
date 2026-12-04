class_name Props
## Footprints of the things that stand on the ground: buildings, street furniture, signs, cars.
## Every placement site records what it puts down, so new props can step aside instead of
## clipping into what is already there, and `--audit-props` can list any two that still overlap.
##
## A footprint is a rectangle on the ground (centre, half size, yaw) plus a height band.

static var _items: Array = []   # {kind, c: Vector2, half: Vector2, yaw, y0, y1, owner}


static func clear() -> void:
	_items.clear()


## Record a footprint. `size` is the full x (width), y (height) and z (depth) of the prop.
## `owner` lets a footprint vanish when its node is freed (decor that comes and goes).
static func add(kind: String, pos: Vector3, size: Vector3, yaw := 0.0, owner: Node = null) -> void:
	_items.append({"kind": kind, "c": Vector2(pos.x, pos.z), "half": Vector2(size.x, size.z) * 0.5, "yaw": yaw,
		"y0": pos.y, "y1": pos.y + size.y, "owner": owner, "owned": owner != null})


## Drop the footprints a node recorded (before it is freed and rebuilt).
static func forget(owner: Node) -> void:
	_items = _items.filter(func(it): return it["owner"] != owner)


static func _prune() -> void:
	_items = _items.filter(func(it): return not it["owned"] or is_instance_valid(it["owner"]))


static func _axes(it: Dictionary) -> Array:
	var y: float = it["yaw"]
	# a footprint's local x runs along (cos, -sin) and local z along (sin, cos), as Basis(UP, yaw) does
	return [Vector2(cos(y), -sin(y)), Vector2(sin(y), cos(y))]


static func _corners(it: Dictionary) -> Array:
	var ax := _axes(it)
	var c: Vector2 = it["c"]
	var h: Vector2 = it["half"]
	var out := []
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			out.append(c + ax[0] * h.x * sx + ax[1] * h.y * sz)
	return out


## Do two footprints overlap by more than `slack` metres (separating axis test)?
static func hit(a: Dictionary, b: Dictionary, slack := 0.02) -> bool:
	if a["y1"] <= b["y0"] or b["y1"] <= a["y0"]:
		return false
	var ca := _corners(a)
	var cb := _corners(b)
	for ax in _axes(a) + _axes(b):
		var a0 := INF
		var a1 := -INF
		var b0 := INF
		var b1 := -INF
		for p in ca:
			var d: float = (p as Vector2).dot(ax)
			a0 = minf(a0, d)
			a1 = maxf(a1, d)
		for p in cb:
			var d: float = (p as Vector2).dot(ax)
			b0 = minf(b0, d)
			b1 = maxf(b1, d)
		if a1 - slack <= b0 or b1 - slack <= a0:
			return false
	return true


## Keep a spot clear for something that comes later (a zone sign, a decor point where utility
## poles and boxes appear). Reserved spots steer placement but are not reported as overlaps.
static func reserve(pos: Vector3, size: Vector3, yaw := 0.0) -> void:
	add("reserved", pos, size, yaw)


## Is this spot clear of every footprint recorded so far?
static func is_free(pos: Vector3, size: Vector3, yaw := 0.0, gap := 0.3) -> bool:
	_prune()
	var me := {"c": Vector2(pos.x, pos.z), "half": Vector2(size.x, size.z) * 0.5 + Vector2(gap, gap), "yaw": yaw, "y0": pos.y, "y1": pos.y + size.y}
	for it in _items:
		if hit(me, it):
			return false
	return true


## The nearest clear spot to `pos`, stepping along `dir` (and back the other way); `pos` itself
## when nothing within `reach` metres is clear.
static func find_free(pos: Vector3, size: Vector3, dir: Vector3, yaw := 0.0, reach := 4.0) -> Vector3:
	var step := 0.25
	var d := 0.0
	while d <= reach:
		for s in ([1.0] if d == 0.0 else [1.0, -1.0]):
			var p: Vector3 = pos + dir.normalized() * d * s
			if is_free(p, size, yaw):
				return p
		d += step
	return pos


## Every overlapping pair, as text, for `--audit-props`.
static func overlaps() -> Array:
	_prune()
	var out := []
	for i in _items.size():
		for j in range(i + 1, _items.size()):
			var a: Dictionary = _items[i]
			var b: Dictionary = _items[j]
			if a["kind"] != "reserved" and b["kind"] != "reserved" and hit(a, b, 0.05):
				out.append("%s at %s  x  %s at %s" % [a["kind"], a["c"].snapped(Vector2(0.1, 0.1)), b["kind"], b["c"].snapped(Vector2(0.1, 0.1))])
	return out


static func count() -> int:
	_prune()
	return _items.size()


## Record a footprint given in a building's own frame: `origin` and `rot` place the building,
## `local` is the bottom centre of the prop inside it.
static func add_at(kind: String, origin: Vector3, rot: float, local: Vector3, size: Vector3, owner: Node = null, yaw := 0.0) -> void:
	add(kind, origin + Basis(Vector3.UP, rot) * local, size, rot + yaw, owner)
