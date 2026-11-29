class_name PetRun
extends RefCounted

const Catalog = preload("res://scripts/core/catalog.gd")
const SAVE_PATH = "user://super_cute_pet_run.json"
var wins: int = 0
var hearts: int = 3
var round_number: int = 1
var gold: int = 10
var team: Array = []
var offers: Array = []
var next_id: int = 1
var phase: String = "shop"
var last_result: String = ""
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func new_run(seed_value: int = 0) -> void:
	wins = 0
	hearts = 3
	round_number = 1
	gold = 10
	team = []
	next_id = 1
	phase = "shop"
	last_result = ""
	if seed_value == 0: rng.randomize()
	else: rng.seed = seed_value
	roll_offers()
	# A first shop always contains recruitable pets.
	for i in 3: offers[i] = {"type":"pet", "id":Catalog.PETS.keys()[rng.randi_range(0, 7)]}

func roll_offers() -> void:
	offers = []
	for i in 3:
		var type: String = "pet" if rng.randf() < 0.55 else "item"
		var ids: Array = Catalog.PETS.keys() if type == "pet" else Catalog.ITEMS.keys()
		offers.append({"type":type, "id":ids[rng.randi_range(0, ids.size()-1)]})

func reroll() -> bool:
	if phase != "shop" or gold < 1: return false
	gold -= 1
	roll_offers()
	return true

func buy(index: int, selected: int) -> bool:
	if phase != "shop" or gold < 3 or index < 0 or index >= offers.size() or offers[index].is_empty(): return false
	var offer: Dictionary = offers[index]
	if offer.type == "pet":
		if team.size() >= 3: return false
		team.append(Catalog.pet(offer.id, "pet_%d" % next_id))
		next_id += 1
	else:
		if selected < 0 or selected >= team.size(): return false
		team[selected][Catalog.ITEMS[offer.id].slot] = offer.id
	gold -= 3
	offers[index] = {}
	return true

func sell(index: int) -> bool:
	if phase != "shop" or index < 0 or index >= team.size(): return false
	team.remove_at(index)
	gold += 1
	return true

func move_pet(index: int, direction: int) -> bool:
	var other: int = index + direction
	if phase != "shop" or index < 0 or index >= team.size() or other < 0 or other >= team.size(): return false
	var temp: Dictionary = team[index]
	team[index] = team[other]
	team[other] = temp
	return true

func apply_result(result: String) -> void:
	if phase != "shop" or not result in ["victory", "defeat", "draw"]: return
	last_result = result
	if result == "victory": wins += 1
	if result == "defeat": hearts -= 1
	round_number += 1
	phase = "end" if wins >= 10 or hearts <= 0 else "results"

func next_shop() -> void:
	if phase != "results": return
	phase = "shop"
	gold = 10
	roll_offers()

func save_run(path: String = SAVE_PATH) -> bool:
	var data: Dictionary = {"version":1, "wins":wins, "hearts":hearts, "round":round_number, "gold":gold, "team":team, "offers":offers, "next_id":next_id, "phase":phase, "last_result":last_result, "rng_seed":str(rng.seed), "rng_state":str(rng.state)}
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data))
	file.close()
	return DirAccess.rename_absolute(path + ".tmp", path) == OK

func load_run(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path): return false
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK: return false
	var data: Variant = parser.data
	if not valid_save(data): return false
	wins = int(data.wins)
	hearts = int(data.hearts)
	round_number = int(data.round)
	gold = int(data.gold)
	team = data.team
	offers = data.offers
	next_id = int(data.next_id)
	phase = data.phase
	last_result = data.last_result
	rng.seed = int(data.rng_seed)
	rng.state = int(data.rng_state)
	return true

static func valid_save(value: Variant) -> bool:
	if not value is Dictionary: return false
	var d: Dictionary = value
	for key in ["version", "wins", "hearts", "round", "gold", "team", "offers", "next_id", "phase", "last_result", "rng_seed", "rng_state"]:
		if not d.has(key): return false
	for key in ["version", "wins", "hearts", "round", "gold", "next_id"]:
		if not (d[key] is float or d[key] is int) or float(d[key]) != floor(float(d[key])): return false
	if d.version != 1 or d.wins < 0 or d.wins > 10 or d.hearts < 0 or d.hearts > 3 or d.gold < 0 or d.gold > 1000 or d.round < 1 or d.next_id < 1: return false
	if not d.phase in ["shop", "results", "end"] or not d.last_result in ["", "victory", "defeat", "draw"]: return false
	if not d.rng_seed is String or not d.rng_state is String: return false
	if not d.rng_seed.is_valid_int() or not d.rng_state.is_valid_int(): return false
	if not d.team is Array or d.team.size() > 3 or not d.offers is Array or d.offers.size() != 3: return false
	if (d.wins == 10 or d.hearts == 0) != (d.phase == "end"): return false
	if d.phase != "shop" and (d.team.is_empty() or d.last_result == ""): return false
	var ids: Array = []
	for p in d.team:
		if not p is Dictionary: return false
		for key in ["uid", "kind", "tool", "accessory"]:
			if not p.has(key) or not p[key] is String: return false
		if not Catalog.PETS.has(p.kind) or p.uid == "" or p.uid in ids: return false
		ids.append(p.uid)
		for slot in ["tool", "accessory"]:
			if p[slot] != "" and (not Catalog.ITEMS.has(p[slot]) or Catalog.ITEMS[p[slot]].slot != slot): return false
	for offer in d.offers:
		if not offer is Dictionary: return false
		if offer.is_empty(): continue
		if not offer.has("type") or not offer.has("id"): return false
		if offer.type == "pet":
			if not Catalog.PETS.has(offer.id): return false
		elif offer.type == "item":
			if not Catalog.ITEMS.has(offer.id): return false
		else: return false
	return true
