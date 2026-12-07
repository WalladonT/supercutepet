class_name PetCombat
extends RefCounted

const Catalog = preload("res://scripts/core/catalog.gd")
const Seals = preload("res://scripts/core/seals.gd")
const Repo = preload("res://scripts/data/data_repository.gd")
const Executor = preload("res://scripts/combat/ability_executor.gd")
var executor = Executor.new()
var exchange_index: int = 0
static var MAX_EXCHANGES: int:
	get: return int(Repo.balance("max_exchanges",100))
var teams: Array = []
var events: Array = []
var pending_deaths: Array = []
var relic_teams: Array = [[],[]]
var team_boons: Dictionary = {}
var rng: RandomNumberGenerator = RandomNumberGenerator.new()
var game_mode: String = "roguelike"
var event_sequence: int = 0
var battle_round: int = 0

func relic_ids(side: int) -> Array:
	return relic_teams[side].filter(func(id: String) -> bool: return game_mode in Repo.table("relics").get(id,{}).get("modes",[]))

func simulate(left: Array, right: Array, options: Dictionary = {}) -> Dictionary:
	event_sequence = 0
	battle_round = int(options.get("round",0))
	relic_teams = options.get("relics",[[],[]]).duplicate(true)
	game_mode = options.get("mode","roguelike")
	rng.seed = int(options.get("seed",1))
	team_boons = {}
	executor = Executor.new()
	exchange_index = 0
	teams = [clone_team(left, 0), clone_team(right, 1)]
	events = []
	pending_deaths = []
	emit_event("start", "Meet your rivals!")
	preload("res://scripts/combat/pet_classes.gd").apply_start(self)
	for side in 2:
		for p in teams[side]: dispatch("battle_start",p,{"event_id":"battle_start","phase":"battle","battle_id":str(rng.seed)})
	if not pending_deaths.is_empty(): resolve_faints()
	var exchanges: int = 0
	while not living(0).is_empty() and not living(1).is_empty() and exchanges < MAX_EXCHANGES and executor.fault == "":
		exchanges += 1
		exchange_index = exchanges
		var a: Dictionary = living(0)[0]
		var b: Dictionary = living(1)[0]
		dispatch("before_attack",a,{"target":b,"is_attack":true})
		dispatch("before_attack",b,{"target":a,"is_attack":true})
		if not pending_deaths.is_empty(): resolve_faints()
		if a.hp <= 0 or b.hp <= 0: continue
		# Both normal attack powers and targets are committed before either hit.
		var power_a: int = a.atk
		var power_b: int = b.atk
		var target_a: Dictionary = intercept(b,a)
		var target_b: Dictionary = intercept(a,b)
		var splash_a: Dictionary = behind(target_a)
		var splash_b: Dictionary = behind(target_b)
		a.attacks += 1
		b.attacks += 1
		emit_event("attack", "Exchange %d" % exchanges, a.uid, b.uid)
		events[-1]["simultaneous"] = true
		var dealt_b: int = raw_damage(target_b, power_b, b, true)
		var dealt_a: int = raw_damage(target_a, power_a, a, true)
		emit_event("hit", "%s hits for %d  •  %s hits for %d" % [title(a), dealt_a, title(b), dealt_b], a.uid, b.uid)
		if dealt_b > 0: on_hurt(target_b, b, true, dealt_b)
		if dealt_a > 0: on_hurt(target_a, a, true, dealt_a)
		dispatch("after_receive_attack",target_b,{"attacker":b,"target":target_b,"effective":dealt_b,"is_attack":true})
		dispatch("after_receive_attack",target_a,{"attacker":a,"target":target_a,"effective":dealt_a,"is_attack":true})
		after_attack(a, splash_a, dealt_a, target_a)
		after_attack(b, splash_b, dealt_b, target_b)
		resolve_faints()
		echo(a)
		echo(b)

	var result: String = "draw"
	if living(0).is_empty() and not living(1).is_empty(): result = "defeat"
	elif living(1).is_empty() and not living(0).is_empty(): result = "victory"
	for side in 2:
		for p in teams[side]:
			dispatch("battle_end",p,{"result":result})
			var outcome: String = result if side == 0 or result == "draw" else ("defeat" if result == "victory" else "victory")
			dispatch("battle_"+outcome,p,{"result":outcome})
	emit_event("finish", "Exchange limit — draw" if exchanges >= MAX_EXCHANGES else result.capitalize())
	return {"result":result, "events":events.duplicate(true), "teams":teams.duplicate(true), "exchanges":exchanges}

func clone_team(source: Array, side: int) -> Array:
	var result: Array = []
	for original in source.slice(0,int(Repo.balance("team_size"))):
		if original.is_empty(): continue
		var p: Dictionary = original.duplicate(true)
		p.merge({"side":side, "atk":Catalog.attack(p), "hp":Catalog.health(p), "max_hp":Catalog.health(p), "attacks":0, "damage_dealt":0, "damage_taken":0, "healing_done":0, "first_hit":true, "fainted":false, "used_guard":false, "used_guardian":false, "used_echo":false, "used_rebirth":false, "used_last_stand":false}, true)
		result.append(p)
	return result

func living(side: int) -> Array:
	return teams[side].filter(func(p: Dictionary) -> bool: return p.hp > 0)

func behind(p: Dictionary) -> Dictionary:
	var line: Array = living(p.side)
	var index: int = line.find(p)
	return line[index + 1] if index >= 0 and index + 1 < line.size() else {}

func title(p: Dictionary) -> String:
	return Catalog.PETS[p.kind].name

func intercept(target: Dictionary, attacker: Dictionary = {}) -> Dictionary:
	var ctx: Dictionary = {"target":target,"attacker":attacker,"is_attack":true}
	dispatch("before_receive_attack",target,ctx)
	var line: Array = living(target.side)
	var index: int = line.find(target)
	if index>0: dispatch("before_receive_attack",line[index-1],ctx)
	return ctx.target

func raw_damage(target: Dictionary, amount: int, attacker: Dictionary, is_attack: bool = false) -> int:
	if target.is_empty() or target.hp<=0: return 0
	var ctx: Dictionary = {"target":target,"attacker":attacker,"is_attack":is_attack,"amount":amount,"blocked":0}
	dispatch("before_damage",target,ctx)
	target.first_hit = false
	if ctx.blocked>0:
		emit_event("ability","%s blocks %d" % [title(target),ctx.blocked],target.uid)
		events[-1]["blocked"] = target.uid
		events[-1]["blocked_amount"] = mini(int(ctx.amount),int(ctx.blocked))
		events[-1]["blocked_all"] = int(ctx.blocked)>=int(ctx.amount)
	amount = maxi(0,int(ctx.amount)-int(ctx.blocked))
	var effective: int = mini(target.hp,amount)
	target.damage_taken = int(target.get("damage_taken",0)) + effective
	if not attacker.is_empty(): attacker.damage_dealt = int(attacker.get("damage_dealt",0)) + effective
	target.hp -= effective
	if target.hp==0: pending_deaths.append({"pet":target,"killer":attacker})
	return effective

func damage(target: Dictionary, amount: int, attacker: Dictionary) -> void:
	var effective: int = raw_damage(target, amount, attacker)
	if effective > 0:
		emit_event("hit", "%s takes %d extra damage" % [title(target), effective], target.uid)
		on_hurt(target, attacker, false, effective)

func on_hurt(p: Dictionary, attacker: Dictionary, is_attack: bool = false, effective: int = 1) -> void:
	var ctx: Dictionary = {"target":p,"attacker":attacker,"is_attack":is_attack,"effective":effective}
	dispatch("after_damage",p,ctx)
	if p.hp>0: dispatch("after_survive_damage",p,ctx)
	dispatch("after_deal_damage",attacker,ctx)

func after_attack(p: Dictionary, splash: Dictionary, effective: int, target: Dictionary = {}) -> void:
	var ctx: Dictionary = {"target":target,"splash":splash,"effective":effective,"is_attack":true,"attacker":p}
	dispatch("after_attack",p,ctx)
	for ally in living(p.side):
		if ally.uid != p.uid: dispatch("after_ally_attack",ally,ctx)

func heal(p: Dictionary, amount: int, healer: Dictionary, reason: String) -> void:
	if p.hp<=0: return
	var ctx: Dictionary = {"target":p,"amount":amount,"healer":healer}
	dispatch("before_heal",healer,ctx)
	dispatch("before_receive_heal",p,ctx)
	var restored: int = mini(int(ctx.amount),p.max_hp-p.hp)
	if restored<=0: return
	healer.healing_done = int(healer.get("healing_done",0)) + restored
	p.hp += restored
	emit_event("ability","%s heals %s +%d HP" % [reason,title(p),restored],healer.uid,p.uid)
	ctx.restored = restored
	dispatch("after_heal",healer,ctx)
	for ally in living(healer.side):
		if ally.uid != healer.uid: dispatch("after_ally_heal",ally,ctx)

func echo(p: Dictionary) -> void:
	if p.hp > 0: dispatch("after_attack_resolved",p)

func bonus_attack(p: Dictionary, ratio: float, reason: String) -> void:
	var enemies: Array = living(1-int(p.side))
	if p.hp<=0 or enemies.is_empty(): return
	var target: Dictionary = intercept(enemies[0],p)
	var splash: Dictionary = behind(target)
	dispatch("before_attack",p,{"target":target,"is_attack":true,"bonus":true})
	var power: int = ceili(p.atk*ratio)
	p.attacks += 1
	emit_event("attack",reason+": extra basic attack",p.uid,target.uid)
	var effective: int = raw_damage(target,power,p,true)
	emit_event("hit",reason+" deals %d damage" % effective,p.uid,target.uid)
	if effective>0: on_hurt(target,p,true,effective)
	dispatch("after_receive_attack",target,{"target":target,"attacker":p,"is_attack":true,"effective":effective})
	after_attack(p,splash,effective,target)
	resolve_faints()

func buff(p: Dictionary, atk: int, hp: int, reason: String) -> void:
	p.atk += atk
	p.max_hp += hp
	p.hp += hp
	emit_event("ability", "%s: %s (+%d ATK / +%d HP)" % [title(p), reason, atk, hp], p.uid)

func resolve_faints() -> void:
	var cursor: int = 0
	while cursor<pending_deaths.size() and executor.fault == "":
		var death: Dictionary = pending_deaths[cursor]
		cursor += 1
		var p: Dictionary = death.pet
		var killer: Dictionary = death.killer
		if p.fainted or p.hp>0: continue
		var ctx: Dictionary = {"target":p,"killer":killer,"attacker":killer}
		dispatch("before_faint",p,ctx)
		if p.hp>0:
			dispatch("after_revive",p,ctx)
			continue
		p.fainted = true
		for enemy in living(1-int(p.side)): dispatch("after_enemy_faint",enemy,ctx)
		dispatch("on_faint",p,ctx)
		for ally in living(p.side): dispatch("after_ally_faint",ally,ctx)
		emit_event("faint","%s takes a nap" % title(p),p.uid)
	pending_deaths.clear()
	emit_event("advance","Next paws forward")

func emit_event(type: String, message: String, actor: String = "", target: String = "") -> void:
	events.append({"type":type, "message":message, "actor":actor, "target":target, "teams":teams.duplicate(true)})

func dispatch(trigger: String, owner: Dictionary, context: Dictionary = {}) -> void:
	event_sequence += 1
	if not context.has("event_id"): context.event_id = "event_%d" % event_sequence
	context.phase = "battle"
	context.battle_id = str(rng.seed)
	context.round = battle_round
	executor.dispatch(self,trigger,owner,context)

# Presentation records only; never read by simulation or effect resolution.
func visual_activation(owner: Dictionary, entry: Dictionary, ability: Dictionary) -> void:
	emit_event("activation",ability.name,str(owner.uid))
	events[-1]["ability_id"] = ability.id
	events[-1]["source"] = entry.source
	events[-1]["seal_id"] = entry.get("seal_id","")
	events[-1]["relic_id"] = entry.get("relic_id","")
	events[-1]["side"] = int(owner.get("side",0))
