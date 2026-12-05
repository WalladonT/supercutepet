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

func advance(run: PetRun) -> void:
	run.apply_result("draw")
	run.next_shop()

func write_data(path: String, data: Dictionary) -> void:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	file.store_string(JSON.stringify(data))
	file.close()

func _initialize() -> void:
	preload("res://tests/legacy_shop_fixture.gd").install()
	var r: PetRun = Run.new()
	r.new_run(88)
	r.team[0] = Catalog.pet("duck", "pet_900")
	check(r.shop_level == 1 and r.upgrade_cost() == 8, "start Level 1 at 8 gold")
	for cost in [8, 6, 4, 2, 2, 2]:
		check(r.upgrade_cost() == cost, "price decreases two per round, floors at two")
		advance(r)
	var original_offers: Array = r.offers.duplicate(true)
	check(r.upgrade_shop() and r.shop_level == 2 and r.gold == 8, "discounted Level 2 charges exactly two")
	check(r.upgrade_cost() == 14 and r.upgrade_available_round == r.round_number, "Level 3 discount starts fresh")
	check(r.offers.slice(0, 3) == original_offers and r.offers.size() == 4, "upgrade does not replace current offers")
	r.gold = 100
	check(not r.upgrade_shop() and r.gold == 100, "one upgrade per phase even with enough gold")
	var level_two_round: int = r.round_number
	advance(r)
	check(r.upgrade_cost() == 12 and r.gold == 10, "new tier discount falls two, income resets")
	check(not r.upgrade_shop() and r.gold == 10, "insufficient funds leaves state intact")
	advance(r)
	check(r.upgrade_cost() == 10 and r.upgrade_shop() and r.gold == 0 and r.shop_level == 3, "Level 3 purchase")
	check(r.upgrade_available_round == level_two_round+2 and r.upgrade_cost() == 0, "max level state")
	check(not r.upgrade_shop() and r.shop_level == 3, "cannot upgrade beyond maximum")
	r.apply_result("defeat")
	check(r.shop_level == 3 and r.hearts == 2, "loss preserves shop level")
	check(not r.toggle_freeze() and not r.reroll(), "shop actions rejected during results")
	r.next_shop()
	check(r.gold == 10, "gold does not carry")

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8812
	for level in [1, 2, 3]:
		var counts: Dictionary = {"Common":0, "Rare":0, "Epic":0}
		var invalid: int = 0
		for i in 12000:
			var kind: String = Catalog.roll_pet(rng, level)
			var pet: Dictionary = Catalog.PETS[kind]
			counts[pet.rarity] += 1
			if pet.min_shop_level > level: invalid += 1
		check(invalid == 0, "all weighted pets eligible at level %d" % level)
		for rarity in counts:
			var observed: float = float(counts[rarity]) / 12000.0
			var expected: float = Catalog.RARITY_WEIGHTS[level][rarity] / 100.0
			check(absf(observed-expected) < 0.02, "level %d %s weight tolerance" % [level, rarity])
	# An empty eligible category is removed before normalization.
	var roster: Dictionary = Catalog.PETS.duplicate(true)
	roster.turtle.weight = 0.0
	roster.dragon.weight = 0.0
	var excluded: bool = true
	for i in 100:
		if Catalog.PETS[Catalog.roll_pet(rng, 3, roster)].rarity == "Epic": excluded = false
	check(excluded, "unavailable rarity category never generated")
	roster.turtle.weight = 1.0
	roster.dragon.weight = 1.0
	roster.hamster.weight = 100.0
	var hamsters: int = 0
	for i in 1000:
		if Catalog.roll_pet(rng, 1, roster) == "hamster": hamsters += 1
	check(hamsters > 900, "individual appearance weights applied within category")
	roster.hamster.weight = 1.0

	r.new_run(56)
	check(r.offers.all(func(o: Dictionary) -> bool: return o.rarity == "Common" if o.type == "pet" else o.tier == 1), "starting offers Common only")
	r.team[0] = Catalog.pet("hamster", "pet_1")
	r.next_id = 2
	var frozen: Array = r.offers.duplicate(true)
	var rng_state: int = r.rng.state
	check(r.toggle_freeze() and r.shop_frozen and r.gold == 10, "freeze is free")
	check(not r.reroll() and r.rng.state == rng_state and r.offers == frozen and r.gold == 10, "frozen reroll changes nothing including RNG")
	check(r.toggle_freeze() and not r.shop_frozen, "unfreeze")
	check(r.reroll() and r.gold == 9, "reroll after unfreeze")
	r.gold = 10
	r.offers = frozen.duplicate(true)
	r.toggle_freeze()
	check(r.buy(0, -1 if r.offers[0].type == "pet" else 0, false, true) and r.gold == 7 and r.offers[0].is_empty(), "buy frozen offer leaves empty slot")
	var consumed_id: String = frozen[0].uid
	var path: String = "user://shop_progression_test.json"
	check(r.save_run(path), "frozen shop saved")
	var loaded: PetRun = Run.new()
	check(loaded.load_run(path) and loaded.shop_frozen and loaded.offers == r.offers, "reload keeps freeze and purchased hole")
	loaded.apply_result("draw")
	loaded.save_run(path)
	var resumed: PetRun = Run.new()
	check(resumed.load_run(path) and resumed.phase == "results" and resumed.shop_frozen, "freeze survives results checkpoint")
	resumed.next_shop()
	check(not resumed.shop_frozen and resumed.gold == 10, "freeze consumed once")
	check(resumed.offers[1] == frozen[1] and resumed.offers[2] == frozen[2], "unsold identities prices and rarity survive exactly")
	check(resumed.offers[0].uid != consumed_id and resumed.offers[0].price == 3, "consumed offer cannot reappear as same identity")
	var filled: Array = resumed.offers.duplicate(true)
	resumed.next_shop()
	check(resumed.offers == filled, "duplicate next_shop cannot duplicate or refill offers")
	advance(resumed)
	check(resumed.offers != filled, "unfrozen following round refreshes")
	# Frozen upgrades retain old offers but fill holes from the current tier.
	r.new_run(989)
	r.team[0] = Catalog.pet("duck", "a")
	r.gold = 100
	r.toggle_freeze()
	var kept: Dictionary = r.offers[2].duplicate(true)
	r.buy(0, -1 if r.offers[0].type == "pet" else 0, false, true)
	check(r.upgrade_shop(), "upgrade frozen shop")
	check(r.offers[2] == kept and r.offers[0].is_empty(), "freeze and upgrade do not regenerate offers")
	advance(r)
	check(r.shop_level == 2 and r.offers[2] == kept and not r.offers[0].is_empty(), "new level fills holes and retains old offers")
	check(Catalog.PETS[r.offers[0].id].min_shop_level <= 2 if r.offers[0].type == "pet" else true, "refill obeys new tier")
	r.save_run(path)
	loaded.load_run(path)
	check(loaded.shop_level == r.shop_level and loaded.upgrade_cost() == r.upgrade_cost() and loaded.last_upgrade_round == r.last_upgrade_round, "discount schedule and upgrade guard persist")
	r.reroll()
	loaded.reroll()
	check(r.offers == loaded.offers, "weighted RNG and next offer ID resume exactly")

	# Six base copies: first three create two stars; next three are one-star donors.
	r.new_run(32)
	r.gold = 100
	for i in 3:
		r.offers[0] = {"type":"pet", "id":"hamster", "price":3}
		check(r.buy(0, 0, true), "buy first three base copies")
	check(r.team[0].stars == 2 and r.team[0].copies == 3, "three base copies create two-star pet")
	r.team[0].tool = "sword"
	r.team[1] = Catalog.pet("hamster", "fourth", "wand", "hat")
	r.team[2] = Catalog.pet("hamster", "fifth", "", "shield")
	var target_uid: String = r.team[0].uid
	check(r.drop_pet(1, 0) and r.team[0].stars == 2 and r.team[0].copies == 4, "fourth one-star copy adds 1/3 progress")
	check(r.team[1].is_empty() and r.team[0].uid == target_uid, "target identity and position retained")
	r.save_run(path)
	loaded.load_run(path)
	check(loaded.team[0].stars == 2 and loaded.team[0].copies == 4 and loaded.inventory.is_empty(), "partial second-tier merge and gear survive save/load")
	check(loaded.drop_pet(2, 0) and loaded.team[0].stars == 2 and loaded.team[0].copies == 5, "fifth base copy remains two-star")
	loaded.offers[0] = {"type":"pet", "id":"hamster", "price":3}
	check(loaded.buy(0, 0, true) and loaded.team[0].stars == 3 and loaded.team[0].copies == 6, "sixth base copy produces three-star")
	check(loaded.inventory.is_empty(), "second-tier merging conserves all equipment")
	check(Catalog.scaled_base(loaded.team[0], "atk") == 7 and Catalog.health(loaded.team[0]) == 12 and Catalog.attack(loaded.team[0]) == 7, "2.25x original base rounding before equipment")
	loaded.team[1] = Catalog.pet("hamster", "blocked")
	var before: String = JSON.stringify(loaded.team)
	check(not loaded.drop_pet(1, 0) and JSON.stringify(loaded.team) == before, "three-star cap rejects atomically")
	loaded.team[1].stars = 2
	loaded.team[1].copies = 3
	loaded.team[2] = Catalog.pet("hamster", "another_two")
	loaded.team[2].stars = 2
	loaded.team[2].copies = 3
	check(not loaded.drop_pet(1, 2), "two-star donors rejected")
	loaded.save_run(path)
	check(r.load_run(path) and r.team == loaded.team, "three-star save round trip")
	var clone: Array = Combat.new().clone_team([loaded.team[0]], 0)
	clone[0].atk += 100
	clone[0].hp += 100
	check(Catalog.attack(loaded.team[0]) == 7 and Catalog.health(loaded.team[0]) == 12, "battle buffs do not leak into permanent stats")
	# Old v2 keeps its two-star pet and maps old completed copies=3 to tier progress=1.
	var legacy: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	legacy.version = 2
	legacy.team = [Catalog.pet("hamster", "pet_55", "sword", "bell")]
	legacy.team[0].stars = 2
	legacy.team[0].copies = 3
	legacy.team[0].erase("rarity")
	for key in ["shop_level", "upgrade_available_round", "last_upgrade_round", "shop_frozen", "next_offer_id"]: legacy.erase(key)
	legacy.offers = [{"type":"pet", "id":"dragon"}, {}, {"type":"item", "id":"hat"}]
	legacy.round = 7
	write_data(path, legacy)
	var legacy_bytes: String = FileAccess.get_file_as_string(path)
	check(loaded.load_run(path) and loaded.shop_level == 1 and loaded.upgrade_cost() == 8, "v2 migration defaults to Level 1 with fresh schedule")
	check(loaded.team[0].stars == 2 and loaded.team[0].copies == 3 and Catalog.attack(loaded.team[0]) == 5 and loaded.legacy_archive.original_save.team[0].tool == "sword", "v2 base stats preserved and sword archived")
	check(loaded.offers[0].id == "dragon" and loaded.offers[0].rarity == "Epic", "migration retains old offers even if currently locked")
	check(FileAccess.get_file_as_string(path) == legacy_bytes, "loading never rewrites original save")
	loaded.save_run(path)
	var invalid: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	invalid.team[0].stars = 3
	invalid.team[0].copies = 2
	check(not Run.valid_save(invalid), "invalid max-tier progress rejected")
	var previous: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(path))
	previous.version = 3
	previous.offers = [{"type":"pet", "id":"duck", "uid":"offer_1", "price":3, "rarity":"Common"}, {}, {}]
	previous.team[0].stars = 2
	previous.team[0].copies = 2
	write_data(path, previous)
	check(loaded.load_run(path) and loaded.team[0].stars == 3 and loaded.team[0].copies == 6, "v3 two equivalent two-star copies preserve six invested base copies")
	previous.team[0].copies = 1
	write_data(path, previous)
	check(loaded.load_run(path) and loaded.team[0].stars == 2 and loaded.team[0].copies == 3, "v3 normal two-star migrates to three base copies")
	DirAccess.remove_absolute(path)
	for level in [1, 2, 3]:
		var ghost: Dictionary = Catalog.ghost(9, 12, level)
		check(ghost.team[0].stars == 3 and ghost.team.size() == 5, "late ghost supports three-star unit")
		check(ghost.team.all(func(p: Dictionary) -> bool: return Catalog.PETS[p.kind].min_shop_level <= level), "ghost obeys shop availability")
		for p in ghost.team:
			check(Catalog.scaled_base(p, "atk") == ceili(Catalog.PETS[p.kind].atk * pow(1.5, p.stars-1)), "ghost uses player star formula")
	print("SHOP PROGRESSION RESULTS: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
