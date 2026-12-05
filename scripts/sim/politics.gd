class_name Politics
extends RefCounted
## Voters as blocs (income x district at Level 1; education is a data column left empty). Each bloc's
## sentiment moves toward a target built from prices, jobs, services, its own sectors' jobs, a lean
## penalty and the newspaper's tone. Approval is the turnout-weighted mean. The true state is hidden
## from the player: the briefing shows only the rounded approval.

const K_PRICE := 3.0
const K_JOBS := 2.5
const K_SERVICE := 1.2
const K_OWN := 0.6


static func init_state(d: SimData) -> Dictionary:
	var b := {}
	for bl in d.blocs:
		b[bl["id"]] = {"sentiment": 0.0, "lean": float(bl["lean"])}
	return b


static func bloc_target(bl: Dictionary, lean: float, ind: Dictionary, d: SimData, tone: float, cfg: Dictionary) -> float:
	var base: Dictionary = d.baseline
	var w: Dictionary = bl["weights"]
	var d_price := float(ind["price_index"]) - 1.0
	var d_emp := float(ind["employment"]) - float(base["employment"])
	var d_serv := float(ind["service"]) - 1.0
	var d_own := 0.0
	for sid in bl["sectors"]:
		var j0 := float(base["sectors"][sid]["jobs"])
		if j0 > 0.0:
			d_own += float(bl["sectors"][sid]) * (float(ind["sectors"][sid]["jobs"]) / j0 - 1.0)
	var t := float(bl.get("base", 0.0))
	t += -float(w["prices"]) * d_price * K_PRICE
	t += float(w["jobs"]) * d_emp * K_JOBS
	t += float(w["services"]) * d_serv * K_SERVICE
	t += d_own * K_OWN
	t += -float(cfg["lean_penalty"]) * absf(lean)
	t += tone * float(bl["media"])
	return clampf(t, -1.0, 1.0)


## One day: blocs move toward their targets. rng gives the daily lean noise. Returns approval (0-100).
static func tick(blocs: Dictionary, d: SimData, ind: Dictionary, tone: float, rng: RandomNumberGenerator) -> float:
	var cfg := d.config
	var rate := float(cfg["sentiment_rate"])
	for bl in d.blocs:
		var st: Dictionary = blocs[bl["id"]]
		var lean := float(bl["lean"]) + rng.randfn(0.0, float(cfg["lean_noise"]))
		st["lean"] = lean
		var target := bloc_target(bl, lean, ind, d, tone, cfg)
		st["target"] = target
		st["sentiment"] = clampf(float(st["sentiment"]) + rate * (target - float(st["sentiment"])), -1.0, 1.0)
	return approval(blocs, d)


static func approval(blocs: Dictionary, d: SimData) -> float:
	var num := 0.0
	var den := 0.0
	var swing := float(d.config["turnout_swing"])
	for bl in d.blocs:
		var s := float(blocs[bl["id"]]["sentiment"])
		var w := float(bl["size"]) * (float(bl["turnout"]) + swing * absf(s))
		num += w * (s + 1.0) / 2.0
		den += w
	return 100.0 * num / den if den > 0.0 else 50.0


## Level 1 stand-in: true approval plus normal noise must reach the threshold.
static func election(approval_: float, d: SimData, rng: RandomNumberGenerator) -> Dictionary:
	var v := approval_ + rng.randfn(0.0, float(d.config["election_noise"]))
	return {"vote": v, "won": v >= float(d.config["win_threshold"])}
