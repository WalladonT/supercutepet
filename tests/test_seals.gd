extends SceneTree
const C = preload("res://scripts/core/catalog.gd")
const S = preload("res://scripts/core/seals.gd")
const R = preload("res://scripts/core/run_state.gd")
const B = preload("res://scripts/combat/combat.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, text: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + text)

func unit(kind: String, uid: String, seals: Array = []) -> Dictionary:
	var p: Dictionary = C.pet(kind, uid)
	# This suite intentionally exercises the legacy save adapter.
	p.erase("permanent_atk")
	p.erase("permanent_hp")
	for id in seals: p.seals[int(S.DATA[id].tier)-1] = id
	return p

func setup(p: Dictionary, enemy: Dictionary = {}) -> PetCombat:
	var sim: PetCombat = B.new()
	sim.teams = [sim.clone_team([p], 0), sim.clone_team([unit("penguin", "enemy") if enemy.is_empty() else enemy], 1)]
	return sim

func state(r: PetRun) -> String:
	return JSON.stringify([r.team, r.offers, r.gold, r.next_id])

func _initialize() -> void:
	preload("res://tests/legacy_shop_fixture.gd").install()
	check(S.DATA.size() == 12, "twelve Seals")
	var r: PetRun = R.new()
	r.new_run(816)
	var other: PetRun = R.new()
	other.new_run(816)
	check(r.offers == other.offers, "seeded starting shop deterministic")
	for level in [1,2,3]:
		r.shop_level = level
		var counts: Array = [0,0,0]
		var pets: int = 0
		var invalid: int = 0
		for i in 20000:
			var offer: Dictionary = r.make_offer()
			if offer.type == "pet":
				pets += 1
				if C.PETS[offer.id].min_shop_level > level: invalid += 1
			else:
				counts[int(offer.tier)-1] += 1
				if offer.tier > level: invalid += 1
		check(invalid == 0, "eligible pools level %d" % level)
		check(absf(pets / 20000.0 - 0.65) < 0.02, "65/35 category distribution level %d" % level)
		for tier in [1,2,3]:
			check(absf(float(counts[tier-1])/(20000-pets) - float(S.TIER_WEIGHTS[level].get(tier,0))/100.0) < 0.025, "conditional Seal tier distribution %d/%d" % [level,tier])
		r.roll_offers()
		check(r.offers.size() == level + 2, "shop capacity %d" % level)
	r.new_run(888)
	r.team[0] = unit("duck", "pet_1")
	r.gold = 100
	r.offers[1] = {}
	r.toggle_freeze()
	var before_offers: Array = r.offers.duplicate(true)
	check(r.upgrade_shop() and r.offers.size() == 4 and r.gold == 92, "upgrade adds free fourth slot, charges only upgrade")
	check(r.offers.slice(0,3) == before_offers and r.shop_frozen, "frozen upgrade preserves offers and bought hole")
	var fourth: Dictionary = r.offers[3].duplicate(true)
	r.apply_result("draw")
	r.next_shop()
	check(r.offers.size() == 4 and r.offers[3] == fourth and not r.offers[1].is_empty() and not r.shop_frozen, "freeze refills hole and retains unlocked offer once")
	r.gold = 100
	before_offers = r.offers.duplicate(true)
	check(r.upgrade_shop() and r.offers.size() == 5 and r.offers.slice(0,4) == before_offers, "fifth slot preserves all four offers")
	var ids: Array = r.offers.map(func(o: Dictionary) -> String: return o.uid)
	check(ids.size() == 5 and ids.all(func(id: String) -> bool: return ids.count(id) == 1), "unique offer identities")
	r.team[0] = unit("hamster", "pet_1")
	r.offers[0] = {"type":"seal", "id":"echo", "tier":3, "price":3}
	var before: String = state(r)
	check(not r.buy(0,0,true) and state(r) == before, "unconfirmed Seal purchase atomic")
	check(r.buy(0,0,true,true) and r.team[0].seals == ["","","echo"], "Tier III can be equipped first")
	r.offers[0] = {"type":"seal", "id":"rebirth", "tier":3, "price":3}
	before = state(r)
	check(not r.buy(0,0,true,true) and state(r) == before, "duplicate tier rejected without spending or consuming")
	check(not r.unequip(0,"3") and state(r) == before, "permanent Seal cannot be removed")
	for id in ["rage", "vampiric"]:
		r.offers[0] = {"type":"seal", "id":id, "tier":S.DATA[id].tier, "price":3}
		check(r.buy(0,0,true,true), "attach " + id)
	check(r.team[0].seals == ["rage","vampiric","echo"], "all tiers coexist")
	r.team[1] = unit("hamster", "donor", ["recovery","guardian","rebirth"])
	before = state(r)
	check(not r.drop_pet(1,0) and state(r) == before, "conflicting merge waits for choices")
	check(not r.drop_pet(1,0,{0:"rage"}) and state(r) == before, "partial choices never mutate pets")
	check(not r.drop_pet(1,0,{0:"thorns",1:"guardian",2:"echo"}) and state(r) == before, "unowned choice rejected")
	check(r.drop_pet(1,0,{0:"recovery",1:"vampiric",2:"echo"}), "all conflict choices commit atomically")
	check(r.team[0].copies == 2 and r.team[0].uid == "pet_1" and r.team[1].is_empty() and r.team[0].seals == ["recovery","vampiric","echo"] and r.inventory.is_empty(), "chosen Seals and target retained; losers consumed")
	r.team[1] = unit("hamster","third",["recovery"])
	check(r.drop_pet(1,0) and r.team[0].stars == 2, "identical Seal merges without conflict")
	r.team[2] = unit("duck","target",["opening_guard"])
	r.team[3] = unit("duck","source",["guardian","last_stand"])
	check(r.drop_pet(3,2) and r.team[2].seals == ["opening_guard","guardian","last_stand"], "nonconflicting Seals all retained")
	r.gold = 2
	r.offers[0] = {"type":"seal", "id":"rage", "tier":1, "price":3}
	before = state(r)
	check(not r.buy(0,4,true,true) and state(r) == before, "invalid unaffordable target no mutation")
	r.gold = 30
	before = state(r)
	check(not r.buy(0,4,true,true) and state(r) == before, "empty target no mutation")
	var path: String = "user://seal_test.json"
	r.shop_frozen = true
	check(r.save_run(path), "save Seals")
	check(other.load_run(path) and other.team == r.team and other.shop_frozen and other.shop_capacity() == 5, "three slots and expanding freeze round trip")
	r.roll_offers()
	other.roll_offers()
	check(r.offers == other.offers, "weighted RNG continuation exact")
	var snapshot: Dictionary = r.team_snapshot()
	check(snapshot.combat_ruleset_version == S.RULESET_VERSION and snapshot.formation.size() == 5 and snapshot.formation[0].seals == r.team[0].seals and snapshot.formation[0].position == 0, "future arena snapshot complete")
	snapshot.formation[0].seals[0] = "thorns"
	check(r.team[0].seals[0] == "recovery", "snapshot does not share mutable Seal slots")
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	legacy.version = 4
	legacy.offers = [{"type":"item","id":"sword","uid":"offer_500","price":3},{},{}]
	legacy.team[0].tool = "sword"
	legacy.team[0].accessory = "bell"
	legacy.inventory = ["shield"]
	var f: FileAccess = FileAccess.open(path,FileAccess.WRITE)
	f.store_string(JSON.stringify(legacy))
	f.close()
	var original: String = FileAccess.get_file_as_string(path)
	check(other.load_run(path) and other.gold == int(legacy.gold)+9 and other.team[0].seals == ["","",""] and other.team[0].tool == "", "v4 equipment refunded without arbitrary Seals")
	check(other.legacy_archive.original_save == JSON.parse_string(original) and FileAccess.get_file_as_string(path) == original, "complete original archived and original file unchanged on load")
	check(other.offers.size() == 5 and other.offers[0].type in ["pet","seal"] and other.offers[1].is_empty(), "legacy shop expands, equipment offer replaced, holes preserved")
	other.save_run(path)
	var refund_gold: int = other.gold
	check(r.load_run(path) and r.gold == refund_gold and r.legacy_archive == other.legacy_archive, "migration refund applied only once")
	var invalid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	invalid.team[0].seals = ["echo","",""]
	check(not R.valid_save(invalid), "wrong-tier save rejected")
	DirAccess.remove_absolute(path)
	# Complete progression driven by real combat results, including saved checkpoints.
	r.new_run(301)
	r.team[0] = unit("hamster","champion",["recovery","vampiric","echo"])
	r.team[0].bonus_atk = 100
	r.team[0].bonus_hp = 100
	for round_index in int(preload("res://scripts/data/data_repository.gd").balance("required_wins")):
		var result: Dictionary = B.new().simulate(r.team,C.ghost(r.wins,r.round_number,r.shop_level).team)
		check(result.result == "victory", "real combat victory round %d" % round_index)
		r.apply_result(result.result)
		r.save_run(path)
		check(other.load_run(path) and other.wins == round_index+1, "progress checkpoint %d" % round_index)
		if r.phase != "end": r.next_shop()
	check(r.wins == int(preload("res://scripts/data/data_repository.gd").balance("required_wins")) and r.phase == "end", "complete configured progression")
	r.new_run(302)
	r.team[0] = unit("bunny","loser")
	for round_index in 3:
		var result: Dictionary = B.new().simulate(r.team,[unit("turtle","opponent")])
		r.apply_result(result.result)
		if r.phase != "end": r.next_shop()
	check(r.hearts == 0 and r.phase == "end", "three actual combat defeats end run")
	DirAccess.remove_absolute(path)
	combat_tests()
	print("SEAL RESULTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)

func combat_tests() -> void:
	var sim: PetCombat = setup(unit("duck","a",["rage","berserker"]))
	var p: Dictionary = sim.teams[0][0]
	var enemy: Dictionary = sim.teams[1][0]
	sim.raw_damage(p,1,enemy,true)
	sim.on_hurt(p,enemy,true)
	check(p.atk == 7, "Duck + Rage + Berserker stack after surviving attack")
	sim.damage(p,1,enemy)
	check(p.atk == 8, "secondary damage triggers Duck but not attack-only Seals")
	sim = setup(unit("penguin","a",["thorns"]),unit("penguin","b",["thorns"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	sim.raw_damage(p,1,enemy,true)
	sim.on_hurt(p,enemy,true)
	check(p.hp == 5 and enemy.hp == 5, "Thorns retaliation exactly once; no recursion")
	sim = setup(unit("turtle","a",["opening_guard"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	check(sim.raw_damage(p,4,enemy,true) == 0 and p.hp == 8, "Turtle and Opening Guard block four")
	check(sim.raw_damage(p,3,enemy,true) == 3 and p.hp == 5, "Opening Guard consumed once")
	sim = setup(unit("penguin","a",["opening_guard"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	sim.damage(p,1,enemy)
	check(not p.used_guard and sim.raw_damage(p,3,enemy,true) == 1, "splash does not consume Opening Guard")
	sim = setup(unit("penguin","a",["recovery","healing_aura"]))
	p = sim.teams[0][0]
	p.hp = 2
	sim.after_attack(p,{},2)
	check(p.hp == 4, "Healing Aura adds one to Recovery")
	sim.after_attack(p,{},2)
	sim.after_attack(p,{},2)
	check(p.hp == 6, "healing capped at max")
	p.hp = 0
	sim.after_attack(p,{},2)
	check(p.hp == 0, "Recovery does not resurrect")
	sim = setup(unit("penguin","a",["vampiric"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	p.hp = 1
	enemy.hp = 3
	var effective: int = sim.raw_damage(enemy,100,p,true)
	sim.after_attack(p,{},effective)
	check(effective == 3 and p.hp == 2, "Vampiric uses effective damage, rounds up, no overkill heal")
	sim.after_attack(p,{},0)
	check(p.hp == 2, "zero damage grants no Vampiric heal")
	sim = setup(unit("penguin","a",["guardian"]))
	sim.teams[0].append_array(sim.clone_team([unit("duck","rear")],0))
	p = sim.teams[0][0]
	var rear: Dictionary = sim.teams[0][1]
	check(sim.intercept(p) == p and not p.used_guardian, "Guardian does not intercept itself")
	check(sim.intercept(rear) == p and p.used_guardian, "Guardian intercepts direct rear ally")
	check(sim.intercept(rear) == rear, "Guardian once per battle")
	p.used_guardian = false
	p.hp = 0
	check(sim.intercept(rear) == rear, "dead Guardian cannot intercept")
	sim = setup(unit("penguin","a",["echo"]),unit("turtle","b"))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	p.atk = 5
	enemy.first_hit = false
	sim.echo(p)
	check(enemy.hp == 5 and p.attacks == 1, "Echo half ATK rounds up")
	sim.echo(p)
	check(enemy.hp == 5 and p.attacks == 1, "Echo cannot recurse or repeat")
	sim = setup(unit("penguin","a",["rebirth"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	sim.raw_damage(p,99,enemy,true)
	sim.resolve_faints()
	check(p.hp == 3 and not p.fainted, "Rebirth rounds up forty percent max HP")
	sim.raw_damage(p,99,enemy,true)
	sim.resolve_faints()
	check(p.hp == 0 and p.fainted, "Rebirth only once")
	sim = setup(unit("penguin","a",["last_stand"]))
	p = sim.teams[0][0]
	enemy = sim.teams[1][0]
	check(sim.raw_damage(p,99,enemy,true) == 5 and p.hp == 1, "Last Stand prevents lethal hit")
	sim.damage(p,1,enemy)
	check(p.hp == 0, "Last Stand cannot repeat on secondary damage")
	sim = setup(unit("dragon","a",["chain_lightning"]))
	sim.teams[1].append_array(sim.clone_team([unit("penguin","rear")],1))
	rear = sim.teams[1][1]
	sim.after_attack(sim.teams[0][0],rear,3)
	check(rear.hp == 3, "Dragon splash and Chain Lightning combine")
	sim.after_attack(sim.teams[0][0],{},3)
	check(rear.hp == 3, "no Chain Lightning target means no extra damage")
	rear.hp = 1
	sim.teams[1].append_array(sim.clone_team([unit("penguin","third")],1))
	sim.after_attack(sim.teams[0][0],rear,3)
	check(rear.hp == 0 and sim.teams[1][2].hp == 4, "Chain Lightning retargets living rear after Dragon kills first rear")
	var raccoon: Dictionary = unit("raccoon","a",["opening_guard","guardian","last_stand"])
	var battle: Dictionary = B.new().simulate([raccoon],[unit("penguin","b")])
	check(battle.events[1].teams[0][0].atk == 6, "Raccoon counts equipped Seals")
