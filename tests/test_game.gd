extends SceneTree

const Catalog = preload("res://scripts/core/catalog.gd")
const Combat = preload("res://scripts/combat/combat.gd")
const Run = preload("res://scripts/core/run_state.gd")
var checks: int = 0
var failures: int = 0

func check(condition: bool, message: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		printerr("FAIL: " + message)

func pet(kind: String, id: String = "a", tool: String = "", accessory: String = "") -> Dictionary:
	return Catalog.pet(kind, id, tool, accessory)

func has_event(battle: Dictionary, text: String) -> bool:
	for event in battle.events:
		if text in event.message: return true
	return false

func _initialize() -> void:
	call_deferred("run_tests")

func run_tests() -> void:
	var sim: PetCombat = Combat.new()
	var battle: Dictionary = sim.simulate([pet("bunny")], [pet("bunny", "b")])
	check(battle.result == "draw", "simultaneous double knockout")
	check(battle.exchanges == 1, "both attack values captured before damage")
	check(battle.teams[0][0].hp == 0 and battle.teams[1][0].hp == 0, "both lethal attacks applied")
	var original: Array = [pet("hamster")]
	var before: String = JSON.stringify(original)
	battle = sim.simulate(original, [pet("turtle", "b")])
	check(JSON.stringify(original) == before, "combat never mutates persistent team")
	check(has_event(battle, "Hamster Hustle"), "hamster attack growth")
	check(battle.teams[0][0].atk > 3, "hamster actual attack changed")
	battle = sim.simulate([pet("penguin"), pet("bunny", "friend")], [pet("turtle", "b")])
	check(has_event(battle, "Penguin Pep Talk"), "penguin buffs friend behind")
	check(battle.teams[0][1].max_hp == 4, "penguin max HP buff")
	battle = sim.simulate([pet("bunny"), pet("hamster", "friend")], [pet("dragon", "b")])
	check(has_event(battle, "Bunny Farewell"), "bunny faint buff")
	check(battle.teams[0][1].atk >= 5, "bunny buffs surviving friend")
	battle = sim.simulate([pet("bunny"), pet("hamster", "friend")], [pet("dragon", "b"), pet("duck", "c")])
	check(battle.exchanges > 1, "new frontline takes over")
	battle = sim.simulate([pet("duck")], [pet("penguin", "b")])
	check(has_event(battle, "Brave Quack"), "duck surviving hurt buff")
	battle = sim.simulate([pet("turtle", "a", "", "shield")], [pet("bunny", "b")])
	var first_hit: Dictionary = {}
	for event in battle.events:
		if event.type == "hit":
			first_hit = event
			break
	check(first_hit.teams[0][0].hp == 8, "turtle and shield stack to block four")
	check(battle.teams[0][0].hp < 8, "first-hit reduction consumed")
	battle = sim.simulate([pet("cat", "a", "sword", "shield")], [pet("bunny", "b"), pet("duck", "c")])
	check(has_event(battle, "Cat Confidence"), "cat knockout buff")
	check(battle.teams[0][0].max_hp > 4, "cat increases maximum HP")
	battle = sim.simulate([pet("raccoon", "a", "sword", "bell")], [pet("turtle", "b")])
	check(battle.teams[0][0].atk == 8, "raccoon two items + sword + bell")
	check(battle.teams[0][0].max_hp == 6, "bell max HP")
	battle = sim.simulate([pet("dragon")], [pet("turtle", "b"), pet("duck", "c")])
	check(has_event(battle, "tiny flame"), "dragon splash")
	check(has_event(battle, "Brave Quack"), "splash triggers rear duck")
	battle = sim.simulate([pet("bunny", "a", "wand")], [pet("penguin", "b")])
	check(battle.result == "victory", "wand first attack adds actual damage")
	check(has_event(battle, "Magic Wand"), "wand trigger event")
	battle = sim.simulate([pet("turtle", "a", "glove")], [pet("turtle", "b")])
	check(has_event(battle, "Boxing Glove"), "second attack glove")
	check(battle.result == "victory", "glove damage changes result")
	battle = sim.simulate([pet("turtle", "a", "", "vest")], [pet("penguin", "b")])
	check(has_event(battle, "Spiky Vest"), "vest retaliation")
	# Spoon healing needs a damaged rear pet; Dragon supplies splash damage.
	battle = sim.simulate([pet("turtle", "a", "spoon", "shield"), pet("turtle", "friend", "", "hat")], [pet("dragon", "b", "", "shield"), pet("turtle", "c")])
	check(has_event(battle, "Wooden Spoon heals"), "spoon restores rear HP")
	check(has_event(battle, "Chef Hat"), "actual healing triggers chef hat")
	for event in battle.events:
		for line in event.teams:
			for p in line: check(p.hp <= p.max_hp, "healing never exceeds max HP")
	# Direct bounded-heal checks isolate no-op healing and resurrection rules.
	sim.teams = [sim.clone_team([pet("duck", "a", "", "hat")], 0), []]
	sim.events = []
	var patient: Dictionary = sim.teams[0][0]
	sim.heal(patient, 1)
	check(patient.atk == 3, "full HP does not trigger chef hat")
	patient.hp = 3
	sim.heal(patient, 20)
	check(patient.hp == 4 and patient.atk == 4, "bounded heal triggers hat once")
	patient.hp = 0
	sim.heal(patient, 1)
	check(patient.hp == 0, "healing cannot resurrect")
	var left: Array = [pet("penguin", "a", "spoon", "vest"), pet("raccoon", "b", "glove", "hat"), pet("dragon", "c", "wand", "bell")]
	var right: Array = Catalog.ghost(5, 4).team
	var one: Dictionary = sim.simulate(left, right)
	var two: Dictionary = sim.simulate(left, right)
	check(JSON.stringify(one) == JSON.stringify(two), "deterministic event stream and outcome")
	for wins in 10:
		var ghost: Dictionary = Catalog.ghost(wins, 6)
		check(ghost.team.size() <= 3, "ghost team capacity")
		for p in ghost.team:
			check(Catalog.PETS.has(p.kind), "legal ghost pet")
			check(p.tool == "" or Catalog.ITEMS[p.tool].slot == "tool", "legal ghost tool")
			check(p.accessory == "" or Catalog.ITEMS[p.accessory].slot == "accessory", "legal ghost accessory")
	var run: PetRun = Run.new()
	run.new_run(12345)
	check(run.gold == 10 and run.wins == 0 and run.hearts == 3 and run.team.is_empty(), "new run defaults")
	check(run.offers.size() == 3 and run.offers[0].type == "pet", "first shop recruits")
	check(run.buy(0, -1), "buy pet")
	check(run.gold == 7 and run.team.size() == 1, "pet purchase cost")
	check(not run.buy(0, 0), "sold offer cannot be purchased twice")
	run.offers[0] = {"type":"item", "id":"sword"}
	check(not run.buy(0, -1), "equipment needs selected pet")
	check(run.buy(0, 0) and run.team[0].tool == "sword", "equip tool")
	run.offers[0] = {"type":"item", "id":"wand"}
	check(run.buy(0, 0) and run.team[0].tool == "wand" and run.gold == 1, "replace destroys old item without refund")
	check(not run.buy(1, 0), "cannot overspend")
	check(run.reroll() and run.gold == 0, "reroll costs one")
	check(not run.reroll(), "reroll rejects insufficient gold")
	check(run.sell(0) and run.gold == 1 and run.team.is_empty(), "sell removes pet and equipment")
	run.new_run(555)
	for i in 3: check(run.buy(i, -1), "recruit three")
	run.gold = 10
	run.roll_offers()
	run.offers[0] = {"type":"pet", "id":"cat"}
	check(not run.buy(0, 0), "fourth pet rejected")
	var front_id: String = run.team[0].uid
	check(run.move_pet(0, 1) and run.team[1].uid == front_id, "rearrangement changes formation")
	check(not run.move_pet(0, -1), "rearrangement bounds")
	run.apply_result("draw")
	check(run.round_number == 2 and run.wins == 0 and run.hearts == 3, "draw advances round without cost")
	check(not run.buy(0, 0), "transactions rejected outside shop")
	run.next_shop()
	check(run.gold == 10 and run.phase == "shop", "round gold reset")
	run.apply_result("victory")
	check(run.wins == 1 and run.phase == "results", "win progression")
	run.apply_result("victory")
	check(run.wins == 1, "duplicate results ignored")
	run.next_shop()
	run.wins = 9
	run.apply_result("victory")
	check(run.wins == 10 and run.phase == "end", "10-win champion")
	run.new_run(123)
	run.buy(0, -1)
	for i in 3:
		run.apply_result("defeat")
		if i < 2: run.next_shop()
	check(run.hearts == 0 and run.phase == "end", "three losses end run")
	var save_path: String = "user://test_run.json"
	check(run.save_run(save_path), "save file written")
	var loaded: PetRun = Run.new()
	check(loaded.load_run(save_path), "save loads")
	check(loaded.team == run.team and loaded.offers == run.offers and loaded.hearts == run.hearts and loaded.phase == run.phase, "save state round trip")
	run.new_run(678)
	run.buy(0, 0)
	run.offers[0] = {"type":"item", "id":"shield"}
	run.buy(0, 0)
	run.save_run(save_path)
	loaded.load_run(save_path)
	check(loaded.team[0].accessory == "shield", "equipped item persists")
	run.roll_offers()
	loaded.roll_offers()
	check(run.offers == loaded.offers, "RNG continuation persists exactly")
	check(not loaded.load_run("user://missing_test_save.json"), "missing save safely rejected")
	var f: FileAccess = FileAccess.open(save_path, FileAccess.WRITE)
	f.store_string("{broken")
	f.close()
	check(not loaded.load_run(save_path), "corrupt JSON safely rejected")
	check(not Run.valid_save({"version":1}), "incomplete save rejected")
	DirAccess.remove_absolute(save_path)
	# Hundreds of valid loadouts exercise chained damage, faints and limits.
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 703
	for trial in 160:
		var sides: Array = [[], []]
		for side in 2:
			for i in 3:
				sides[side].append(pet(Catalog.PETS.keys()[rng.randi_range(0,7)], "%d_%d" % [side,i], ["", "sword", "wand", "spoon", "glove"][rng.randi_range(0,4)], ["", "shield", "bell", "vest", "hat"][rng.randi_range(0,4)]))
		var result: Dictionary = sim.simulate(sides[0], sides[1])
		check(result.exchanges <= 100 and result.result in ["victory", "draw", "defeat"], "random valid battle terminates")
	print("TEST RESULTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
