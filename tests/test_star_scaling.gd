extends SceneTree
const Repo = preload("res://scripts/data/data_repository.gd")
const Scaling = preload("res://scripts/combat/ability_scaling.gd")
const V = preload("res://scripts/data/data_validator.gd")
const C = preload("res://scripts/core/catalog.gd")
const B = preload("res://scripts/combat/combat.gd")
const Run = preload("res://scripts/core/run_state.gd")
const Info = preload("res://scripts/ui/hover_info.gd")
var checks := 0
var failures := 0
func check(ok: bool, label: String) -> void:
	checks += 1
	if not ok: failures+=1; printerr("FAIL: "+label)
func pet(kind: String, stars: int, uid: String) -> Dictionary:
	var p:=C.pet(kind,uid)
	p.stars=stars; p.copies=[1,3,6][stars-1]
	return p
func setup(kind: String, stars: int) -> PetCombat:
	var sim:=B.new()
	sim.teams=[sim.clone_team([pet(kind,stars,"caster"),pet("hamster",1,"friend")],0),sim.clone_team([pet("penguin",1,"enemy"),pet("penguin",1,"splash")],1)]
	return sim
func _initialize() -> void:
	check(Repo.load_disk(),"current data validates")
	var canonical:=Repo.documents.duplicate(true)
	for stars in [1,2,3]:
		var h:=pet("hamster",stars,"h")
		check(C.attack(h)==3 and C.health(h)==5,"permanent stats independent of skill star %d" % stars)
		h.bonus_atk=4; h.bonus_hp=7
		check(C.attack(h)==3+4 and C.health(h)==5+7,"permanent modifiers not multiplied")
		for kind in C.PETS:
			var sim:=setup(kind,stars)
			var p: Dictionary=sim.teams[0][0]
			var friend: Dictionary=sim.teams[0][1]
			var atk: int=p.atk; var hp: int=p.hp
			match kind:
				"hamster":
					sim.executor.dispatch(sim,"after_attack",p)
					check(p.atk==atk+stars,"Hamster magnitude")
					sim.executor.dispatch(sim,"after_attack",p)
					check(p.atk==atk+2*stars,"repeated triggers do not double-scale")
				"penguin":
					var fa: int=friend.atk; var fh: int=friend.hp
					sim.executor.dispatch(sim,"battle_start",p)
					check(friend.atk==fa+stars and friend.hp==fh+stars,"Penguin uses caster stars for both parameters")
				"bunny":
					p.hp=0; var fa: int=friend.atk
					sim.executor.dispatch(sim,"on_faint",p)
					check(friend.atk==fa+2*stars,"Bunny faint buff")
				"duck":
					sim.on_hurt(p,sim.teams[1][0],true,1)
					check(p.atk==atk+stars,"Duck survivor buff")
				"turtle":
					p.hp=100; p.max_hp=100
					check(sim.raw_damage(p,10,sim.teams[1][0],true)==10-2*stars,"Turtle damage reduction")
					check(sim.raw_damage(p,10,sim.teams[1][0],true)==10,"Turtle first-hit limit unchanged")
				"cat":
					sim.executor.dispatch(sim,"after_enemy_faint",p,{"killer":p})
					check(p.atk==atk+stars and p.hp==hp+stars,"Cat ATK and HP")
				"raccoon":
					p.seals=["rage","guardian",""]
					sim.executor.dispatch(sim,"battle_start",p)
					check(p.atk==atk+2*stars,"Raccoon per-Seal bonus scales once")
				"dragon":
					var target: Dictionary=sim.teams[1][1]; var before: int=target.hp
					sim.after_attack(p,target,1,sim.teams[1][0])
					check(target.hp==before-stars,"Dragon preserves base 1 damage, scales by stars")
			check("%s" % kind != "" and Info.pet(p).contains(Scaling.describe(Repo.table("abilities")[C.PETS[kind].abilities[0]],stars)),"tooltip uses shared description")
		# Seal effects remain independent of the owner's star count.
		var sim:=setup("hamster",stars); var p: Dictionary=sim.teams[0][0]
		p.seals=["rage","",""]; var before: int=p.atk
		sim.on_hurt(p,sim.teams[1][0],true,1)
		check(p.atk==before+1,"Rage Seal stays +1")
		sim.after_attack(p,{},1)
		check(p.atk==before+1+stars,"innate and Seal use distinct ownership")
	# A one-star caster cannot borrow its three-star target's multiplier.
	var sim:=setup("penguin",1); sim.teams[0][1].stars=3
	var before: int=sim.teams[0][1].atk
	sim.executor.dispatch(sim,"battle_start",sim.teams[0][0])
	check(sim.teams[0][1].atk==before+1,"target stars never scale caster effect")
	var effect: Dictionary={"type":"heal","target":"self","parameters":{"amount":2,"damage_ratio":0.25},"scaling":{"amount":{"mode":"multiply"}}}
	for stars in [1,2,3]:
		var resolved:=Scaling.resolve(effect,stars)
		check(resolved.parameters.amount==2*stars and resolved.parameters.damage_ratio==0.25,"healing amount scales, ratio does not")
		check(Scaling.resolve(effect,stars,"seal").parameters.amount==2,"Seal source bypasses even explicit scaling")
		check(Scaling.resolve(effect,stars,"relic").parameters.amount==2,"reserved non-innate source remains unscaled")
		var d:=canonical.duplicate(true)
		d.abilities.items[0].effects=[effect]
		check(Repo.install(d),"data-defined healing accepted")
		sim=setup("hamster",stars); var p: Dictionary=sim.teams[0][0]
		p.hp=1; p.max_hp=100
		sim.after_attack(p,{},3)
		check(p.hp==1+2*stars+1,"runtime heal rounds fractional damage upward")
		effect.parameters.damage_ratio=0.25
		# Innate retaliation reuses the existing effect implementation.
		d.abilities.items[0].effects=[{"type":"retaliate","target":"attacker","parameters":{"amount":2},"scaling":{"amount":{"mode":"multiply"}}}]
		d.abilities.items[0].trigger="after_survive_damage"
		check(Repo.install(d),"data-defined retaliation accepted")
		sim=setup("hamster",stars); var enemy: Dictionary=sim.teams[1][0]
		enemy.hp=100; enemy.max_hp=100
		sim.on_hurt(sim.teams[0][0],enemy,true,1)
		check(enemy.hp==100-2*stars,"runtime retaliation scales")
	Repo.install(canonical)
	var custom:=effect.duplicate(true)
	custom.scaling.amount={"mode":"custom","values":{"1":1,"2":3,"3":5}}
	check(Scaling.resolve(custom,3).parameters.amount==5,"custom star values")
	custom.scaling.amount={"mode":"none"}
	check(Scaling.resolve(custom,3).parameters.amount==2,"explicit opt out")
	custom.erase("scaling")
	check(Scaling.resolve(custom,3).parameters==custom.parameters,"absent metadata preserves legacy behavior")
	custom.parameters.chance=0.2; custom.parameters.duration=2
	check(Scaling.resolve(custom,3).parameters.chance==0.2 and Scaling.resolve(custom,3).parameters.duration==2,"unmarked numeric fields never scale")
	check(effect.parameters.amount==2 and Repo.documents==canonical,"execution never mutates base data")
	# Shared definition is independently innate and Seal-owned, with independent limits.
	var d:=canonical.duplicate(true)
	d.seals.items[0].abilities=["hamster_ability"]
	d.abilities.items[0].limits.times_per_battle=1
	check(Repo.install(d),"shared ability source configuration")
	sim=setup("hamster",3); var p: Dictionary=sim.teams[0][0]; p.seals=["rage","",""]; before=p.atk
	sim.after_attack(p,{},1); sim.after_attack(p,{},1)
	check(p.atk==before+3+1,"shared definition executes scaled innate and unscaled Seal once each")
	Repo.install(canonical)
	# Invalid metadata and custom bounds fail before execution.
	for star in [1,2,3]:
		sim=setup("hamster",star); p=sim.teams[0][0]
		p.seals=["","","rebirth"]; p.hp=0
		sim.executor.dispatch(sim,"before_faint",p)
		check(p.hp==ceili(p.max_hp*0.4),"revival percentage stays 40 percent")
		p.hp=0
		sim.executor.dispatch(sim,"before_faint",p)
		check(p.hp==0,"three-star pets still revive only once")
		sim=setup("hamster",star); p=sim.teams[0][0]
		p.seals=["","","echo"]; sim.teams[1][0].hp=100; sim.teams[1][0].max_hp=100
		sim.echo(p); sim.echo(p)
		check(p.attacks==1,"extra attack count and activation limit do not scale")
	custom=effect.duplicate(true)
	custom.scaling.damage_ratio={"mode":"custom","values":{"1":0.25,"2":0.5,"3":0.75}}
	check(Scaling.resolve(custom,3).parameters.damage_ratio==0.75,"percentage can explicitly opt into custom scaling")
	for rule in [{"mode":"unknown"},{"mode":"custom"},{"mode":"custom","values":{"1":1,"2":2.5,"3":3}},{"mode":"custom","values":{"1":1,"2":-1,"3":3}}]:
		d=canonical.duplicate(true); d.abilities.items[0].effects[0].scaling.attack=rule
		check(not V.validate(d).errors.is_empty(),"reject malformed/out-of-range scaling")
	d=canonical.duplicate(true); d.abilities.items[0].effects[0].scaling.duration={"mode":"multiply"}
	check(not V.validate(d).errors.is_empty(),"reject scaling non-numeric parameter")
	var run:=Run.new(); run.new_run(44); run.team[0]=pet("hamster",3,"pet_1")
	check(run.save_run("user://star_scaling.json"),"save stars without derived effects")
	var restored:=Run.new(); check(restored.load_run("user://star_scaling.json"),"load existing format")
	check(Info.pet(restored.team[0]).contains("+3 ATK") and not restored.team[0].has("abilities"),"derive restored skills from current definition")
	print("STAR SCALING: %d checks, %d failures" % [checks,failures])
	quit(1 if failures else 0)
