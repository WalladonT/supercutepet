class_name PetSeals
extends RefCounted

const Repo = preload("res://scripts/data/data_repository.gd")
static var RULESET_VERSION: int:
	get: return int(Repo.balance("combat_ruleset_version",2))
static var CATEGORY_WEIGHTS: Dictionary:
	get: return Repo.doc("shop").get("category_weights",{})
static var TIER_WEIGHTS: Dictionary:
	get:
		var result: Dictionary = {}
		var rows: Array = Repo.doc("shop").get("seal_tier_weights",[])
		for i in rows.size():
			result[i+1] = {}
			for key in rows[i]: result[i+1][int(key)] = rows[i][key]
		return result
const COLORS = [Color("94949e"), Color("568eb9"), Color("a077b6")]
const ROMAN = ["I", "II", "III"]
static var DATA: Dictionary:
	get: return Repo.table("seals")

static func slots(p: Dictionary) -> Array:
	return p.get("seals", ["", "", ""])

static func has(p: Dictionary, id: String) -> bool:
	return id in slots(p)

static func valid_slots(value: Variant) -> bool:
	if not value is Array or value.size() != 3: return false
	for i in 3:
		if not value[i] is String: return false
		if value[i] != "" and (not DATA.has(value[i]) or DATA[value[i]].tier != i + 1): return false
	return true

static func weighted(rng: RandomNumberGenerator, weights: Dictionary) -> Variant:
	var total: float = 0
	for weight in weights.values(): total += float(weight)
	var roll: float = rng.randf() * total
	for key in weights:
		roll -= float(weights[key])
		if roll < 0: return key
	return weights.keys().back()

static func roll(rng: RandomNumberGenerator, level: int) -> String:
	var weights: Dictionary = TIER_WEIGHTS[clampi(level,1,Repo.levels())]
	var eligible: Dictionary = {}
	for tier in weights:
		if weights[tier] > 0 and DATA.values().any(func(s: Dictionary) -> bool: return s.enabled and s.weight>0 and s.tier==tier): eligible[tier] = weights[tier]
	if eligible.is_empty(): return ""
	var tier: int = int(weighted(rng, eligible))
	var pool: Array = []
	for id in DATA:
		if DATA[id].enabled and DATA[id].weight > 0 and DATA[id].tier == tier: pool.append(id)
	# Keep old RNG consumption for equal weights (migration does not alter seeded rolls).
	var equal: bool = pool.all(func(id: String) -> bool: return DATA[id].weight == DATA[pool[0]].weight)
	if equal: return pool[rng.randi_range(0,pool.size()-1)]
	var entry_weights: Dictionary = {}
	for id in pool: entry_weights[id] = DATA[id].weight
	return str(weighted(rng,entry_weights))

static func description(p: Dictionary) -> String:
	var lines: PackedStringArray = []
	for i in 3:
		var id: String = slots(p)[i]
		lines.append("Tier %s: %s" % [ROMAN[i], "Empty" if id == "" else DATA[id].name + " — " + DATA[id].description])
	return "\n".join(lines)

static func conflicts(source: Dictionary, target: Dictionary) -> Array:
	var result: Array = []
	for i in 3:
		if slots(source)[i] != "" and slots(target)[i] != "" and slots(source)[i] != slots(target)[i]: result.append(i)
	return result

static func merged(source: Dictionary, target: Dictionary, choices: Dictionary) -> Array:
	var result: Array = slots(target).duplicate()
	for i in 3:
		if i in conflicts(source, target):
			if choices.get(i, "") not in [slots(source)[i], slots(target)[i]]: return []
			result[i] = choices[i]
		elif result[i] == "": result[i] = slots(source)[i]
	return result
