class_name PaperView
extends RefCounted
## The Town Courier: masthead, day number and up to three big headlines, each with its picture.


static func build(sim: Sim) -> Control:
	var p := UiKit.card(Color(0.97, 0.95, 0.88))
	var v := UiKit.vbox(14)
	v.custom_minimum_size = Vector2(900, 0)
	p.add_child(v)
	var mast := UiKit.hbox(16)
	var title := UiKit.number("TOWN COURIER", 44)
	title.add_theme_color_override("font_color", Color(0.2, 0.2, 0.2))
	mast.add_child(UiKit.glyph("hall", 56))
	mast.add_child(title)
	mast.add_child(UiKit.number("·  %d" % sim.day(), 30, Color(0.4, 0.4, 0.4)))
	v.add_child(mast)
	var rule := ColorRect.new()
	rule.color = Color(0.2, 0.2, 0.2)
	rule.custom_minimum_size = Vector2(0, 4)
	v.add_child(rule)
	var papers: Array = sim.state["paper"]
	if papers.is_empty():
		v.add_child(UiKit.glyph("paper", 120))
	for i in papers.size():
		var h: Dictionary = papers[i]
		var row := UiKit.hbox(20)
		row.alignment = BoxContainer.ALIGNMENT_BEGIN
		row.add_child(UiKit.glyph(h["icon"], 96 if i == 0 else 64))
		var l := UiKit.number(h["text"], 40 if i == 0 else 28)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.add_child(l)
		v.add_child(row)
		if i == 0 and papers.size() > 1:
			var r2 := ColorRect.new()
			r2.color = Color(0.6, 0.6, 0.55)
			r2.custom_minimum_size = Vector2(0, 2)
			v.add_child(r2)
	return p
