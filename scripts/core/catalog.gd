class_name PetCatalog
extends RefCounted

const Seals = preload("res://scripts/core/seals.gd")

const Repo = preload("res://scripts/data/data_repository.gd")
static var PETS: Dictionary:
	get: return Repo.table("pets")
const ITEMS = {
	"sword": {"name":"Tiny Sword", "slot":"tool", "icon":"SW", "description":"+2 ATK while equipped."},
	"wand": {"name":"Magic Wand", "slot":"tool", "icon":"MW", "description":"First attack: +2 damage."},
	"spoon": {"name":"Wooden Spoon", "slot":"tool", "icon":"SP", "description":"After attack: heal friend behind for 1."},
	"glove": {"name":"Boxing Glove", "slot":"tool", "icon":"BG", "description":"Every second attack: +2 damage."},
	"shield": {"name":"Tiny Shield", "slot":"accessory", "icon":"SH", "description":"Block 2 damage from the first hit."},
	"bell": {"name":"Lucky Bell", "slot":"accessory", "icon":"LB", "description":"Start: gain 1 ATK / 1 HP."},
	"vest": {"name":"Spiky Vest", "slot":"accessory", "icon":"SV", "description":"Hurt and survive: retaliate for 1 damage."},
	"hat": {"name":"Chef Hat", "slot":"accessory", "icon":"CH", "description":"When actually healed: gain 1 ATK."}
}

static func pet(kind: String, uid: String, tool: String = "", accessory: String = "") -> Dictionary:
	return {"kind":kind, "uid":uid, "tool":tool, "accessory":accessory, "stars":1, "copies":1, "permanent_atk":int(PETS[kind].atk), "permanent_hp":int(PETS[kind].hp), "bonus_atk":0, "bonus_hp":0, "rarity":PETS[kind].rarity, "seals":["", "", ""]}

static func attack(p: Dictionary) -> int:
	return int(p.get("permanent_atk",PETS[p.kind].atk)) + int(p.get("bonus_atk", 0))

static func health(p: Dictionary) -> int:
	return int(p.get("permanent_hp",PETS[p.kind].hp)) + int(p.get("bonus_hp", 0))

static func scaled_base(p: Dictionary, stat: String) -> int:
	return ceili(float(PETS[p.kind][stat]) * float(Repo.balance("star_multipliers")[int(p.get("stars",1))-1]))

static var RARITY_WEIGHTS: Dictionary:
	get:
		var result: Dictionary = {}
		var rows: Array = Repo.doc("shop").get("rarity_weights",[])
		for i in rows.size(): result[i+1] = rows[i]
		return result
const RARITY_COLORS = {"Common":Color("69bd79"), "Rare":Color("83cef2"), "Epic":Color("ad79d6"), "Legendary":Color("f5a04a"), "Mythical":Color("ed626c")}

static func eligible_pets(level: int, rarity: String = "", roster: Dictionary = {}) -> Array:
	if roster.is_empty(): roster = PETS
	var eligible: Array = []
	for kind in roster:
		var entry: Dictionary = roster[kind]
		if entry.get("enabled",true) and entry.min_shop_level <= level and entry.weight > 0 and (rarity == "" or entry.rarity == rarity): eligible.append(kind)
	return eligible

static func roll_pet(rng: RandomNumberGenerator, level: int, roster: Dictionary = {}) -> String:
	if roster.is_empty(): roster = PETS
	# Normalize category weights over eligible nonempty pools, then pet appearance weights.
	var pools: Dictionary = {}
	var category_total: float = 0.0
	var weights: Dictionary = RARITY_WEIGHTS[clampi(level, 1, Repo.levels())]
	for rarity in weights:
		var candidates: Array = eligible_pets(level, rarity, roster)
		if weights[rarity] > 0 and not candidates.is_empty():
			pools[rarity] = candidates
			category_total += weights[rarity]
	if pools.is_empty(): return ""
	var roll: float = rng.randf() * category_total
	var chosen: Array = []
	for rarity in pools:
		chosen = pools[rarity]
		roll -= weights[rarity]
		if roll < 0: break
	var total: float = 0.0
	for kind in chosen: total += roster[kind].weight
	roll = rng.randf() * total
	for kind in chosen:
		roll -= roster[kind].weight
		if roll < 0: return kind
	return chosen.back()

static func merge_progress(p: Dictionary) -> String:
	var copies: int = int(p.get("copies",1))
	return "%d completed stars • %d/%d progress • %d equivalent copies" % [star_level(copies),(copies-1)%int(Repo.balance("chaos").copies_per_star),int(Repo.balance("chaos").copies_per_star),copies]

static func star_level(copies: int) -> int:
	return 1 + int((copies-1)/int(Repo.balance("chaos").copies_per_star))

static func permanent_copy(p: Dictionary) -> Dictionary:
	var clean := pet(p.kind,str(p.uid))
	for key in ["copies","stars","permanent_atk","permanent_hp","bonus_atk","bonus_hp","seals","modifiers","marketplace_origin"]:
		if p.has(key): clean[key] = p[key].duplicate(true) if p[key] is Array or p[key] is Dictionary else p[key]
	clean.stars = star_level(int(clean.copies))
	return clean

static func item_text(id: String) -> String:
	return "Empty" if id == "" else "[%s] %s" % [ITEMS[id].icon, ITEMS[id].name]

# Front-to-back entries: kind, tool, accessory, optional stars. Stats use the same rules as player pets.
static var GHOSTS: Array:
	get: return Repo.doc("ghosts").get("items",[])

static func ghost(wins: int, round_number: int, shop_level: int = 3) -> Dictionary:
	var tier: int = mini(wins, GHOSTS.size() - 1)
	if wins >= 5:
		tier = 4 + round_number % 2
	var preset: Dictionary = GHOSTS[tier]
	var team: Array = []
	for i in mini(preset.team.size(), int(Repo.balance("team_size",5))):
		var entry: Array = preset.team[i]
		var kind: String = entry[0]
		if PETS[kind].min_shop_level > shop_level or not PETS[kind].enabled:
			var available: Array = eligible_pets(shop_level)
			kind = available[(tier + i) % available.size()]
		var unit: Dictionary = pet(kind, "enemy_%d" % i)
		# Explicit authored Seal loadouts; legacy equipment is never converted.
		if tier >= 2: unit.seals[0] = Repo.doc("ghosts").seal_loadouts[0][i % Repo.doc("ghosts").seal_loadouts[0].size()]
		if tier >= 3 and shop_level >= 2: unit.seals[1] = Repo.doc("ghosts").seal_loadouts[1][i % Repo.doc("ghosts").seal_loadouts[1].size()]
		if tier >= 4 and shop_level >= 3: unit.seals[2] = Repo.doc("ghosts").seal_loadouts[2][i % Repo.doc("ghosts").seal_loadouts[2].size()]
		if entry.size() > 3 and entry[3] == 2 and Repo.balance("max_star_level",3) >= 2:
			unit.stars = 2
			unit.copies = Repo.balance("star_copy_thresholds")[1]
		if wins >= 8 and i == 0 and Repo.balance("max_star_level",3) >= 3:
			unit.stars = 3
			unit.copies = 5
		unit.permanent_atk = ceili(PETS[kind].atk * pow(1.5,int(unit.stars)-1))
		unit.permanent_hp = ceili(PETS[kind].hp * pow(1.5,int(unit.stars)-1))
		team.append(unit)
	return {"name":preset.name, "team":team, "relics":preset.get("relics",[]).duplicate(), "shop_level":shop_level}
