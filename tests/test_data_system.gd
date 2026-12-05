extends SceneTree
const Repo = preload("res://scripts/data/data_repository.gd")
const V = preload("res://scripts/data/data_validator.gd")
const C = preload("res://scripts/core/catalog.gd")
const R = preload("res://scripts/core/chaos_run.gd")
const B = preload("res://scripts/combat/combat.gd")
var checks := 0
var failures := 0
var original: Dictionary
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		printerr("FAIL: " + label)
func invalid(bundle: Dictionary, label: String) -> void:
	check(not V.validate(bundle).errors.is_empty(), label)
func _initialize() -> void:
	check(Repo.load_disk(), "canonical files validate")
	original = Repo.documents.duplicate(true)
	check(C.PETS.size()==8 and Repo.table("seals").size()==12, "all migrated content")
	var d := original.duplicate(true)
	d.pets.items[0].atk = 17
	check(Repo.install(d), "stat edit accepted")
	check(C.attack(C.pet("hamster","p"))==17, "stat edit reaches game")
	var p := C.pet("hamster","p")
	p.stars=3
	check(C.attack(p)==17, "stars do not recalculate permanent stats")
	check(not Repo.documents.pets.items[0].has("ability"), "compiled descriptions never pollute canonical data")
	d = original.duplicate(true)
	for a in d.abilities.items:
		if a.id=="rage_ability": a.effects[0].parameters.attack=7
	check(Repo.install(d), "Seal parameter edit accepted")
	var sim := B.new()
	p=C.pet("penguin","p"); p.seals[0]="rage"
	sim.teams=[sim.clone_team([p],0),sim.clone_team([C.pet("penguin","e")],1)]
	var before: int=sim.teams[0][0].atk
	sim.on_hurt(sim.teams[0][0],sim.teams[1][0],true,1)
	check(sim.teams[0][0].atk==before+7, "Seal loaded parameter changes behavior")
	d=original.duplicate(true)
	var ability: Dictionary=d.abilities.items[0].duplicate(true)
	ability.id="test_growth"; ability.name="Test Growth"; ability.trigger="battle_start"; ability.conditions=[]
	ability.effects[0].parameters.attack=4
	ability.limits={"times_per_battle":1,"times_per_exchange":null}
	d.abilities.items.append(ability)
	var pet: Dictionary=d.pets.items[0].duplicate(true)
	pet.id="test_pet"; pet.abilities=["test_growth"]; pet.weight=1000
	d.pets.items.append(pet)
	var seal: Dictionary=d.seals.items[0].duplicate(true)
	seal.id="test_seal"; seal.abilities=["test_growth"]; seal.weight=1000
	d.seals.items.append(seal)
	check(Repo.install(d), "new pet, Seal and reusable ability accepted without GDScript")
	var run := R.new(); run.new_run(42)
	var seen_pet:=false; var seen_seal:=false
	for i in 100:
		var offer:=run.make_offer()
		seen_pet=seen_pet or offer.id=="test_pet"
		seen_seal=seen_seal or offer.id=="test_seal"
	check(seen_pet and seen_seal,"new content appears in loaded shop pools")
	sim=B.new(); p=C.pet("test_pet","new")
	sim.teams=[sim.clone_team([p],0),sim.clone_team([C.pet("duck","e")],1)]
	before=sim.teams[0][0].atk
	sim.executor.dispatch(sim,"battle_start",sim.teams[0][0])
	sim.executor.dispatch(sim,"battle_start",sim.teams[0][0])
	check(sim.teams[0][0].atk==before+4,"registered effect works, once-per-battle limit respected")
	# Shop hooks use the same executor and persist permanent bonuses.
	ability.trigger="pet_purchased"; ability.effects[0].parameters.duration="permanent"
	d.abilities.items[-1]=ability
	check(Repo.install(d),"shop-phase ability accepted")
	run=R.new(); run.new_run(10); run.team[0]=C.pet("test_pet","pet_1")
	run.shop_event("pet_purchased",run.team[0])
	check(run.team[0].bonus_atk==4,"shop hook adds permanent bonus")
	check(run.save_run("user://data_test.json"),"new IDs save")
	var restored:=R.new()
	check(restored.load_run("user://data_test.json") and restored.team[0]==run.team[0],"new IDs and bonuses load")
	# Retain old offers when a designer expands the configured capacity.
	d.shop.offer_counts[0]=mini(4,int(d.shop.offer_counts[1]))
	check(Repo.install(d),"capacity edit validates")
	check(restored.save_run("user://data_test.json") and R.new().load_run("user://data_test.json"),"old offers remain loadable after capacity change")
	# Invalid inputs must produce field errors, not script crashes.
	for name in Repo.FILES:
		d=original.duplicate(true); d[name]=null; invalid(d,"missing "+name)
	for name in ["pets","seals","abilities","triggers","effects","ghosts"]:
		d=original.duplicate(true); d[name].items=[null]; invalid(d,"malformed "+name+" item")
	d=original.duplicate(true); d.pets.items.append(d.pets.items[0]); invalid(d,"duplicate ID")
	d=original.duplicate(true); d.pets.items[0].abilities=["missing"]; invalid(d,"unknown ability")
	d=original.duplicate(true); d.pets.items[0].sprite="res://../secret.png"; invalid(d,"asset traversal")
	d=original.duplicate(true); d.pets.items[0].hp=-1; invalid(d,"negative HP")
	d=original.duplicate(true); d.seals.items[0].tier=4; invalid(d,"invalid Seal tier")
	d=original.duplicate(true); d.abilities.items[0].trigger="invented"; invalid(d,"unknown trigger")
	d=original.duplicate(true); d.abilities.items[0].effects[0].type="eval"; invalid(d,"unknown effect")
	d=original.duplicate(true); d.abilities.items[0].effects[0].target="invented"; invalid(d,"unknown target")
	d=original.duplicate(true); d.abilities.items[0].effects[0].parameters.attack="code"; invalid(d,"wrong parameter type")
	d=original.duplicate(true); d.abilities.items[0].limits.times_per_battle=0; invalid(d,"invalid limit")
	d=original.duplicate(true); d.shop.category_weights.pet=80; invalid(d,"invalid probability sum")
	d=original.duplicate(true); d.balance.star_copy_thresholds=[1,3,2]; invalid(d,"invalid star thresholds")
	check(Repo.install(original),"restore original in-memory configuration")
	print("DATA SYSTEM: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
