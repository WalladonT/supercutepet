extends RefCounted
const Triggers = preload("res://scripts/combat/trigger_registry.gd")
const Scaling = preload("res://scripts/combat/ability_scaling.gd")
const EFFECTS = ["modify_stat","deal_damage","retaliate","heal","reduce_damage","prevent_lethal","revive","increase_healing","intercept","extra_attack","grant_gold","modify_cost","repeat_innate","random_team_boon","boon_heal"]
const CONDITIONS = ["first_hit","alive","attack_damage","attacker_enemy","positive_damage","is_killer","target_behind","lethal_damage","hp_below","hp_above","has_seal_tier","has_seal","has_pet","friend_behind","target_alive","target_damaged","first_trigger","surviving_allies","min_stars","same_species","species_count","full_seals","positive_healing","team_boon"]

static func schema(value: Variant, spec: Dictionary, path: String, errors: Array) -> void:
	if spec.has("type"):
		var types: Array = spec.type if spec.type is Array else [spec.type]
		var matched: bool = false
		for t in types:
			match t:
				"object": matched = matched or value is Dictionary
				"array": matched = matched or value is Array
				"string": matched = matched or value is String
				"boolean": matched = matched or value is bool
				"null": matched = matched or value == null
				"number": matched = matched or ((value is int or value is float) and is_finite(float(value)))
				"integer": matched = matched or ((value is int or value is float) and is_finite(float(value)) and float(value) == floor(float(value)))
		if not matched:
			errors.append(path + ": expected " + str(types))
			return
	if spec.has("enum") and value not in spec.enum: errors.append(path + ": invalid choice " + str(value))
	if spec.has("const") and value != spec.const: errors.append(path + ": unsupported schema version/value")
	if value is int or value is float:
		if value < spec.get("minimum", -INF) or value > spec.get("maximum", INF): errors.append(path + ": out of range")
	if value is String:
		if value.length() < spec.get("minLength", 0) or value.length() > spec.get("maxLength", 10000): errors.append(path + ": invalid length")
		if spec.has("pattern"):
			var regex := RegEx.new()
			regex.compile(spec.pattern)
			if regex.search(value) == null: errors.append(path + ": invalid format")
	if value is Array:
		if value.size() < spec.get("minItems", 0) or value.size() > spec.get("maxItems", 10000): errors.append(path + ": invalid array size")
		for i in value.size():
			var item_spec: Dictionary = spec.get("prefixItems",[])[i] if i < spec.get("prefixItems",[]).size() else spec.get("items", {})
			schema(value[i], item_spec, path + "[%d]" % i, errors)
	if value is Dictionary:
		for key in spec.get("required", []):
			if not value.has(key): errors.append(path + "." + key + ": required")
		for key in value:
			if spec.get("additionalProperties", true) is bool and spec.get("additionalProperties", true) == false and not spec.get("properties", {}).has(key): errors.append(path + "." + str(key) + ": unknown field")
			var extra: Dictionary = spec.additionalProperties if spec.get("additionalProperties") is Dictionary else {}
			schema(value[key], spec.get("properties", {}).get(key, extra), path + "." + str(key), errors)

static func index(items: Array) -> Dictionary:
	var out: Dictionary = {}
	for item in items: out[item.id] = item
	return out

static func validate(bundle: Dictionary, check_assets: bool = true) -> Dictionary:
	var errors: Array = []
	var warnings: Array = []
	for name in ["pets","seals","relics","relic_rewards","abilities","balance","shop","ghosts","triggers","effects"]:
		if not bundle.get(name) is Dictionary:
			errors.append(name + ": missing document")
			continue
		if bundle[name].get("schema_version") != 1: errors.append(name + ".schema_version: expected 1")
	for pair in [["relics","relic"],["relic_rewards","relic_rewards"],["pets","pet"],["seals","seal"],["abilities","ability"],["balance","balance"],["shop","shop"],["ghosts","ghosts"],["triggers","triggers"],["effects","effects"]]:
		if not bundle.get(pair[0]) is Dictionary: continue
		var doc: Dictionary = bundle[pair[0]]
		var spec: Variant = JSON.parse_string(FileAccess.get_file_as_string("res://data/schemas/%s.schema.json" % pair[1]))
		if not spec is Dictionary:
			errors.append("Missing schema " + pair[1])
			continue
		if pair[0] in ["relic_rewards","balance","shop","ghosts","triggers","effects"]: schema(doc,spec,pair[0],errors)
		elif not doc.get("items") is Array: errors.append(pair[0]+".items: expected array")
		else:
			var ids: Array = []
			for i in doc.items.size():
				schema(doc.items[i],spec,"%s[%d]" % [pair[0],i],errors)
				if doc.items[i] is Dictionary:
					var id: String = str(doc.items[i].get("id",""))
					if id in ids: errors.append(pair[0]+"."+id+": duplicate ID")
					ids.append(id)
	if not errors.is_empty(): return {"errors":errors,"warnings":warnings}
	schema(bundle.relics,{"type":"object","required":["schema_version","config_version","items"],"properties":{"schema_version":{"const":1},"config_version":{"type":"integer","minimum":1},"items":{"type":"array"}},"additionalProperties":false},"relics",errors)
	var pets: Dictionary = index(bundle.pets.items)
	var class_ids: Array=[]
	for definition in bundle.balance.get("pet_classes",[]):
		if definition.id in class_ids: errors.append("Duplicate pet class: "+definition.id)
		class_ids.append(definition.id)
		var counts: Array=[]
		for bonus in definition.bonuses:
			if bonus.count in counts: errors.append("Duplicate class threshold: "+definition.id)
			counts.append(bonus.count)
	for pet in pets.values():
		var assigned: Array=[]
		for id in pet.get("classes",[]):
			if id in assigned: errors.append("Duplicate pet class assignment: "+str(id))
			assigned.append(id)
			if id not in class_ids: errors.append("Unknown pet class: "+str(id))

	var seals: Dictionary = index(bundle.seals.items)
	var abilities: Dictionary = index(bundle.abilities.items)
	var triggers: Dictionary = index(bundle.triggers.items)
	var effects: Dictionary = index(bundle.effects.items)
	var conditions: Dictionary = index(bundle.effects.conditions)
	for id in triggers:
		if id not in Triggers.IDS: errors.append("triggers."+id+": no implemented dispatch site")
	for id in effects:
		if id not in EFFECTS: errors.append("effects."+id+": no registered implementation")
	for id in conditions:
		if id not in CONDITIONS: errors.append("conditions."+id+": unsupported")
	for category in ["pets","seals","relics"]:
		for item in bundle[category].items:
			for ref in item.abilities:
				if not abilities.has(ref): errors.append(category+"."+item.id+".abilities: missing " + ref)
			var asset: String = item.sprite if category == "pets" else item.icon_path
			if ".." in asset or not asset.begins_with("res://assets/") or (check_assets and not FileAccess.file_exists(asset)): errors.append(category+"."+item.id+": missing/invalid asset " + asset)
	for a in bundle.abilities.items:
		if not triggers.has(a.trigger) or a.trigger not in Triggers.IDS:
			errors.append("abilities."+a.id+".trigger: unsupported")
			continue
		for c in a.conditions:
			if not conditions.has(c.type): errors.append("abilities."+a.id+".conditions: unsupported " + c.type)
			else: schema(c.parameters,{"type":"object","properties":conditions[c.type].parameters,"required":conditions[c.type].parameters.keys(),"additionalProperties":false},"abilities."+a.id+".conditions."+c.type,errors)
			if c.type == "has_seal" and not seals.has(c.parameters.get("id")): errors.append(a.id+": unknown condition Seal")
			if c.type == "has_pet" and not pets.has(c.parameters.get("id")): errors.append(a.id+": unknown condition pet")
		for e in a.effects:
			if not effects.has(e.type) or e.type not in EFFECTS:
				errors.append("abilities."+a.id+".effects: unsupported " + e.type)
				continue
			var definition: Dictionary = effects[e.type]
			if e.type not in triggers[a.trigger].effects: errors.append(a.id+": effect " + e.type + " incompatible with trigger " + a.trigger)
			if e.get("target_class", "") != "" and (e.target_class not in class_ids or e.type not in ["modify_stat","heal","deal_damage","retaliate"]): errors.append(a.id+": invalid class filter")
			if e.target not in definition.targets: errors.append(a.id+": invalid target " + e.target)
			if triggers[a.trigger].phase not in definition.phases: errors.append(a.id+": effect unsupported in phase")
			if triggers[a.trigger].phase == "shop" and e.target not in ["self","ally_behind","ally_front","all_allies","event_target"]: errors.append(a.id+": target unavailable in shop")
			schema(e.parameters,{"type":"object","properties":definition.parameters,"required":definition.parameters.keys(),"additionalProperties":false},"abilities."+a.id+".effects."+e.type,errors)
			for field in e.get("scaling",{}):
				var path: String = "abilities." + a.id + ".effects." + e.type + ".scaling." + field
				var parameter: Dictionary = definition.parameters.get(field,{})
				var rule: Dictionary = e.scaling[field]
				if parameter.get("type","") not in ["integer","number"]:
					errors.append(path + ": only registered numerical parameters can scale")
					continue
				if rule.mode == "custom" and not rule.has("values"):
					errors.append(path + ": custom mode requires values for stars 1, 2 and 3")
					continue
				if rule.mode != "custom" and rule.has("values"):
					errors.append(path + ": values are only valid for custom mode")
					continue
				if not e.parameters.get(field) is int and not e.parameters.get(field) is float: continue
				for star in [1,2,3]:
					# Check custom integer values and percentage bounds after scaling, too.
					var single: Dictionary = e.duplicate(true)
					single.scaling = {field:rule}
					var resolved: Dictionary = Scaling.resolve(single,star)
					schema(resolved.parameters[field],parameter,path + ".star_%d" % star,errors)
			if e.type == "modify_stat" and e.parameters.get("duration") != ("battle" if triggers[a.trigger].phase == "battle" else "permanent"): errors.append(a.id+": stat duration must match phase")
			if e.type in ["extra_attack","revive","intercept","prevent_lethal"] and a.limits.times_per_battle == null: errors.append(a.id+": this effect needs a bounded per-battle limit")
	var eligible_relics: Array = bundle.relics.items.filter(func(r: Dictionary) -> bool: return r.enabled and r.weight>0 and "roguelike" in r.modes)
	if eligible_relics.size() < bundle.relic_rewards.choice_count: warnings.append("relic_rewards: fewer eligible Relics than choice_count; rewards safely offer fewer choices")
	var seen_milestones: Array = []
	for milestone in bundle.relic_rewards.milestones:
		if milestone.wins in seen_milestones: errors.append("relic_rewards: duplicate milestone")
		seen_milestones.append(milestone.wins)
		var total: float = 0
		for weight in milestone.tier_weights.values(): total += float(weight)
		if absf(total-100.0)>0.001: errors.append("relic_rewards: probabilities must total 100%")
	var previous_battle: int = 0
	for row in bundle.relic_rewards.progression:
		if row.battle <= previous_battle: errors.append("relic_rewards.progression: battle thresholds must strictly increase")
		previous_battle = int(row.battle)
		var total: float = 0
		for weight in row.tier_weights.values(): total += float(weight)
		if absf(total-100)>0.001: errors.append("relic_rewards.progression: weights must total 100%")
	if bundle.relic_rewards.progression[0].battle != 1: errors.append("relic_rewards.progression: start at battle 1")
	var seen_retirements: Array = []
	var market:Dictionary=bundle.balance.marketplace
	var last_market:int=0
	for win in market.victory_milestones:
		if win<=last_market or win>=bundle.balance.required_wins:errors.append("marketplace milestones must be ascending, unique and below run completion")
		last_market=int(win)
	if market.maximum_listing_price<market.minimum_listing_price or market.maximum_listing_price>bundle.balance.maximum_gold_capacity or market.default_listing_price<market.minimum_listing_price or market.default_listing_price>market.maximum_listing_price:errors.append("marketplace listing price range/default must fit gold capacity")
	for win in bundle.balance.chaos.retirement_milestones:
		if win >= bundle.balance.required_wins or win in seen_retirements: errors.append("chaos.retirement_milestones: unique milestones below maximum wins required")
		seen_retirements.append(win)
	var b: Dictionary = bundle.balance
	var shop: Dictionary = bundle.shop
	var levels: int = shop.offer_counts.size()
	if b.star_multipliers.size() != b.max_star_level or b.star_copy_thresholds.size() != b.max_star_level: errors.append("balance: star arrays must match maximum stars")
	if b.star_copy_thresholds[0] != 1: errors.append("balance.star_copy_thresholds[0]: must be 1")
	for i in range(1,b.star_copy_thresholds.size()):
		if b.star_copy_thresholds[i] <= b.star_copy_thresholds[i-1]: errors.append("balance.star_copy_thresholds: must increase")
	if shop.upgrade_base_costs.size() != levels-1 or shop.rarity_weights.size() != levels or shop.seal_tier_weights.size() != levels: errors.append("shop: all level arrays must match offer_counts")
	for i in range(1,levels):
		if shop.offer_counts[i] < shop.offer_counts[i-1]: errors.append("shop.offer_counts: capacity cannot shrink on upgrade")
	for row in [shop.category_weights] + shop.rarity_weights + shop.seal_tier_weights:
		var total: float = 0
		for v in row.values(): total += float(v)
		if absf(total-100.0)>0.001: errors.append("shop probabilities: each distribution must total 100%")
	for p in pets.values():
		if p.enabled and (p.min_shop_level>levels or p.weight == 0): warnings.append("pets."+p.id+": not reachable in shop")
	# Empty weighted pools cannot be rolled; removing a whole category must be intentional (weight=0).
	if shop.rarity_weights.size() == levels and shop.seal_tier_weights.size() == levels:
		for i in levels:
			for rarity in shop.rarity_weights[i]:
				if shop.category_weights.pet > 0 and shop.rarity_weights[i][rarity] > 0 and not pets.values().any(func(p: Dictionary) -> bool: return p.enabled and p.weight>0 and p.rarity==rarity and p.min_shop_level<=i+1): 
					if rarity in ["Legendary","Mythical"]: warnings.append("shop level %d: empty %s pool; skipped until eligible pets are assigned" % [i+1,rarity])
					else: errors.append("shop level %d: empty %s pet pool" % [i+1,rarity])
			for tier in shop.seal_tier_weights[i]:
				if shop.category_weights.seal > 0 and shop.seal_tier_weights[i][tier] > 0 and not seals.values().any(func(s: Dictionary) -> bool: return s.enabled and s.weight>0 and s.tier==int(tier) and s.tier<=i+1): errors.append("shop level %d: empty/locked Seal tier %s" % [i+1,tier])
	for ghost in bundle.ghosts.items:
		var relic_seen: Array=[]
		for id in ghost.get("relics",[]):
			if not index(bundle.relics.items).has(id) or id in relic_seen: errors.append("ghosts: unknown or duplicate Relic")
			relic_seen.append(id)
		for entry in ghost.team:
			if not pets.has(entry[0]): errors.append("ghosts."+ghost.name+": missing pet " + entry[0])
	for line in bundle.ghosts.seal_loadouts:
		for id in line:
			if not seals.has(id): errors.append("ghosts.seal_loadouts: missing " + id)
	return {"errors":errors,"warnings":warnings}
