class_name PetRun
extends RefCounted

const Catalog = preload("res://scripts/core/catalog.gd")
const Seals = preload("res://scripts/core/seals.gd")
const Repo = preload("res://scripts/data/data_repository.gd")
const Executor = preload("res://scripts/combat/ability_executor.gd")
const Relics = preload("res://scripts/core/relics.gd")
var owned_relics: Array = []
var claimed_milestones: Array = []
var pending_relic_milestone: int = 0
var pending_relic_choices: Array = []
var shop_executor = Executor.new()
var exchange_index: int = 0
var shop_event_id: int = 0
var legacy_archive: Dictionary = {}
const SAVE_PATH = "user://super_cute_pet_run.json"
var wins: int = 0
var hearts: int = 3
var round_number: int = 1
var gold: int = 10
static var TEAM_SIZE: int:
	get: return int(Repo.balance("team_size",5))
var team: Array = [{}, {}, {}, {}, {}]
var inventory: Array = []
var message: String = ""
var upgraded_uid: String = ""
static var UPGRADE_BASE_COSTS: Dictionary:
	get:
		var out: Dictionary = {}
		var costs: Array = Repo.doc("shop").get("upgrade_base_costs",[])
		for i in costs.size(): out[i+1] = costs[i]
		return out
var shop_level: int = 1
var upgrade_available_round: int = 1
var last_upgrade_round: int = 0
var shop_frozen: bool = false
var next_offer_id: int = 1
var offers: Array = []
var next_id: int = 1
var phase: String = "shop"
var last_result: String = ""
var rng: RandomNumberGenerator = RandomNumberGenerator.new()

func new_run(seed_value: int = 0) -> void:
	shop_event_id = 0
	owned_relics = []
	claimed_milestones = []
	pending_relic_milestone = 0
	pending_relic_choices = []
	wins = 0
	hearts = int(Repo.balance("starting_hearts",3))
	round_number = 1
	gold = int(Repo.balance("starting_gold",10))
	team = []
	for i in roster_size(): team.append({})
	shop_executor = Executor.new()
	inventory = []
	legacy_archive = {}
	message = ""
	upgraded_uid = ""
	next_id = 1
	shop_level = 1
	upgrade_available_round = 1
	last_upgrade_round = 0
	shop_frozen = false
	next_offer_id = 1
	phase = "shop"
	last_result = ""
	if seed_value == 0: rng.randomize()
	else: rng.seed = seed_value
	offers = []
	roll_offers()
	shop_event("shop_enter")

func make_offer(pet_only: bool = false) -> Dictionary:
	var type: String = "pet" if pet_only else str(Seals.weighted(rng, Seals.CATEGORY_WEIGHTS))
	var id: String = Catalog.roll_pet(rng, shop_level) if type == "pet" else Seals.roll(rng, shop_level)
	var offer: Dictionary = {"type":type, "id":id, "uid":"offer_%d" % next_offer_id, "price":int(Repo.balance("pet_price",3)) if type == "pet" else int(Seals.DATA[id].price)}
	if type == "pet": offer.rarity = Catalog.PETS[id].rarity
	else: offer.tier = Seals.DATA[id].tier
	next_offer_id += 1
	return offer

func roll_offers() -> void:
	offers = []
	for i in shop_capacity(): offers.append(make_offer())

func shop_capacity() -> int:
	return int(Repo.doc("shop").offer_counts[shop_level-1])

func upgrade_cost() -> int:
	if shop_level >= Repo.levels(): return 0
	return maxi(int(Repo.doc("shop").minimum_upgrade_cost), int(UPGRADE_BASE_COSTS[shop_level]) - int(Repo.doc("shop").upgrade_discount_per_round) * maxi(0, round_number - upgrade_available_round))

func upgrade_error() -> String:
	if phase != "shop": return "Upgrade only during the shop phase."
	if shop_level >= Repo.levels(): return "Max Level reached."
	if last_upgrade_round == round_number: return "One upgrade per shop phase. Next upgrade available next round."
	if gold < upgrade_cost(): return "Need %d gold to upgrade (you have %d)." % [upgrade_cost(), gold]
	return ""

func auto_upgrade_shop() -> bool:
	if phase != "shop" or shop_level >= Repo.levels() or last_upgrade_round == round_number or upgrade_cost() != 0: return false
	return upgrade_shop()

func upgrade_shop() -> bool:
	var error: String = upgrade_error()
	if error != "": return reject(error)
	gold -= upgrade_cost()
	shop_level += 1
	upgrade_available_round = round_number
	last_upgrade_round = round_number
	while offers.size() < shop_capacity(): offers.append(make_offer())
	message = "Shop Level %d! New offer slots are open." % shop_level
	shop_event("shop_level_up")
	return true

func toggle_freeze() -> bool:
	if phase != "shop": return reject("Freeze is only available in the shop.")
	shop_frozen = not shop_frozen
	message = "Frozen: unsold offers will stay for the next shop." if shop_frozen else "Unfrozen: the next shop will refresh normally."
	return true

func reroll() -> bool:
	if phase != "shop": return reject("Reroll only during the shop phase.")
	if shop_frozen: return reject("Unfreeze the shop before rerolling.")
	var quote: Dictionary = cost_quote("reroll",int(Repo.balance("reroll_cost")))
	if gold < int(quote.amount): return reject("Reroll costs %d gold." % quote.amount)
	commit_cost(quote)
	roll_offers()
	return true

func occupied() -> Array:
	return team.slice(0,TEAM_SIZE).filter(func(p: Dictionary) -> bool: return not p.is_empty())

func has_pet(index: int) -> bool:
	return index >= 0 and index < team.size() and not team[index].is_empty()

func empty_slot() -> int:
	for i in roster_size():
		if not has_pet(i): return i
	return -1

func reject(reason: String) -> bool:
	message = reason
	return false

func merge_error(source: Dictionary, target: Dictionary) -> String:
	if source.kind != target.kind: return "Only matching pet types can merge."
	if source.get("stars", 1) >= Repo.balance("max_star_level",3) or target.get("stars", 1) >= Repo.balance("max_star_level",3): return "Three-star pets are already fully upgraded."
	if int(source.get("stars", 1)) != 1: return "Drag a one-star duplicate onto the pet you want to upgrade."
	var limit: int = int(Repo.balance("star_copy_thresholds")[int(target.stars)])
	if int(source.get("copies", 1)) + int(target.get("copies", 1)) > limit: return "Too many copies for this upgrade; neither pet was consumed."
	return ""

func merge_into(source: Dictionary, target: Dictionary, resolved_seals: Array = []) -> void:
	# All choices and purchase conditions are validated before any mutation.
	target.seals = Seals.merged(source, target, {}) if resolved_seals.is_empty() else resolved_seals
	target.copies = int(target.get("copies", 1)) + int(source.get("copies", 1))
	target.bonus_atk = int(target.get("bonus_atk", 0)) + int(source.get("bonus_atk", 0))
	target.bonus_hp = int(target.get("bonus_hp", 0)) + int(source.get("bonus_hp", 0))
	if target.copies == int(Repo.balance("star_copy_thresholds")[int(target.stars)]):
		target.stars = int(target.get("stars", 1)) + 1
		upgraded_uid = target.uid
		message = "%d STARS! Base stats are now scaled by %.2fx." % [target.stars, Repo.balance("star_multipliers")[int(target.stars)-1]]
	else: message = "Duplicate collected: " + Catalog.merge_progress(target)

func drop_error(source: int, target: int) -> String:
	if phase != "shop": return "Formation can only change in the shop."
	if not has_pet(source) or target < 0 or target >= roster_size(): return "Choose a valid team slot."
	if source == target: return "Choose another slot."
	if has_pet(target) and team[source].kind == team[target].kind:
		return merge_error(team[source], team[target])
	return ""

func drop_pet(source: int, target: int, choices: Dictionary = {}) -> bool:
	upgraded_uid = ""
	var error: String = drop_error(source, target)
	if error != "": return reject(error)
	if has_pet(target) and team[source].kind == team[target].kind:
		var resolved: Array = Seals.merged(team[source], team[target], choices)
		if resolved.is_empty(): return reject("Choose one Seal for each conflicting tier before merging.")
		var previous_stars: int = int(team[target].stars)
		merge_into(team[source], team[target], resolved)
		team[source] = {}
		shop_event("pet_merged",team[target])
		if int(team[target].stars)>previous_stars: shop_event("pet_star_up",team[target])
	else:
		var previous: Dictionary = team[target]
		team[target] = team[source]
		team[source] = previous
		message = "Formation updated. Slot 1 leads the charge."
	return true

func purchase_error(index: int, target: int = -1) -> String:
	if phase != "shop": return "Purchases are only available in the shop."
	if index < 0 or index >= offers.size() or offers[index].is_empty(): return "This offer has already been purchased."
	if gold < offer_price(index): return "Not enough gold: this offer costs %d." % offer_price(index)
	var offer: Dictionary = offers[index]
	if offer.type == "seal":
		if not has_pet(target): return "Select a pet for this permanent Seal."
		if not Seals.DATA.has(offer.id): return "Unknown Seal."
		var tier: int = int(Seals.DATA[offer.id].tier)
		if Seals.slots(team[target])[tier - 1] != "": return "Tier %s is already sealed; Seals cannot be replaced." % Seals.ROMAN[tier - 1]
		return ""
	if offer.type != "pet": return "Legacy equipment is archived, not purchasable."
	if target == -1:
		if empty_slot() != -1: return ""
		for p in owned_pets():
			if merge_error(Catalog.pet(offer.id, "preview"), p) == "": return ""
		return "Your five slots are full. Sell a pet or merge a matching duplicate."
	if target < 0 or target >= roster_size(): return "Choose a valid team slot."
	if has_pet(target): return merge_error(Catalog.pet(offer.id, "preview"), team[target])
	return ""

func buy(index: int, selected: int = -1, explicit_target: bool = false, confirmed: bool = false) -> bool:
	upgraded_uid = ""
	if explicit_target and (selected < 0 or selected >= roster_size()): return reject("Choose a valid team slot.")
	var target: int = selected
	if index >= 0 and index < offers.size() and offers[index].get("type") == "pet" and not explicit_target:
		target = empty_slot()
		if target == -1:
			for i in roster_size():
				if has_pet(i) and merge_error(Catalog.pet(offers[index].id, "preview"), team[i]) == "":
					target = i
					break
	var error: String = purchase_error(index, target)
	if error != "": return reject(error)
	var previous_stars: int = int(team[target].stars) if has_pet(target) else 0
	var offer: Dictionary = offers[index]
	var quote: Dictionary = cost_quote(offer.type,int(offer.get("price",3)))
	if offer.type == "seal" and not confirmed: return reject("Confirm the permanent Seal attachment first.")
	message = "Purchased %s." % offer.id.capitalize()
	if offer.type == "pet":
		var unit: Dictionary = Catalog.pet(offer.id, "pet_%d" % next_id)
		shop_event("pet_purchased",unit)
		if has_pet(target): merge_into(unit, team[target])
		else: team[target] = unit
		next_id += 1
	else:
		team[target].seals[int(Seals.DATA[offer.id].tier) - 1] = offer.id
	commit_cost(quote)
	offers[index] = {}
	if offer.type == "seal": shop_event("seal_equipped",team[target],{"seal_id":offer.id})
	if offer.type == "pet" and previous_stars>0:
		shop_event("pet_merged",team[target])
		if int(team[target].stars)>previous_stars: shop_event("pet_star_up",team[target])
	return true

func equip_inventory(_index: int, _target: int) -> bool:
	return reject("Legacy equipment is archived. Seals are purchased directly onto pets.")

func unequip(_target: int, _slot: String) -> bool:
	return reject("Seals are permanent and cannot be removed.")

func sell(index: int) -> bool:
	if phase != "shop" or not has_pet(index): return false
	var sold: Dictionary = team[index]
	team[index] = {}
	gold += int(Repo.balance("sell_refund",1))
	shop_event("pet_sold",sold)
	message = "Pet sold for %d gold. Its permanent Seals are consumed." % Repo.balance("sell_refund",1)
	return true

func move_pet(index: int, direction: int) -> bool:
	return drop_pet(index, index + direction)

func apply_result(result: String) -> void:
	result = progression_result(result)
	if phase != "shop" or not result in ["victory", "defeat", "draw"]: return
	last_result = result
	if result == "victory": wins += 1
	if result == "defeat": hearts -= 1
	round_number += 1
	phase = "end" if wins >= Repo.balance("required_wins",10) or hearts <= 0 else "results"
	if result == "victory" and phase != "end":
		for milestone in Repo.doc("relic_rewards").milestones:
			if int(milestone.wins) != wins or wins in claimed_milestones: continue
			if owned_relics.size() < int(Repo.doc("relic_rewards").max_owned):
				pending_relic_choices = Relics.choices(rng,owned_relics,milestone)
			if pending_relic_choices.is_empty(): claimed_milestones.append(wins)
			else: pending_relic_milestone = wins

func next_shop() -> void:
	if phase != "results" or pending_relic_milestone != 0: return
	phase = "shop"
	gold = mini(int(Repo.balance("gold_per_round",10)),int(Repo.balance("maximum_gold_capacity",10)))
	shop_executor = Executor.new()
	auto_upgrade_shop()
	if shop_frozen:
		while offers.size() < shop_capacity(): offers.append({})
		for i in offers.size():
			if offers[i].is_empty(): offers[i] = make_offer()
	else: roll_offers()
	shop_frozen = false
	shop_event("shop_enter")

func save_data() -> Dictionary:
	var data: Dictionary = {"version":7, "relic_config_version":Repo.doc("relics").config_version, "owned_relics":owned_relics, "claimed_milestones":claimed_milestones, "pending_relic_milestone":pending_relic_milestone, "pending_relic_choices":pending_relic_choices, "shop_ability_counts":shop_executor.counts, "shop_exchange_counts":shop_executor.exchange_counts, "shop_completed_events":shop_executor.completed_events, "shop_event_id":shop_event_id, "balance_version":Repo.balance("balance_version",1), "ruleset_version":Seals.RULESET_VERSION, "shop_capacity":offers.size(), "legacy_archive":legacy_archive, "shop_level":shop_level, "upgrade_available_round":upgrade_available_round, "last_upgrade_round":last_upgrade_round, "shop_frozen":shop_frozen, "next_offer_id":next_offer_id, "inventory":inventory, "wins":wins, "hearts":hearts, "round":round_number, "gold":gold, "team":team, "offers":offers, "next_id":next_id, "phase":phase, "last_result":last_result, "rng_seed":str(rng.seed), "rng_state":str(rng.state)}
	data.offers = offers.duplicate(true)
	for offer in data.offers:
		if offer.is_empty(): continue
		if not offer.has("uid"):
			offer.uid = "offer_%d" % int(data.next_offer_id)
			data.next_offer_id += 1
		offer.price = int(offer.get("price", 3))
		if offer.type == "pet": offer.rarity = Catalog.PETS[offer.id].rarity
		elif offer.type == "seal": offer.tier = Seals.DATA[offer.id].tier
	return data

func save_run(path: String = SAVE_PATH) -> bool:
	var data := save_data()
	var file: FileAccess = FileAccess.open(path + ".tmp", FileAccess.WRITE)
	if file == null: return false
	file.store_string(JSON.stringify(data))
	file.close()
	if DirAccess.rename_absolute(path + ".tmp", path) != OK: return false
	offers = data.offers
	next_offer_id = int(data.next_offer_id)
	return true

func load_run(path: String = SAVE_PATH) -> bool:
	if not FileAccess.file_exists(path): return false
	var parser: JSON = JSON.new()
	if parser.parse(FileAccess.get_file_as_string(path)) != OK: return false
	var data: Variant = parser.data
	if not valid_save(data): return false
	owned_relics = data.get("owned_relics",[]).duplicate()
	claimed_milestones = data.get("claimed_milestones",[]).duplicate()
	pending_relic_milestone = int(data.get("pending_relic_milestone",0))
	pending_relic_choices = data.get("pending_relic_choices",[]).duplicate()
	shop_executor = Executor.new()
	shop_executor.counts = data.get("shop_ability_counts",{}).duplicate()
	shop_executor.exchange_counts = data.get("shop_exchange_counts",{}).duplicate()
	shop_executor.completed_events = data.get("shop_completed_events",{}).duplicate()
	shop_event_id = int(data.get("shop_event_id",0))
	legacy_archive = data.get("legacy_archive", {}).duplicate(true)
	if int(data.version) < 5:
		# Preserve the complete original save for rollback, without mapping equipment to Seals.
		legacy_archive = {"original_save":data.duplicate(true)}
	wins = int(data.wins)
	hearts = int(data.hearts)
	round_number = int(data.round)
	exchange_index = round_number
	gold = int(data.gold)
	shop_level = int(data.get("shop_level", 1)) if int(data.version) >= 3 else 1
	upgrade_available_round = int(data.get("upgrade_available_round", round_number)) if int(data.version) >= 3 else round_number
	last_upgrade_round = int(data.get("last_upgrade_round", 0)) if int(data.version) >= 3 else 0
	shop_frozen = data.get("shop_frozen", false) if int(data.version) >= 3 else false
	next_offer_id = int(data.get("next_offer_id", 1)) if int(data.version) >= 3 else 1
	team = data.team
	while team.size() < TEAM_SIZE: team.append({})
	for p in team:
		if p.is_empty(): continue
		p.merge({"stars":1, "copies":1, "bonus_atk":0, "bonus_hp":0})
		for key in ["stars", "copies", "bonus_atk", "bonus_hp"]: p[key] = int(p[key])
		if int(data.version) < 3 and p.stars == 2: p.copies = 3
		if int(data.version) == 3:
			if p.stars == 2:
				p.copies = int(p.copies) * 3
				if p.copies == 6: p.stars = 3
			elif p.stars == 3: p.copies = 6
		p.rarity = Catalog.PETS[p.kind].rarity
		if int(data.version) < 5:
			p.seals = ["", "", ""]
			# Refund paid equipment at its original 3-gold price; archive retains IDs.
			for slot in ["tool", "accessory"]:
				if p.get(slot, "") != "": gold += 3
			p.tool = ""
			p.accessory = ""
	inventory = []
	if int(data.version) < 5: gold += data.get("inventory", []).size() * 3
	offers = data.offers
	for offer in offers:
		if offer.is_empty(): continue
		if int(data.version) < 3:
			offer.uid = "offer_%d" % next_offer_id
			next_offer_id += 1
			offer.price = 3
		else:
			offer.price = int(offer.price)
			next_offer_id = maxi(next_offer_id, int(offer.uid.trim_prefix("offer_")) + 1)
		if offer.type == "pet": offer.rarity = Catalog.PETS[offer.id].rarity
	for offer in offers:
		if offer.get("type") == "seal": offer.tier = int(offer.tier)
	next_id = int(data.next_id)
	for p in occupied():
		if p.uid.begins_with("pet_"):
			next_id = maxi(next_id, int(p.uid.trim_prefix("pet_")) + 1)
	phase = data.phase
	last_result = data.last_result
	rng.seed = int(data.rng_seed)
	rng.state = int(data.rng_state)
	if int(data.version) < 5:
		for i in offers.size():
			if offers[i].get("type", "") == "item": offers[i] = make_offer()
		while offers.size() < shop_capacity(): offers.append(make_offer())
	return true

static func valid_save(value: Variant) -> bool:
	if not value is Dictionary: return false
	var d: Dictionary = value
	for key in ["version", "wins", "hearts", "round", "gold", "team", "offers", "next_id", "phase", "last_result", "rng_seed", "rng_state"]:
		if not d.has(key): return false
	for key in ["version", "wins", "hearts", "round", "gold", "next_id"]:
		if not (d[key] is float or d[key] is int) or float(d[key]) != floor(float(d[key])): return false
	if int(d.version) not in [1, 2, 3, 4, 5, 6, 7] or d.wins < 0 or d.hearts < 0 or d.gold < 0 or d.round < 1 or d.next_id < 1: return false
	if not d.phase in ["shop", "results", "end"] or not d.last_result in ["", "victory", "defeat", "draw"]: return false
	if not d.rng_seed is String or not d.rng_state is String: return false
	if not d.rng_seed.is_valid_int() or not d.rng_state.is_valid_int(): return false
	if not d.team is Array or d.team.size() > TEAM_SIZE or not d.offers is Array or d.offers.size()>100: return false
	if d.version >= 7:
		if not d.get("owned_relics") is Array or not d.get("pending_relic_choices") is Array or not d.get("claimed_milestones") is Array or not d.get("shop_ability_counts") is Dictionary: return false
		if d.owned_relics.size() > 5 or d.pending_relic_choices.size() > 3: return false
		var relic_ids_seen: Array = []
		for id in d.owned_relics + d.pending_relic_choices:
			if not id is String or not Repo.table("relics").has(id) or id in relic_ids_seen: return false
			relic_ids_seen.append(id)
		var milestone_seen: Array = []
		for win in d.claimed_milestones:
			if not (win is int or win is float) or win != floor(win) or win < 1 or win > d.wins or win in milestone_seen: return false
			milestone_seen.append(win)
		var pending: Variant = d.get("pending_relic_milestone")
		if not (pending is int or pending is float) or pending != floor(pending) or pending < 0: return false
		if (pending == 0) != d.pending_relic_choices.is_empty(): return false
		if pending > 0 and (pending != d.wins or pending in d.claimed_milestones or d.phase != "results" or d.last_result != "victory" or d.owned_relics.size() >= 5): return false
		for name in ["shop_ability_counts","shop_exchange_counts"]:
			if not d.get(name,{}) is Dictionary: return false
			for key in d.get(name,{}):
				var count: Variant = d[name][key]
				if not (count is int or count is float) or count < 0 or count != floor(count): return false
		if not d.get("shop_completed_events",{}) is Dictionary: return false
		for value_seen in d.get("shop_completed_events",{}).values():
			if not value_seen is bool: return false
	if d.version >= 5:
		if d.get("shop_capacity") != d.offers.size() or not d.get("ruleset_version") is float and not d.get("ruleset_version") is int: return false
		if not d.get("legacy_archive", {}) is Dictionary: return false
	if (d.hearts == 0 and d.phase != "end"): return false
	if d.phase != "shop" and (d.team.all(func(p: Variant) -> bool: return p is Dictionary and p.is_empty()) or d.last_result == ""): return false
	if d.version >= 2:
		if not d.get("inventory") is Array: return false
		for item in d.inventory:
			if not item is String or not Catalog.ITEMS.has(item): return false
	if d.version >= 3:
		for key in ["shop_level", "upgrade_available_round", "last_upgrade_round", "next_offer_id"]:
			if not d.has(key) or not (d[key] is int or d[key] is float): return false
			if float(d[key]) != floor(float(d[key])): return false
		if int(d.shop_level)<1 or int(d.shop_level)>Repo.levels() or d.upgrade_available_round < 1 or d.upgrade_available_round > d.round or d.next_offer_id < 1: return false
		if d.last_upgrade_round < 0 or d.last_upgrade_round > d.round or not d.get("shop_frozen") is bool: return false
	var ids: Array = []
	for p in d.team:
		if not p is Dictionary: return false
		if p.is_empty(): continue
		if d.version >= 2:
			for key in ["stars", "copies", "bonus_atk", "bonus_hp"]:
				if not p.has(key) or not (p[key] is int or p[key] is float): return false
				if float(p[key]) != floor(float(p[key])): return false
			if d.version < 3:
				if int(p.stars) not in [1, 2] or int(p.copies) not in [1, 2, 3]: return false
				if (p.stars == 2) != (p.copies == 3): return false
			elif d.version == 3:
				if int(p.stars) not in [1, 2, 3] or int(p.copies) not in [1, 2]: return false
				if p.stars == 3 and p.copies != 1: return false
			elif d.version < 6:
				if int(p.stars) not in [1, 2, 3]: return false
				if p.stars == 1 and int(p.copies) not in [1, 2]: return false
				if p.stars == 2 and int(p.copies) not in [3, 4, 5]: return false
				if p.stars == 3 and p.copies != 6: return false
			else:
				var thresholds: Array = Repo.balance("star_copy_thresholds")
				if p.stars<1 or p.stars>thresholds.size(): return false
				var index: int = int(p.stars)-1
				if p.copies<thresholds[index] or (index+1<thresholds.size() and p.copies>=thresholds[index+1]): return false
				if index==thresholds.size()-1 and p.copies!=thresholds[index]: return false
			if p.stars > int(Repo.balance("max_star_level")): return false
			if p.bonus_atk < 0 or p.bonus_hp < 0: return false
		for key in ["uid", "kind", "tool", "accessory"]:
			if not p.has(key) or not p[key] is String: return false
		if not Catalog.PETS.has(p.kind) or p.uid == "" or p.uid in ids: return false
		if d.version >= 3 and p.get("rarity") not in Catalog.RARITY_COLORS: return false
		if d.version >= 5 and not Seals.valid_slots(p.get("seals")): return false
		ids.append(p.uid)
		for slot in ["tool", "accessory"]:
			if p[slot] != "" and (not Catalog.ITEMS.has(p[slot]) or Catalog.ITEMS[p[slot]].slot != slot): return false
	var offer_ids: Array = []
	for offer in d.offers:
		if not offer is Dictionary: return false
		if offer.is_empty(): continue
		if not offer.has("type") or not offer.has("id"): return false
		if d.version >= 3:
			if not offer.get("uid") is String or offer.uid == "" or offer.uid in offer_ids: return false
			if not (offer.get("price") is int or offer.get("price") is float) or offer.price<0 or offer.price!=floor(offer.price): return false
			offer_ids.append(offer.uid)
		if offer.type == "pet":
			if not Catalog.PETS.has(offer.id): return false
			if d.version >= 3 and offer.get("rarity") not in Catalog.RARITY_COLORS: return false
		elif offer.type == "seal" and d.version >= 5:
			if not Seals.DATA.has(offer.id) or offer.get("tier") != Seals.DATA[offer.id].tier: return false
		elif offer.type == "item" and d.version < 5:
			if not Catalog.ITEMS.has(offer.id): return false
		else: return false
	return true

func team_snapshot() -> Dictionary:
	var formation: Array = []
	for i in TEAM_SIZE:
		if not has_pet(i):
			formation.append({})
			continue
		var p: Dictionary = team[i]
		formation.append({"pet_id":p.uid, "kind":p.kind, "stars":p.stars, "copies":p.copies, "position":i, "seals":Seals.slots(p).duplicate(), "seal_tiers":[1,2,3], "bonus_atk":p.bonus_atk, "bonus_hp":p.bonus_hp})
	return {"relic_ids":owned_relics.filter(func(id: String) -> bool: return "arena" in Repo.table("relics")[id].modes), "relic_config_version":Repo.doc("relics").config_version, "combat_ruleset_version":Seals.RULESET_VERSION, "balance_version":Repo.balance("balance_version"), "formation":formation}

func living(side: int) -> Array:
	return occupied() if side == 0 else []

func behind(p: Dictionary) -> Dictionary:
	var friends: Array = occupied()
	var index: int = friends.find(p)
	return friends[index+1] if index>=0 and index+1<friends.size() else {}

func shop_event(trigger: String, subject: Dictionary = {}, context: Dictionary = {}) -> void:
	exchange_index = round_number
	shop_event_id += 1
	if not context.has("event_id"): context.event_id = str(shop_event_id)
	context.phase = "shop"
	context.round = round_number
	context.subject = subject
	context.target = subject
	if subject.is_empty():
		for p in occupied(): shop_executor.dispatch(self,trigger,p,context)
	else: shop_executor.dispatch(self,trigger,subject,context)

func leave_shop() -> void:
	if phase == "shop": shop_event("shop_leave")

func relic_ids(_side: int = 0) -> Array:
	return owned_relics

func choose_relic(id: String) -> bool:
	if phase != "results" or pending_relic_milestone == 0 or id not in pending_relic_choices or id in owned_relics or owned_relics.size() >= 5: return false
	owned_relics.append(id)
	claimed_milestones.append(pending_relic_milestone)
	pending_relic_milestone = 0
	pending_relic_choices = []
	return true

func claim_relic(id: String, path: String = SAVE_PATH) -> bool:
	# Commit the reward checkpoint before the UI can advance to the next shop.
	var previous_owned: Array = owned_relics.duplicate()
	var previous_claimed: Array = claimed_milestones.duplicate()
	var previous_pending: int = pending_relic_milestone
	var previous_choices: Array = pending_relic_choices.duplicate()
	if not choose_relic(id): return false
	if save_run(path): return true
	owned_relics = previous_owned
	claimed_milestones = previous_claimed
	pending_relic_milestone = previous_pending
	pending_relic_choices = previous_choices
	return reject("Could not save your Relic. Your choices are unchanged. Please try again.")

func cost_quote(category: String, base: int) -> Dictionary:
	# Quote against a copy: previews, failed transactions and cancelled dialogs never consume discounts.
	var preview = Executor.new()
	preview.counts = shop_executor.counts.duplicate(true)
	preview.exchange_counts = shop_executor.exchange_counts.duplicate(true)
	var ctx: Dictionary = {"category":category,"amount":base}
	preview.dispatch(self,"quote_cost",{"uid":"shop","side":0},ctx)
	return {"amount":maxi(0,int(ctx.amount)),"counts":preview.counts,"exchange_counts":preview.exchange_counts,"discounts":ctx.get("discounts",[])}

func commit_cost(quote: Dictionary) -> void:
	gold -= int(quote.amount)
	# A purchased pet may have fired other abilities since the quote. Commit only cost-hook counters.
	for counter in ["counts","exchange_counts"]:
		for key in quote[counter]:
			var ability_id: String = str(key).get_slice(":relic:",1).get_slice(":",0)
			if str(key).contains(":relic:") and Repo.table("abilities").has(ability_id) and Repo.table("abilities")[ability_id].trigger == "quote_cost":
				shop_executor.get(counter)[key] = quote[counter][key]

func offer_price(index: int) -> int:
	if index < 0 or index >= offers.size() or offers[index].is_empty(): return 0
	return int(cost_quote(offers[index].type,int(offers[index].get("price",3))).amount)

func price_description(category: String, base: int) -> String:
	var quote: Dictionary = cost_quote(category,base)
	var text: String = "Price: %d gold" % quote.amount
	if not quote.discounts.is_empty(): text += " (base %d)\n" % base + "; ".join(quote.discounts)
	return text

func roster_size() -> int:
	return TEAM_SIZE

func owned_pets() -> Array:
	return team.filter(func(p: Dictionary) -> bool: return not p.is_empty())

static func progression_result(result: String) -> String:
	return "victory" if result == "draw" and Repo.balance("draw_counts_as_win", true) else result
