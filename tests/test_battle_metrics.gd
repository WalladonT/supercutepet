extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const C=preload("res://scripts/core/catalog.gd")
const B=preload("res://scripts/combat/combat.gd")
func _initialize():
 assert(R.load_disk())
 var b=B.new()
 b.teams=[b.clone_team([C.pet("cat","a")],0),b.clone_team([C.pet("hamster","b")],1)]
 var a=b.teams[0][0]
 var enemy=b.teams[1][0]
 var hp=enemy.hp
 b.raw_damage(enemy,999,a)
 assert(a.damage_dealt==hp and enemy.damage_taken==hp)
 a.hp-=1
 b.heal(a,999,a,"test")
 assert(a.healing_done==1)
 b.heal(a,999,a,"test")
 assert(a.healing_done==1)
 print("BATTLE METRICS: actual HP damage, overkill exclusion and effective healing PASS")
 quit()
