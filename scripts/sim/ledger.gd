class_name Ledger
extends RefCounted
## Trust per actor, rebuilt from a ledger of what each decision did to that actor. Entries halve in
## weight every half_life days and losses weigh loss_mult more, so trust is never absolute and turns around.


static func add(ledger: Array, actor: String, day: int, v: float, why: String) -> void:
	if absf(v) < 0.001:
		return
	ledger.append({"actor": actor, "day": day, "v": clampf(v, -1.0, 1.0), "why": why})


static func trust(ledger: Array, actor: String, day: int, cfg: Dictionary) -> float:
	var t: Dictionary = cfg["trust"]
	var hl := float(t["half_life"])
	var lm := float(t["loss_mult"])
	var sum := 0.0
	for e in ledger:
		if e["actor"] != actor:
			continue
		var age := maxf(0.0, float(day) - float(e["day"]))
		var v := float(e["v"])
		sum += v * (lm if v < 0.0 else 1.0) * pow(0.5, age / hl)
	return tanh(sum)


## hostile, cool, neutral, warm, loyal (0-4)
static func warmth(tr: float) -> int:
	if tr < -0.5:
		return 0
	if tr < -0.15:
		return 1
	if tr < 0.15:
		return 2
	if tr < 0.5:
		return 3
	return 4
