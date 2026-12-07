extends RefCounted
# Pure calculation shared by execution, tooltips, and the editor's Godot preview endpoint.
# Metadata is optional: legacy effects remain unscaled until explicitly migrated.
static func resolve(effect: Dictionary, stars: int, source: String = "innate") -> Dictionary:
	var result: Dictionary = effect.duplicate(true)
	if source != "innate": return result
	for field in effect.get("scaling", {}):
		var rule: Dictionary = effect.scaling[field]
		var base: Variant = effect.parameters[field]
		match rule.mode:
			"multiply": result.parameters[field] = base * maxi(stars, 1)
			"custom": result.parameters[field] = rule.values[str(clampi(stars, 1, 3))] if stars <= 3 else base * stars
	return result

static func describe(ability: Dictionary, stars: int, source: String = "innate") -> String:
	var parts: PackedStringArray = []
	for original in ability.effects:
		var e: Dictionary = resolve(original, stars, source)
		var p: Dictionary = e.parameters
		var target: String = str(e.target).replace("_", " ")
		if e.get("target_class", "") != "": target += " of class " + e.target_class
		match e.type:
			"modify_stat":
				var stats: PackedStringArray = []
				if p.attack != 0: stats.append("+%s ATK" % p.attack)
				if p.health != 0: stats.append("+%s HP" % p.health)
				parts.append("give %s %s%s (%s)" % [target," / ".join(stats)," per equipped Seal" if p.scale == "seal_count" else "",p.duration])
			"deal_damage", "retaliate": parts.append("%s %s damage to %s" % ["retaliate for" if e.type == "retaliate" else "deal",p.amount,target])
			"heal": parts.append("heal %s by %s HP%s (capped at max HP)" % [target,p.amount," + ceil(effective damage x %s)" % p.damage_ratio if p.damage_ratio != 0 else ""])
			"reduce_damage": parts.append("reduce incoming damage by %s" % p.amount)
			"increase_healing": parts.append("increase healing by %s HP" % p.amount)
			"prevent_lethal": parts.append("prevent lethal damage, retaining %s HP" % p.remaining_hp)
			"revive": parts.append("revive at ceil(max HP x %s), minimum 1 HP" % p.ratio)
			"extra_attack": parts.append("make an extra attack at ceil(ATK x %s)" % p.ratio)
			"intercept": parts.append("intercept the attack on the ally behind")
			"grant_gold": parts.append("gain %s gold" % p.amount)
			"modify_cost": parts.append("make the next %s free" % p.category if p.free else "reduce next %s cost by %s gold" % [p.category,p.amount])
			"repeat_innate": parts.append("repeat eligible innate battle-start abilities once, at their current star level")
			"random_team_boon": parts.append("roll one team boon: +%s ATK, +%s HP, or %s healing after each pet's first received attack" % [p.attack,p.health,p.healing])
			"boon_heal": parts.append("heal by the team's chosen boon amount")
	var text: String = str(ability.trigger).replace("_", " ").capitalize() + ": " + "; then ".join(parts) + "."
	if not ability.conditions.is_empty():
		var conditions: PackedStringArray = []
		for c in ability.conditions:
			conditions.append(str(c.type).replace("_", " ") + (" " + JSON.stringify(c.parameters) if not c.parameters.is_empty() else ""))
		text += " Requires " + ", ".join(conditions) + "."
	if ability.limits.times_per_battle != null: text += " Up to %s time(s) per battle/shop phase." % ability.limits.times_per_battle
	if ability.limits.times_per_exchange != null: text += " Up to %s time(s) per exchange/round." % ability.limits.times_per_exchange
	return text
