extends RefCounted
# Only explicitly implemented effects execute. No expression parsing/eval or script paths in data.
static func targets(host: Variant, p: Dictionary, ctx: Dictionary, selector: String) -> Array:
	var target: Dictionary = {}
	match selector:
		"self": target = p
		"ally_behind": target = host.behind(p)
		"behind_position":
			var line: Array = host.teams[int(p.side)]
			for i in range(line.find(p)+1,line.size()):
				if line[i].hp > 0:
					target = line[i]
					break
		"ally_front":
			var friends: Array = host.living(int(p.get("side",0)))
			if not friends.is_empty(): target = friends[0]
		"enemy_front":
			var enemies: Array = host.living(1-int(p.get("side",0)))
			if not enemies.is_empty(): target = enemies[0]
		"attacker": target = ctx.get("attacker",{})
		"event_target": target = ctx.get("target",{})
		"all_allies": return host.living(int(p.get("side",0)))
		"all_enemies": return host.living(1-int(p.get("side",0)))
		"splash_original": target = ctx.get("splash",{})
		"splash_next":
			var original: Dictionary = ctx.get("splash",{})
			if not original.is_empty():
				var line: Array = host.teams[int(original.side)]
				for i in range(maxi(0,line.find(original)),line.size()):
					if line[i].hp>0:
						target = line[i]
						break
	return [] if target.is_empty() else [target]

static func execute(host: Variant, p: Dictionary, ctx: Dictionary, e: Dictionary, name: String) -> bool:
	var args: Dictionary = e.parameters
	var selected: Array = targets(host,p,ctx,e.target)
	if e.get("target_class", "") != "":
		selected = selected.filter(func(pet): return preload("res://scripts/combat/pet_classes.gd").has_class(pet,e.target_class))
	if selected.is_empty(): return false
	var applied: bool = false
	for target in selected:
		match e.type:
			"modify_stat":
				if target.get("hp",1)<=0: continue
				var scale: int = 1
				if args.scale == "seal_count": scale = p.get("seals",[]).filter(func(id: String) -> bool: return id != "").size()
				if scale == 0: continue
				if args.duration == "permanent":
					target.bonus_atk += int(args.attack)*scale
					target.bonus_hp += int(args.health)*scale
				else: host.buff(target,int(args.attack)*scale,int(args.health)*scale,name)
			"deal_damage", "retaliate":
				if target.get("hp",0)<=0: continue
				host.emit_event("ability",name + (" retaliates" if e.type == "retaliate" else ""),p.uid,target.uid)
				host.damage(target,int(args.amount),p)
			"heal":
				if target.get("hp",0)<=0: continue
				host.heal(target,int(args.amount)+ceili(float(ctx.get("effective",0))*float(args.damage_ratio)),p,name)
			"reduce_damage":
				ctx.blocked = int(ctx.get("blocked",0))+int(args.amount)
				if ctx.get("is_attack",false): p.used_guard = true
			"prevent_lethal":
				if int(ctx.amount)-int(ctx.get("blocked",0))<p.hp: continue
				ctx.amount = maxi(0,p.hp-int(args.remaining_hp))+int(ctx.get("blocked",0))
				p.used_last_stand = true
				host.emit_event("ability",name+" prevents a lethal hit",p.uid)
			"revive":
				if p.hp>0: continue
				p.hp = maxi(1,ceili(p.max_hp*float(args.ratio)))
				p.used_rebirth = true
				host.emit_event("ability",name+" revives at %d HP" % p.hp,p.uid)
			"increase_healing": ctx.amount += int(args.amount)
			"intercept":
				if p.get("hp",0)<=0 or ctx.target.get("uid","") != host.behind(p).get("uid","-"): continue
				p.used_guardian = true
				host.emit_event("ability",name+" intercepts for "+host.title(ctx.target),p.uid,ctx.target.uid)
				ctx.target = p
			"extra_attack":
				if p.hp<=0: continue
				p.used_echo = true
				host.bonus_attack(p,float(args.ratio),name)
			"modify_cost":
				if ctx.get("category","") != args.category: continue
				if not ctx.has("discounts"): ctx.discounts = []
				ctx.discounts.append(name + (": free" if args.free else ": -%d gold" % args.amount))
				ctx.amount = 0 if args.free else maxi(0,int(ctx.amount)-int(args.amount))
			"repeat_innate": host.executor.dispatch(host,"battle_start",p,{},true)
			"random_team_boon":
				var kind: String = ["attack","health","healing"][host.rng.randi_range(0,2)]
				host.team_boons[int(p.side)] = {"kind":kind,"amount":int(args[kind])}
				host.emit_event("ability",name+": team boon — "+kind+" +"+str(args[kind]),p.uid)
				if kind != "healing":
					for friend in host.living(int(p.side)): host.buff(friend,int(args.attack) if kind == "attack" else 0,int(args.health) if kind == "health" else 0,name)
			"boon_heal": host.heal(p,int(host.team_boons[int(p.side)].amount),p,name)
			"grant_gold": host.gold += int(args.amount)
			_: return false
		applied = true
	return applied
