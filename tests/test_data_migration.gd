extends SceneTree
const R = preload("res://scripts/data/data_repository.gd")
const B = preload("res://scripts/combat/combat.gd")
var failures: int = 0
func _initialize() -> void:
	# This fixture describes the pre-scaling ruleset. Exercise absent-metadata
	# compatibility; intentional upgraded innate changes are tested separately.
	R.load_disk()
	var legacy: Dictionary = R.documents.duplicate(true)
	# Historical fixtures predate team class bonuses.
	for definition in legacy.balance.get("pet_classes",[]): definition.enabled=false
	for ability in legacy.abilities.items:
		for effect in ability.effects: effect.erase("scaling")
	if not R.install(legacy):
		printerr(R.errors)
		quit(1)
		return
	var cases: Array = R.normalize(JSON.parse_string(FileAccess.get_file_as_string("res://tests/fixtures/combat_migration.json")))
	for i in cases.size():
		var c: Dictionary = cases[i]
		# Materialize legacy permanent stats before exercising unchanged battle rules.
		for line in c.teams:
			for pet in line:
				pet.permanent_atk=ceili(R.table("pets")[pet.kind].atk*pow(1.5,int(pet.stars)-1))
				pet.permanent_hp=ceili(R.table("pets")[pet.kind].hp*pow(1.5,int(pet.stars)-1))
		var battle: Dictionary = B.new().simulate(c.teams[0],c.teams[1])
		var state: Array = []
		for line in battle.teams:
			for p in line: state.append([p.uid,p.atk,p.hp,p.max_hp,p.attacks])
		var attacks: Array = []
		for e in battle.events:
			if e.type=="attack": attacks.append([e.actor,e.target])
		if battle.result != c.result or battle.exchanges != c.exchanges or state != c.state or attacks != c.attacks:
			failures += 1
			printerr("Migration mismatch %d: %s/%s, exchanges %d/%d" % [i,battle.result,c.result,battle.exchanges,c.exchanges])
			if failures == 1: printerr([state,c.state])
	print("MIGRATION: %d battles, %d mismatches" % [cases.size(),failures])
	quit(1 if failures else 0)
