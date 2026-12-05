extends SceneTree
const Catalog = preload("res://scripts/core/catalog.gd")
const Run = preload("res://scripts/core/run_state.gd")
const Combat = preload("res://scripts/combat/combat.gd")
var checks: int = 0
var failures: int = 0

func check(ok: bool, title: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + title)

func _initialize() -> void:
	var r: PetRun = Run.new()
	r.new_run(44)
	r.gold = 100
	for i in 5:
		r.offers[0] = {"type":"pet", "id":["hamster", "penguin", "bunny", "duck", "cat"][i]}
		check(r.buy(0), "buy unique pet %d" % i)
	check(r.occupied().size() == 5 and r.gold == 85, "five occupied slots and exact price")
	var ids: Array = r.team.map(func(p: Dictionary) -> String: return p.uid)
	check(r.drop_pet(0, 3), "swap distinct pets")
	check(r.team[3].uid == ids[0] and r.team[0].uid == ids[3], "swap retains IDs and order")
	r.offers[0] = {"type":"pet", "id":"dragon"}
	var before: String = JSON.stringify(r.team)
	check(not r.buy(0) and r.gold == 85 and JSON.stringify(r.team) == before, "unrelated full-team purchase atomic rejection")
	r.offers[0] = {"type":"pet", "id":"hamster"}
	check(r.buy(0) and r.team[3].copies == 2 and r.team[3].stars == 1, "full-team duplicate accepted; two copies do not upgrade")
	r.offers[0] = {"type":"pet", "id":"hamster"}
	check(r.buy(0) and r.team[3].stars == 2 and r.team[3].copies == 3, "third copy upgrades full team")
	check(Catalog.attack(r.team[3]) == 5 and Catalog.health(r.team[3]) == 8, "hamster 5 ATK 8 HP")
	r.offers[0] = {"type":"pet", "id":"hamster"}
	var gold: int = r.gold
	check(r.buy(0) and r.gold == gold - 3 and r.team[3].copies == 4, "one-star purchase progresses two-star target")
	r.sell(4)
	check(r.drop_pet(0, 4) and r.team[0].is_empty() and r.team[4].uid == ids[3], "move to empty keeps the gap")
	r.offers[0] = {"type":"pet", "id":"turtle"}
	check(r.buy(0, 0, true), "offer into explicit empty slot")
	r.team[0].stars = 2
	r.team[0].copies = 3
	check(Catalog.attack(r.team[0]) == 3 and Catalog.health(r.team[0]) == 12, "turtle 3 ATK 12 HP")
	var dragon: Dictionary = Catalog.pet("dragon", "dragon")
	dragon.stars = 2
	dragon.copies = 3
	dragon.tool = "sword"
	dragon.bonus_atk = 1
	check(Catalog.attack(dragon) == 9 and Catalog.health(dragon) == 5, "dragon base ceil plus permanent bonus; legacy equipment inactive")
	r.new_run(7)
	r.gold = 100
	r.team = [Catalog.pet("hamster", "target", "sword", "shield"), {}, Catalog.pet("hamster", "source", "wand", "hat"), {}, {}]
	check(r.drop_pet(2, 0), "drag duplicate to merge")
	check(r.team[2].is_empty() and r.team[0].uid == "target" and r.team[0].copies == 2, "merge preserves target slot and identity")
	check(r.inventory.is_empty(), "no active equipment inventory")
	r.team[4] = Catalog.pet("hamster", "third")
	check(r.drop_pet(4, 0), "third copy dragged to target")
	check(Catalog.attack(r.team[0]) == 5 and Catalog.health(r.team[0]) == 8, "equipment applied after star scale")
	check(not r.equip_inventory(0, 0), "legacy inventory disabled")
	check(not r.unequip(0, "accessory"), "no unequip action")
	r.team[1] = Catalog.pet("duck", "duck")
	check(r.merge_error(r.team[0], r.team[1]) != "", "different types cannot merge")
	r.team[2] = Catalog.pet("hamster", "normal")
	before = JSON.stringify(r.team)
	r.team[2].stars = 2
	r.team[2].copies = 3
	before = JSON.stringify(r.team)
	check(not r.drop_pet(2, 0) and JSON.stringify(r.team) == before, "two-star source merge loses nothing")
	r.team[2].stars = 1
	r.team[3] = Catalog.pet("hamster", "stack")
	r.team[2].copies = 2
	r.team[3].copies = 2
	check(not r.drop_pet(2, 3), "four-copy stack rejected without consuming copies")
	r.gold = 2
	r.offers[0] = {"type":"pet", "id":"duck"}
	check(not r.buy(0, 1, true) and r.gold == 2 and r.team[1].copies == 1, "unaffordable dragged duplicate cannot bypass gold")
	r.offers[0] = {"type":"seal", "id":"rage", "tier":1}
	check(not r.buy(0, 1, true), "unaffordable equipment rejected")
	r.gold = 20
	check(not r.buy(0, 4, true) and r.gold == 20, "equipment cannot equip empty slot")
	check(r.buy(0, 1, true, true) and r.team[1].seals[0] == "rage" and r.gold == 17, "drag equipment purchase")
	var path: String = "user://team_upgrade_test.json"
	check(r.save_run(path), "save upgraded party")
	var loaded: PetRun = Run.new()
	check(loaded.load_run(path), "load upgraded party")
	check(loaded.team == r.team and loaded.inventory == r.inventory, "stars progress gaps equipment inventory persist")
	var old: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	old.version = 1
	old.offers = [{"type":"pet", "id":"cat"}, {}, {}]
	old.erase("inventory")
	old.team = [Catalog.pet("cat", "pet_40", "sword", "bell")]
	for p in old.team:
		for key in ["stars", "copies", "bonus_atk", "bonus_hp"]: p.erase(key)
	var f: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(old))
	f.close()
	check(loaded.load_run(path) and loaded.team.size() == 5 and loaded.team[0].stars == 1, "version one migrates to five slots")
	check(loaded.team[0].tool == "" and loaded.legacy_archive.original_save.team[0].tool == "sword" and loaded.next_id > 40, "migration preserves equipment and avoids ID collisions")
	check(JSON.parse_string(FileAccess.get_file_as_string(path)).version == 1, "loading does not rewrite original save")
	DirAccess.remove_absolute(path)
	var ghost: Dictionary = Catalog.ghost(5, 9)
	check(ghost.team.size() == 5 and ghost.team[0].stars == 2, "later ghost has five pets and upgrade")
	var sim: PetCombat = Combat.new()
	var team: Array = [dragon, Catalog.pet("turtle", "p1"), Catalog.pet("bunny", "p2"), Catalog.pet("penguin", "p3"), Catalog.pet("cat", "p4")]
	before = JSON.stringify(team)
	var battle: Dictionary = sim.simulate(team, ghost.team)
	check(battle.teams[0].size() == 5 and battle.teams[1].size() == 5, "five versus five simulation")
	check(JSON.stringify(team) == before, "temporary combat stats never alter originals")
	check(JSON.stringify(battle) == JSON.stringify(sim.simulate(team, ghost.team)), "upgraded battle remains deterministic")
	var front_ids: Array = []
	for event in battle.events:
		if event.type == "attack" and event.actor not in front_ids: front_ids.append(event.actor)
	check(front_ids.size() > 1, "frontline replaced after fainting")
	print("UPGRADE TEST RESULTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
