extends RefCounted
const Repo = preload("res://scripts/data/data_repository.gd")

static func choices(rng: RandomNumberGenerator, owned: Array, milestone: Dictionary) -> Array:
	var pool: Array = Repo.table("relics").values().filter(func(r: Dictionary) -> bool: return r.enabled and r.weight > 0 and "roguelike" in r.modes and r.id not in owned)
	var result: Array = []
	var count: int = mini(int(Repo.doc("relic_rewards").choice_count),pool.size())
	for i in count:
		var weights: Dictionary = {}
		for r in pool: weights[str(r.tier)] = float(milestone.tier_weights.get(str(r.tier),0))
		var total: float = 0
		for w in weights.values(): total += float(w)
		if total <= 0:
			for tier in weights: weights[tier] = 1.0
		var tier: String = weighted(rng,weights)
		var candidates: Dictionary = {}
		for r in pool:
			if str(r.tier) == tier: candidates[r.id] = r.weight
		var id: String = weighted(rng,candidates)
		result.append(id)
		pool = pool.filter(func(r: Dictionary) -> bool: return r.id != id)
	var guarantee: int = int(milestone.guaranteed_tier)
	if guarantee > 0 and not result.is_empty() and not result.any(func(id: String) -> bool: return Repo.table("relics")[id].tier == guarantee):
		var guaranteed_pool: Dictionary = {}
		for r in pool:
			if r.tier == guarantee: guaranteed_pool[r.id] = r.weight
		if not guaranteed_pool.is_empty(): result[rng.randi_range(0,result.size()-1)] = weighted(rng,guaranteed_pool)
	return result

static func weighted(rng: RandomNumberGenerator, weights: Dictionary) -> String:
	var total: float = 0
	for value in weights.values(): total += float(value)
	var roll: float = rng.randf()*total
	for key in weights:
		roll -= float(weights[key])
		if roll < 0: return str(key)
	return str(weights.keys().back())
