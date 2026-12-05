class_name BriefingView
extends RefCounted
## The assistant's morning folder: seven lines, each an icon, a number and an arrow against yesterday.

const ICON := {"budget": "coin", "jobs": "jobs", "prices": "prices", "service": "service", "approval": "star",
	"election": "ballot", "promises": "promise"}
const GOOD_UP := {"budget": true, "jobs": true, "prices": false, "service": true, "approval": true, "election": true, "promises": true}


static func build(sim: Sim) -> Control:
	var p := UiKit.card(Color(0.93, 0.96, 0.9))
	var v := UiKit.vbox(8)
	v.custom_minimum_size = Vector2(520, 0)
	p.add_child(v)
	var top := UiKit.hbox(12)
	var who := UiKit.glyph("", 64)
	who.actor = sim.data.actor["assistant"]
	top.add_child(who)
	top.add_child(UiKit.glyph("briefing", 56))
	v.add_child(top)
	for line in sim.state["briefing"]:
		var k: String = line["key"]
		var row := UiKit.hbox(16)
		row.add_child(UiKit.glyph(ICON.get(k, "star"), 44))
		var txt := str(line["value"])
		match k:
			"jobs", "service":
				txt += "%"
			"prices":
				txt = str(line["value"])
			"budget":
				txt = "%d  (%+d)" % [int(line["value"]), int(line.get("delta", 0))]
		var n := UiKit.number(txt, 30)
		n.custom_minimum_size = Vector2(220, 0)
		row.add_child(n)
		var a := UiKit.glyph("arrow", 34)
		a.dir = int(line["arrow"])
		a.good_up = GOOD_UP.get(k, true)
		row.add_child(a)
		v.add_child(row)
	if sim.state.get("auto_cut", false):
		var r := UiKit.hbox(10)
		r.add_child(UiKit.glyph("service_down", 44))
		r.add_child(UiKit.glyph("budget_down", 44))
		v.add_child(r)
	return p
