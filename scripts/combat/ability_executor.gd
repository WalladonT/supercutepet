extends RefCounted
const Repo = preload("res://scripts/data/data_repository.gd")
const Effects = preload("res://scripts/combat/effect_registry.gd")
const Scaling = preload("res://scripts/combat/ability_scaling.gd")
var counts: Dictionary = {}
var completed_events: Dictionary = {}
var exchange_counts: Dictionary = {}
var depth: int = 0
var activations: int = 0
var fault: String = ""

func dispatch(host: Variant, trigger: String, owner: Dictionary, context: Dictionary = {}, innate_repeat: bool = false) -> void:
	if owner.is_empty() or fault != "": return
	if depth >= int(Repo.balance("max_trigger_depth",16)) or activations >= int(Repo.balance("max_ability_activations",10000)):
		fault = "Ability safety limit exceeded at " + trigger + " for " + str(owner.uid)
		push_error(fault)
		return
	var innate_refs: Array = Repo.table("pets").get(owner.get("kind",""),{}).get("abilities",[])
	var refs: Array = []
	for id in ([] if context.get("reserve",false) else innate_refs):
		if not innate_repeat or Repo.table("abilities")[id].get("repeatable",false): refs.append({"id":id,"source":"innate"})
	for id in ([] if innate_repeat else owner.get("seals",[])):
		if id != "":
			for ref in Repo.table("seals")[id].abilities: refs.append({"id":ref,"source":"seal","seal_id":id})
	if not innate_repeat and host.has_method("relic_ids"):
		for id in host.relic_ids(int(owner.get("side",0))):
			var relic: Dictionary = Repo.table("relics").get(id,{})
			for ref in relic.get("abilities",[]): refs.append({"id":ref,"source":"relic","relic_id":id})
	var matches: Array = []
	var seen: Array = []
	for ref in refs:
		var a: Dictionary = Repo.table("abilities")[ref.id]
		var identity: String = ref.source + ":" + str(ref.get("relic_id","")) + ":" + ref.id
		if a.enabled and a.trigger == trigger and identity not in seen:
			matches.append({"ability":a,"source":ref.source,"order":matches.size(),"seal_id":ref.get("seal_id",""),"relic_id":ref.get("relic_id","")})
			seen.append(identity)
	# Explicit source-order tie break: Godot's sort is not stable.
	matches.sort_custom(func(a: Dictionary,b: Dictionary) -> bool: return a.ability.priority < b.ability.priority or (a.ability.priority == b.ability.priority and a.order < b.order))
	depth += 1
	for entry in matches:
		var a: Dictionary = entry.ability
		var identity: String = str(owner.uid)
		if entry.source == "relic":
			identity = str(owner.get("side",0)) + ":" + entry.relic_id + (":team" if a.get("relic_scope","pet") == "team" else ":" + str(owner.uid))
		var key: String = identity + ":" + entry.source + ":" + a.id
		if innate_repeat: key += ":repeat"
		var event_key: String = key + ":event:" + str(context.get("event_id",""))
		if context.has("event_id") and completed_events.has(event_key): continue
		var exchange_key: String = key + ":" + str(context.get("exchange",host.exchange_index))
		if a.limits.times_per_battle != null and counts.get(key,0) >= a.limits.times_per_battle: continue
		if a.limits.times_per_exchange != null and exchange_counts.get(exchange_key,0) >= a.limits.times_per_exchange: continue
		var allowed: bool = true
		for condition in a.conditions:
			if not test_condition(host,owner,context,condition,int(counts.get(key,0))): allowed = false
		if not allowed: continue
		# Reserve activation before effects so recursively emitted hooks cannot bypass limits.
		counts[key] = int(counts.get(key,0))+1
		exchange_counts[exchange_key] = int(exchange_counts.get(exchange_key,0))+1
		activations += 1
		if context.has("event_id"): completed_events[event_key] = true
		context.source = entry.source
		context.relic_id = entry.relic_id
		context.owner_team = int(owner.get("side",0))
		var applied: bool = false
		var source: String = entry.source
		for effect in a.effects:
			var resolved: Dictionary = Scaling.resolve(effect,int(owner.get("stars",1)),source)
			applied = Effects.execute(host,owner,context,resolved,a.name) or applied
		if applied and host.has_method("visual_activation"):
			host.visual_activation(owner,entry,a)
		if not applied:
			completed_events.erase(event_key)
			counts[key] -= 1
			exchange_counts[exchange_key] -= 1
	depth -= 1

func test_condition(host: Variant, p: Dictionary, ctx: Dictionary, c: Dictionary, used: int) -> bool:
	var args: Dictionary = c.parameters
	var target: Dictionary = ctx.get("target",{})
	var attacker: Dictionary = ctx.get("attacker",{})
	var friends: Array = host.living(int(p.get("side",0)))
	match c.type:
		"first_hit": return p.get("first_hit",false)
		"alive": return p.get("hp",1)>0
		"attack_damage": return ctx.get("is_attack",false)
		"attacker_enemy": return not attacker.is_empty() and attacker.get("side",0) != p.get("side",0)
		"positive_damage": return ctx.get("effective",0)>0
		"is_killer": return ctx.get("killer",{}).get("uid","") == p.uid
		"target_behind": return not target.is_empty() and host.behind(p).get("uid","") == target.uid
		"lethal_damage": return int(ctx.get("amount",0))-int(ctx.get("blocked",0)) >= int(p.get("hp",1))
		"hp_below": return float(p.get("hp",1))/maxf(1,float(p.get("max_hp",1))) < float(args.ratio)
		"hp_above": return float(p.get("hp",1))/maxf(1,float(p.get("max_hp",1))) > float(args.ratio)
		"has_seal_tier": return p.get("seals",["","",""])[int(args.tier)-1] != ""
		"has_seal": return args.id in p.get("seals",[])
		"has_pet": return friends.any(func(f: Dictionary) -> bool: return f.uid != p.uid and f.kind == args.id)
		"friend_behind": return not host.behind(p).is_empty()
		"target_alive": return target.get("hp",0)>0
		"target_damaged": return target.get("hp",0)>0 and target.hp<target.get("max_hp",target.hp)
		"first_trigger": return used == 0
		"surviving_allies": return friends.filter(func(f: Dictionary) -> bool: return f.uid != p.uid).size() >= args.count
		"same_species": return friends.any(func(f: Dictionary) -> bool: return f.uid != p.uid and f.kind == p.kind)
		"species_count":
			var species: Dictionary = {}
			for f in friends: species[f.kind] = true
			return species.size() >= int(args.count)
		"full_seals": return p.get("seals",[]).filter(func(id: String) -> bool: return id != "").size() == 3
		"positive_healing": return int(ctx.get("amount",0)) > 0
		"team_boon": return host.team_boons.get(int(p.get("side",0)),{}).get("kind","") == args.value
		"min_stars": return p.get("stars",1)>=args.count
	return false
