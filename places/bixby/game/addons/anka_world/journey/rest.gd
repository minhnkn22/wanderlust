extends RefCounted
## A quote for recovery against a caller's inventory. No second clock or wallet.

static func stamina_rate(energy: float, curve: Array) -> float:
	for row: Array in curve:
		if energy < row[0]: return float(row[1])
	return 1.0


## Empty on refusal. On success only the bag changes here. The caller applies
## the returned energy, health gain and elapsed game hours once.
static func apply(rule: Dictionary, energy: float, bag: Dictionary, rng: RandomNumberGenerator,
		facts: Array = [], protected: Array = []) -> Dictionary:
	if rule.is_empty() or (rule.has("requires") and rule.requires not in facts): return {}
	var cost: Dictionary = rule.get("cost", {})
	for id: String in cost:
		if cost[id] < 0 or cost[id] > bag.get(id, 0): return {}
	for id: String in cost:
		bag[id] = int(bag.get(id, 0)) - int(cost[id])

	var lost := {}
	if rule.has("levy"):
		var levy: Dictionary = rule.levy
		var id: String = levy.item
		var have := int(bag.get(id, 0))
		var amount := mini(have, ceili(have * float(levy.fraction)))
		amount = mini(amount, int(levy.get("limit", have)))
		if id not in protected and amount > 0:
			lost[id] = amount
			bag[id] -= amount

	var pool: Array[String] = []
	for id: String in rule.get("loot", []):
		if id not in protected and not lost.has(id) and bag.get(id, 0) > 0 and id not in pool:
			pool.append(id)
	for i in mini(pool.size(), int(rule.get("draws", 0))):
		var id: String = pool.pop_at(rng.randi_range(0, pool.size() - 1))
		var amount := mini(int(bag[id]), maxi(1, int(rule.get("quantity", 1))))
		lost[id] = amount
		bag[id] -= amount

	var gain := maxf(0, float(rule.get("energy", 0)))
	var cap := float(rule.get("cap", 100))
	return {"energy": maxf(energy, minf(cap, energy + gain)), "health": float(rule.get("health", 0)),
		"hours": float(rule.get("hours", 0)), "lost": lost}
