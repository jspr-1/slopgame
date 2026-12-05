class_name People
extends RefCounted
## Shared definitions for villagers as persons: names, traits, looks, income and education classes.
## Used by the host simulation (PeopleSim) and by clients (profile cards, 3D bodies).

const FIRST := ["Ava", "Ben", "Cleo", "Dan", "Ella", "Finn", "Gina", "Hugo", "Ida", "Jon", "Kira", "Leo", "Mia", "Nils", "Olga", "Paul",
	"Quinn", "Rosa", "Sam", "Tara", "Ugo", "Vera", "Wim", "Xena", "Yuri", "Zoe", "Amir", "Bea", "Carl", "Dina", "Emil", "Fay", "Gus",
	"Hana", "Ivo", "Jade", "Kai", "Lisa", "Max", "Nina", "Oscar", "Pia", "Rik", "Sofie", "Theo", "Uma", "Vince", "Wendy", "Yara", "Zeno",
	"Anouk", "Bram", "Cato", "Daan", "Eva", "Fleur", "Gijs", "Ilse", "Joris", "Lotte", "Mats", "Noor", "Otto", "Puck", "Roos", "Stijn"]
const LAST := ["Moss", "Baker", "Hale", "Reed", "Vos", "Brook", "Field", "Stone", "Mills", "Ward", "Bloom", "Kerr", "Lind", "Marsh",
	"Pike", "Quill", "Rowe", "Shaw", "Thorn", "Vale", "West", "Young", "Ash", "Birch", "Cole", "Dale", "Elm", "Frost", "Grove", "Hart",
	"Ives", "Jansen", "Kemp", "Lark", "Meyer", "Nash", "Oak", "Penn", "Rook", "Snow", "Teal", "Wren"]

## Ages: one year passes every AGE_DAYS game days.
const AGE_DAYS := 3
const ADULT := 18
const RETIRE := 67
const SCHOOL_FROM := 6

## A few traits each. They nudge what a person does and what they care about.
const TRAITS := ["thrifty", "social", "green", "ambitious", "homebody", "foodie"]
const TRAIT_ICON := {"thrifty": "coin", "social": "people", "green": "leaf", "ambitious": "up", "homebody": "house", "foodie": "bread"}

## Income class: 0 low, 1 middle, 2 high. Education: 0 basic, 1 trained, 2 degree.
const CLASS_NAME := ["Low", "Middle", "High"]
const EDU_NAME := ["Basic", "Trained", "Degree"]
const CLASS_COLOR := [Color("e0a35a"), Color("6fa8dc"), Color("8f6fd0")]

## Minimum education for a job at each kind of workplace.
const JOB_EDU := {"office": 1, "school": 2, "waterworks": 1, "power_plant": 1, "gasworks": 1, "datacenter": 2, "exchange": 1}

## Rank (career level 0..3) raises pay.
const RANK_PAY := 0.12
const PENSION := 14.0


static func job_edu(type: String) -> int:
	return JOB_EDU.get(type, 0)


## Income class from what a person earns per day and what they have saved.
static func income_class(earn: float, money: float) -> int:
	var s := earn + money / 20.0
	if s < 31.0:
		return 0
	if s < 45.0:
		return 1
	return 2


## The colors a person is drawn with, from their id (same on every computer).
static func look(id: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = id * 7919 + 13
	var shirt := Color.from_hsv(rng.randf(), rng.randf_range(0.3, 0.55), rng.randf_range(0.72, 0.92))
	var pants: Color = [Color("3b4a7a"), Color("5a4636"), Color("2e2e3a"), Color("c94b45"), Color("4f7fc4")][rng.randi() % 5]
	var skin: Color = [Color("f2c9a8"), Color("d9a27e"), Color("a8714e"), Color("7a4e32")][rng.randi() % 4]
	var hair: Color = [Color("2b2220"), Color("6b4226"), Color("d8b45a"), Color("b7b7b7"), Color("a3402e")][rng.randi() % 5]
	var h := rng.randf_range(0.92, 1.06)
	var style := rng.randi() % 12
	var hat := rng.randf() < 0.3
	return {"shirt": shirt, "pants": pants, "skin": skin, "hair": hair, "h": h, "style": style, "hat": hat}


## Draws a round portrait into a CanvasItem: used by profile cards and the campaign office.
static func draw_face(ci: CanvasItem, id: int, c: Vector2, r: float, age := 30.0, mood := 0.6) -> void:
	var lk := look(id)
	var skin: Color = lk["skin"]
	var hair: Color = lk["hair"]
	if age >= 60.0:
		hair = Color("d9d9d9")
	ci.draw_circle(c, r, Color(lk["shirt"]).lightened(0.55))
	# shoulders
	ci.draw_circle(c + Vector2(0, r * 1.05), r * 0.72, lk["shirt"])
	# head
	var hr := r * (0.5 if age >= ADULT else 0.56)
	var hc := c + Vector2(0, -r * 0.08)
	ci.draw_circle(hc, hr, skin)
	# hair
	match int(lk["style"]) % 4:
		0:
			ci.draw_arc(hc, hr * 0.98, PI * 1.05, TAU * 0.97, 18, hair, hr * 0.42, true)
		1:
			ci.draw_arc(hc, hr * 0.98, PI * 0.85, TAU * 1.07, 18, hair, hr * 0.5, true)
			ci.draw_rect(Rect2(hc + Vector2(-hr * 1.05, -hr * 0.1), Vector2(hr * 0.32, hr * 1.1)), hair)
			ci.draw_rect(Rect2(hc + Vector2(hr * 0.73, -hr * 0.1), Vector2(hr * 0.32, hr * 1.1)), hair)
		2:
			ci.draw_arc(hc, hr * 0.98, PI * 1.1, TAU * 0.95, 18, hair, hr * 0.36, true)
			ci.draw_circle(hc + Vector2(0, -hr * 1.05), hr * 0.32, hair)
		_:
			ci.draw_arc(hc, hr * 0.98, PI * 1.15, TAU * 0.92, 18, hair, hr * 0.3, true)
	if lk["hat"] and age >= ADULT:
		ci.draw_rect(Rect2(hc + Vector2(-hr * 1.15, -hr * 0.95), Vector2(hr * 2.3, hr * 0.2)), Color(lk["shirt"]).darkened(0.35))
		ci.draw_rect(Rect2(hc + Vector2(-hr * 0.7, -hr * 1.5), Vector2(hr * 1.4, hr * 0.6)), Color(lk["shirt"]).darkened(0.35))
	# eyes and mouth
	var ink := Color("23232b")
	ci.draw_circle(hc + Vector2(-hr * 0.34, -hr * 0.02), hr * 0.1, ink)
	ci.draw_circle(hc + Vector2(hr * 0.34, -hr * 0.02), hr * 0.1, ink)
	var w := maxf(1.5, hr * 0.1)
	if mood >= 0.55:
		ci.draw_arc(hc + Vector2(0, hr * 0.2), hr * 0.36, 0.45, PI - 0.45, 10, ink, w, true)
	elif mood < 0.35:
		ci.draw_arc(hc + Vector2(0, hr * 0.7), hr * 0.32, PI + 0.6, TAU - 0.6, 10, ink, w, true)
	else:
		ci.draw_line(hc + Vector2(-hr * 0.25, hr * 0.42), hc + Vector2(hr * 0.25, hr * 0.42), ink, w)
	if age >= 60.0:
		ci.draw_line(hc + Vector2(-hr * 0.55, -hr * 0.3), hc + Vector2(-hr * 0.15, -hr * 0.3), ink, w * 0.6)
		ci.draw_line(hc + Vector2(hr * 0.15, -hr * 0.3), hc + Vector2(hr * 0.55, -hr * 0.3), ink, w * 0.6)
