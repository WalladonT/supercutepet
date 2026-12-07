extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const C=preload("res://scripts/core/catalog.gd")
const B=preload("res://scripts/combat/combat.gd")
const Classes=preload("res://scripts/combat/pet_classes.gd")
const Effects=preload("res://scripts/combat/effect_registry.gd")
func _initialize():
 assert(R.load_disk())
 for count in [1,2,3,4,5]:
  var pets=[]
  for i in count:pets.append(C.pet("cat",str(i)))
  var original=pets.duplicate(true)
  var host=B.new()
  host.teams=[host.clone_team(pets,0),host.clone_team([C.pet("turtle","enemy")],1)]
  var hp=host.teams[0][0].max_hp
  Classes.apply_start(host)
  var bonus=4 if count>=4 else 2 if count>=2 else 0
  assert(host.teams[0][0].max_hp==hp+bonus and pets==original)
 var host=B.new()
 host.teams=[host.clone_team([C.pet("cat","cat"),C.pet("turtle","turtle")],0),[]]
 var atk=host.teams[0][0].atk
 var turtle=host.teams[0][1].atk
 assert(Effects.execute(host,host.teams[0][0],{}, {"type":"modify_stat","target":"all_allies","target_class":"mammal","parameters":{"attack":3,"health":0,"duration":"battle","scale":"fixed"}},"Class relic"))
 assert(host.teams[0][0].atk==atk+3 and host.teams[0][1].atk==turtle)
 var team=[C.pet("cat","a"),C.pet("hamster","b")]
 assert(B.new().simulate(team,team,{"seed":8})==B.new().simulate(team,team,{"seed":8}))
 print("PET CLASSES: highest tier, duplicates, temporary stats, class filtering and determinism PASS")
 quit()
