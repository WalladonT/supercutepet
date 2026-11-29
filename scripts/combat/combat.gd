class_name PetCombat
extends RefCounted

const Catalog = preload("res://scripts/core/catalog.gd")
const MAX_EXCHANGES = 100
var teams: Array = []
var events: Array = []
var pending_deaths: Array = []

func simulate(left: Array, right: Array) -> Dictionary:
	teams = [clone_team(left, 0), clone_team(right, 1)]
	events = []
	pending_deaths = []
	emit_event("start", "Meet your rivals!")
	for side in 2:
		for i in teams[side].size():
			var p: Dictionary = teams[side][i]
			if p.accessory == "bell":
				buff(p, 1, 1, "Lucky Bell")
			if p.kind == "raccoon":
				var count: int = int(p.tool != "") + int(p.accessory != "")
				if count > 0: buff(p, count, 0, "Packed Pockets")
			if p.kind == "penguin" and i + 1 < teams[side].size():
				buff(teams[side][i + 1], 1, 1, "Penguin Pep Talk")
	var exchanges: int = 0
	while not living(0).is_empty() and not living(1).is_empty() and exchanges < MAX_EXCHANGES:
		exchanges += 1
		var a: Dictionary = living(0)[0]
		var b: Dictionary = living(1)[0]
		var behind_a: Dictionary = behind(a)
		var behind_b: Dictionary = behind(b)
		a.attacks += 1
		b.attacks += 1
		# Snapshot both powers before either damage or any trigger is resolved.
		var power_a: int = attack_power(a)
		var power_b: int = attack_power(b)
		emit_event("attack", "Exchange %d" % exchanges, a.uid, b.uid)
		var hurt_a: bool = raw_damage(a, power_b, b)
		var hurt_b: bool = raw_damage(b, power_a, a)
		emit_event("hit", "%s hits for %d  •  %s hits for %d" % [title(a), power_a, title(b), power_b], a.uid, b.uid)
		# Fixed order: player hurt, enemy hurt, player after-attack, enemy after-attack.
		if hurt_a: on_hurt(a, b)
		if hurt_b: on_hurt(b, a)
		after_attack(a, behind_a, behind_b)
		after_attack(b, behind_b, behind_a)
		resolve_faints()
	var result: String = "draw"
	if living(0).is_empty() and not living(1).is_empty(): result = "defeat"
	elif living(1).is_empty() and not living(0).is_empty(): result = "victory"
	emit_event("finish", "Exchange limit — draw" if exchanges >= MAX_EXCHANGES else result.capitalize())
	return {"result":result, "events":events.duplicate(true), "teams":teams.duplicate(true), "exchanges":exchanges}

func clone_team(source: Array, side: int) -> Array:
	var result: Array = []
	for original in source:
		var p: Dictionary = original.duplicate(true)
		p.merge({"side":side, "atk":Catalog.attack(p), "hp":Catalog.PETS[p.kind].hp, "max_hp":Catalog.PETS[p.kind].hp, "attacks":0, "first_hit":true, "fainted":false})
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

func attack_power(p: Dictionary) -> int:
	var extra: int = 0
	if p.tool == "wand" and p.attacks == 1: extra = 2
	if p.tool == "glove" and p.attacks % 2 == 0: extra = 2
	if extra > 0: emit_event("ability", "%s: %s +2 damage" % [title(p), Catalog.ITEMS[p.tool].name], p.uid)
	return p.atk + extra

func raw_damage(target: Dictionary, amount: int, attacker: Dictionary) -> bool:
	if target.is_empty() or target.hp <= 0: return false
	if target.first_hit:
		target.first_hit = false
		var blocked: int = (2 if target.kind == "turtle" else 0) + (2 if target.accessory == "shield" else 0)
		amount = maxi(0, amount - blocked)
		if blocked > 0: emit_event("ability", "%s blocks %d" % [title(target), blocked], target.uid)
	target.hp = maxi(0, target.hp - amount)
	if target.hp == 0:
		pending_deaths.append({"pet":target, "killer":attacker})
	return amount > 0

func damage(target: Dictionary, amount: int, attacker: Dictionary) -> void:
	if raw_damage(target, amount, attacker):
		emit_event("hit", "%s takes %d extra damage" % [title(target), amount], target.uid)
		on_hurt(target, attacker)

func on_hurt(p: Dictionary, attacker: Dictionary) -> void:
	if p.hp <= 0: return
	if p.kind == "duck": buff(p, 1, 0, "Brave Quack")
	if p.accessory == "vest" and attacker.hp > 0:
		emit_event("ability", "Spiky Vest retaliates", p.uid)
		# Retaliation is damage too; shields, Duck and Vest apply. HP strictly decreases.
		damage(attacker, 1, p)

func after_attack(p: Dictionary, friend: Dictionary, splash: Dictionary) -> void:
	# An attack already committed still triggers splash/healing if its owner falls.
	if p.kind == "hamster" and p.hp > 0: buff(p, 1, 0, "Hamster Hustle")
	if p.kind == "dragon" and not splash.is_empty() and splash.hp > 0:
		emit_event("ability", "Baby Dragon: tiny flame!", p.uid, splash.uid)
		damage(splash, 1, p)
	if p.tool == "spoon" and not friend.is_empty(): heal(friend, 1)

func heal(p: Dictionary, amount: int) -> void:
	if p.hp <= 0: return
	var restored: int = mini(amount, p.max_hp - p.hp)
	if restored <= 0: return
	p.hp += restored
	emit_event("ability", "Wooden Spoon heals %s +%d HP" % [title(p), restored], p.uid)
	if p.accessory == "hat": buff(p, 1, 0, "Chef Hat")

func buff(p: Dictionary, atk: int, hp: int, reason: String) -> void:
	p.atk += atk
	p.max_hp += hp
	p.hp += hp
	emit_event("ability", "%s: %s (+%d ATK / +%d HP)" % [title(p), reason, atk, hp], p.uid)

func resolve_faints() -> void:
	for death in pending_deaths:
		var p: Dictionary = death.pet
		var killer: Dictionary = death.killer
		if p.fainted: continue
		p.fainted = true
		if killer.kind == "cat" and killer.hp > 0: buff(killer, 1, 1, "Cat Confidence")
		if p.kind == "bunny":
			var friends: Array = living(p.side)
			if not friends.is_empty(): buff(friends[0], 2, 0, "Bunny Farewell")
		emit_event("faint", "%s takes a nap" % title(p), p.uid)
	pending_deaths.clear()
	emit_event("advance", "Next paws forward")

func emit_event(type: String, message: String, actor: String = "", target: String = "") -> void:
	events.append({"type":type, "message":message, "actor":actor, "target":target, "teams":teams.duplicate(true)})
