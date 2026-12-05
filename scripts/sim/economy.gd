class_name Economy
extends RefCounted
## Three sectors, one profit-maximising firm each. Inverse demand p = a - b q, cost F + c1 q + c2 q^2.
## Tax t raises and subsidy s lowers the marginal cost by t c1 / s c1. Demand scales with the town's
## wage bill: a = a0 x shock x (0.8 + 0.2 x wage bill / baseline wage bill), so jobs feed demand.
## Firms move approach_rate of the way to their optimum each day. Plain logic, no engine objects.


## Profit-maximising output for one sector under the given levers and demand intercept.
static func target_q(s: Dictionary, a: float, levers: Dictionary, floor_q := 0.0) -> float:
	var id: String = s["id"]
	var t: float = levers["tax"][id]
	var sub: float = levers["subsidy"].get(id, 0.0)
	var mc := float(s["c1"]) * (1.0 + t - sub)
	var q := maxf(0.0, (a - mc) / (2.0 * float(s["b"]) + 2.0 * float(s["c2"])))
	if float(s["cap"]) > 0.0:
		q = minf(q, float(s["cap"]) * float(levers["permit"]))
	return maxf(q, floor_q)


static func sector_values(s: Dictionary, a: float, q: float, levers: Dictionary) -> Dictionary:
	var id: String = s["id"]
	var t: float = levers["tax"][id]
	var sub: float = levers["subsidy"].get(id, 0.0)
	var c1 := float(s["c1"])
	var p := maxf(0.0, a - float(s["b"]) * q)
	var profit := p * q - (float(s["F"]) + c1 * q + float(s["c2"]) * q * q) - t * c1 * q + sub * c1 * q
	return {"q": q, "p": p, "profit": profit, "jobs": float(s["jobs_per_unit"]) * q, "tax": t * c1 * q, "subsidy": sub * c1 * q}


## Indicators at default levers with no shocks: the reference every "change" is measured against.
static func baseline(d: SimData) -> Dictionary:
	var lv := d.default_levers()
	var out := {"sectors": {}}
	var jobs := 0.0
	var tax := 0.0
	var pi := 0.0
	for s in d.sectors:
		var q := target_q(s, float(s["a"]), lv)
		var v := sector_values(s, float(s["a"]), q, lv)
		out["sectors"][s["id"]] = v
		jobs += v["jobs"]
		tax += v["tax"]
	var lab := float(d.config["labour_force"])
	out["jobs"] = jobs
	out["employment"] = minf(1.0, jobs / lab)
	out["wage_bill"] = jobs * float(d.config["wage"])
	out["tax"] = tax
	out["price_index"] = 1.0
	out["service"] = 1.0
	out["budget_delta"] = tax - float(d.config["service_baseline"]) - float(d.config["fixed_costs"])
	return out


static func init_state(d: SimData) -> Dictionary:
	var sec := {}
	for s in d.sectors:
		sec[s["id"]] = {"q": float(d.baseline["sectors"][s["id"]]["q"]), "shock": 1.0}
	return {"sectors": sec, "wage_bill": float(d.baseline["wage_bill"]), "service_s": 1.0,
		"budget": float(d.config["start_budget"])}


## One day forward. Mutates econ (a state["econ"] dict), returns the day's indicators.
## noise: sector id -> demand multiplier for today (1.0 in previews). floors: sector id -> pledged output floor.
static func tick(econ: Dictionary, d: SimData, levers: Dictionary, floors: Dictionary, noise: Dictionary) -> Dictionary:
	var cfg := d.config
	var wb0 := float(d.baseline["wage_bill"])
	var scale := 0.8 + 0.2 * float(econ["wage_bill"]) / wb0
	var ind := {"sectors": {}}
	var jobs := 0.0
	var tax := 0.0
	var subsidy := 0.0
	var pi := 0.0
	var rate := float(cfg["approach_rate"])
	for s in d.sectors:
		var id: String = s["id"]
		var st: Dictionary = econ["sectors"][id]
		var a := float(s["a"]) * float(st["shock"]) * scale * float(noise.get(id, 1.0))
		var qt := target_q(s, a, levers, float(floors.get(id, 0.0)))
		var q := float(st["q"]) + rate * (qt - float(st["q"]))
		st["q"] = q
		var v := sector_values(s, a, q, levers)
		ind["sectors"][id] = v
		jobs += v["jobs"]
		tax += v["tax"]
		subsidy += v["subsidy"]
		var p0 := float(d.baseline["sectors"][id]["p"])
		pi += v["p"] / p0 if p0 > 0.0 else 1.0
	var lab := float(cfg["labour_force"])
	jobs = minf(jobs, lab)
	econ["wage_bill"] = jobs * float(cfg["wage"])
	# services: reliability follows spending over need, smoothed
	var need := float(cfg["service_baseline"])
	var spend := need * float(levers["service"])
	var s_raw := clampf(spend / need, 0.0, 1.2)
	econ["service_s"] = float(econ["service_s"]) + (s_raw - float(econ["service_s"])) / float(cfg["service_smoothing_days"])
	var delta := tax - spend - float(cfg["fixed_costs"]) - subsidy
	econ["budget"] = float(econ["budget"]) + delta
	ind["jobs"] = jobs
	ind["employment"] = jobs / lab
	ind["wage_bill"] = econ["wage_bill"]
	ind["tax"] = tax
	ind["subsidy_cost"] = subsidy
	ind["service_spend"] = spend
	ind["service"] = econ["service_s"]
	ind["budget"] = econ["budget"]
	ind["budget_delta"] = delta
	ind["price_index"] = pi / d.sectors.size()
	return ind


## Run a copy days forward with the given levers and floors, without noise or commitment.
## The meeting evaluator and the notes window both use this, so the player and the actors see the same numbers.
static func preview(econ: Dictionary, d: SimData, levers: Dictionary, floors: Dictionary, days: int) -> Dictionary:
	var e := econ.duplicate(true)
	var ind := {}
	for i in maxi(1, days):
		ind = tick(e, d, levers, floors, {})
	return ind
