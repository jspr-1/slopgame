class_name TownMap
extends RefCounted
## Draws the village seen from above: areas and zones, roads, buildings, lots, hookups and work sites.
## Shared by the planning table and the map (M). to_map turns a village position (metres) into a screen point.


static func draw(ci: CanvasItem, state: Dictionary, to_map: Callable, sc: float, selected := "", selected_road := "", labels := true) -> void:
	var font := ThemeDB.fallback_font
	var parcels: Dictionary = state["parcels"]
	for p in Layout.PARCELS:
		var pc: Dictionary = parcels[p["id"]]
		var rect: Array = p["rect"]
		var a : Vector2 = to_map.call(Vector2(rect[0], rect[1]))
		var b : Vector2 = to_map.call(Vector2(rect[2], rect[3]))
		var col: Color = Infra.ZONE_COLOR.get(pc["zone"], Color.WHITE)
		ci.draw_rect(Rect2(a, b - a), Color(col, 0.35))
		var sel: bool = p["id"] == selected and selected_road == ""
		ci.draw_rect(Rect2(a, b - a), Color("26324d") if sel else Color(col.darkened(0.3), 0.8), false, 3.0 if sel else 1.5)

	for rd in Layout.ROADS:
		ci.draw_line(to_map.call(rd[0]), to_map.call(rd[1]), Color("5d6476"), maxf(3.0, 6.0 * sc))
	var roads: Dictionary = state["roads"]
	for k in Layout.PLANNED_ROADS:
		var pr: Dictionary = Layout.PLANNED_ROADS[k]
		var pa : Vector2 = to_map.call(pr["a"])
		var pb : Vector2 = to_map.call(pr["b"])
		if roads[k]["built"]:
			ci.draw_line(pa, pb, Color("5d6476"), maxf(3.0, 6.0 * sc))
		else:
			ci.draw_dashed_line(pa, pb, Color("f0a040") if selected_road != k else Color("c0602a"), maxf(3.0, 5.0 * sc), 10.0)
			if labels:
				ci.draw_string(font, (pa + pb) * 0.5 + Vector2(6, -6), pr["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("a0602a"))
	for b in [Layout.OFFICE, Layout.STORE, Layout.WAREHOUSE, Layout.FARM]:
		var s: Vector3 = b["size"]
		var half := Vector2(s.x, s.z) * 0.5
		if absf(sin(b["rot"])) > 0.5:
			half = Vector2(half.y, half.x)
		var c : Vector2 = to_map.call(b["pos"])
		if b.get("round", false):
			ci.draw_circle(c, half.x * sc, Color("f5f2ea"))
			ci.draw_arc(c, half.x * sc, 0.0, TAU, 48, Color("6a7590"), 1.0)
			continue
		ci.draw_rect(Rect2(c - half * sc, half * 2.0 * sc), Color("f5f2ea"))
		ci.draw_rect(Rect2(c - half * sc, half * 2.0 * sc), Color("6a7590"), false, 1.0)
	for h in Layout.HOUSES:
		var c2 : Vector2 = to_map.call(h["pos"])
		ci.draw_rect(Rect2(c2 - Vector2(4, 4) * sc, Vector2(8, 8) * sc), Color("e2645a"))
	var lots := {}
	for l in state["lots"]:
		lots[l["id"]] = l
	for def in Layout.LOTS:
		var l: Dictionary = lots.get(def["id"], {})
		var half2: Vector2 = (Layout.LARGE_LOT if def["size"] == "large" else Vector2(8, 8)) * 0.5
		if absf(sin(def["rot"])) > 0.5:
			half2 = Vector2(half2.y, half2.x)
		var c3 : Vector2 = to_map.call(def["pos"])
		var rr := Rect2(c3 - half2 * sc, half2 * 2.0 * sc)
		var kind: String = l.get("kind", "")
		if kind == "":
			ci.draw_rect(rr, Color(1, 1, 1, 0.5))
			ci.draw_rect(rr, Color("a07a50"), false, 1.0)
		elif Infra.is_plant(kind):
			var u: String = Infra.PLANTS[kind]["util"]
			ci.draw_rect(rr, Infra.UTIL_COLOR[u])
			if labels:
				ci.draw_string(font, rr.position + Vector2(2, rr.size.y * 0.5 + 5), Infra.PLANTS[kind]["name"], HORIZONTAL_ALIGNMENT_LEFT, rr.size.x + 40, 11, Color("26324d"))
		else:
			ci.draw_rect(rr, Color("f0a040") if kind == "construction" else Color("e2645a") if kind == "house" else Color("7d5fc4") if kind == "transport_hub" else Color("d9953f"))
		if labels:
			ci.draw_string(font, rr.position + Vector2(1, -2), def["id"], HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color("26324d"))
	# area labels last, on a light tag so roads don't cover them
	for p in (Layout.PARCELS if labels else []):
		var pc2: Dictionary = parcels[p["id"]]
		var rect2: Array = p["rect"]
		var a2 : Vector2 = to_map.call(Vector2(rect2[0], rect2[1])) + Vector2(4, 4)
		var line2: String = "not zoned" if pc2["zone"] == "" else "%s%s" % [pc2["zone"], ", mixed" if pc2["mixed"] else ""]
		if pc2["released"]:
			line2 += ", developers"
		var w1 := maxf(font.get_string_size(p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x, font.get_string_size(line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x)
		var hooked := 0
		for u in Infra.UTILS:
			if pc2["hook"][u]:
				hooked += 1
		w1 = maxf(w1, hooked * 12.0)
		ci.draw_rect(Rect2(a2, Vector2(w1 + 8, 46)), Color(1, 1, 1, 0.85))
		ci.draw_string(font, a2 + Vector2(4, 14), p["name"], HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("26324d"))
		ci.draw_string(font, a2 + Vector2(4, 28), line2, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Infra.ZONE_COLOR.get(pc2["zone"], UITheme.MUTED).darkened(0.4))
		var x := a2.x + 9
		for u in Infra.UTILS:
			if pc2["hook"][u]:
				ci.draw_circle(Vector2(x, a2.y + 38), 4.5, Infra.UTIL_COLOR[u])
				x += 12
	for w in state["works"]:
		var wp: Vector3 = w["pos"]
		var m : Vector2 = to_map.call(Vector2(wp.x, wp.z))
		ci.draw_circle(m, 7, Color("f0803c"))
		if labels:
			ci.draw_string(font, m + Vector2(9, 4), "%d%%" % int(w["progress"] * 100), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("a0401c"))
