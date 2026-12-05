extends SceneTree
var game: Control
func _initialize() -> void: call_deferred("test")
func drag(source: int,target: int) -> void:
 var zone: Control=game.drop_zones[source]
 var destination: Vector2=game.drop_zones[target].get_global_rect().get_center()
 zone.force_drag({"source":"team","index":source},Control.new())
 var motion:=InputEventMouseMotion.new()
 motion.position=destination
 motion.global_position=destination
 motion.button_mask=MOUSE_BUTTON_MASK_LEFT
 root.push_input(motion,true)
 await process_frame
 var release:=InputEventMouseButton.new()
 release.position=destination
 release.button_index=MOUSE_BUTTON_LEFT
 release.pressed=false
 root.push_input(release,true)
 await process_frame
 await process_frame
func test() -> void:
 root.size=Vector2i(1280,720)
 game=load("res://scenes/main_menu.tscn").instantiate()
 root.add_child(game)
 game.run.new_run(892)
 game.run.team[0]=game.Catalog.pet("hamster","pet_1")
 game.run.team[5]=game.Catalog.pet("duck","pet_2")
 game.run.team[0].seals=["rage","",""]
 game.run.next_id=3
 game.show_shop()
 await process_frame
 await drag(0,5)
 assert(game.run.team[5].uid=="pet_1" and game.run.team[0].uid=="pet_2")
 assert(game.run.team[5].seals[0]=="rage")
 await drag(5,1)
 assert(game.run.team[1].uid=="pet_1" and game.run.team[5].is_empty())
 game.run.team[5]=game.Catalog.pet("hamster","pet_3")
 game.run.next_id=4
 game.show_shop()
 await process_frame
 var attack:int=game.Catalog.attack(game.run.team[1])
 await drag(5,1)
 assert(game.run.team[5].is_empty() and game.run.team[1].copies==2)
 assert(game.Catalog.attack(game.run.team[1])==attack+ceili(game.Catalog.PETS.hamster.atk*0.5))
 var enemy:Dictionary=game.Catalog.pet("hamster","opponent")
 enemy.permanent_atk=100
 enemy.permanent_hp=100
 var snapshot:Dictionary=game.Run.Ghost.make([enemy],[],0,0,88)
 assert(game.run.start_battle(snapshot))
 var combat=preload("res://scripts/combat/combat.gd").new()
 var result:Dictionary=combat.simulate(game.run.team,snapshot.team,{"seed":88})
 assert(result.result=="defeat")
 game.run.apply_result(result.result)
 var reward:Dictionary=game.run.rewards[0]
 var choice:Dictionary=reward.choices[0]
 assert(game.run.resolve_reward(reward.id,choice.id,5,false,{},"user://chaos-interactions.json"))
 game.run.next_shop()
 game.show_shop()
 await process_frame
 attack=game.Catalog.attack(game.run.team[1])
 await drag(5,1)
 assert(game.Catalog.attack(game.run.team[1])==attack+50)
 assert(game.run.team[1].copies==3 and game.run.team[1].stars==2)
 assert(game.run.hearts==2 and game.run.battles==1)
 print("CHAOS INTERACTIONS: native active/reserve swaps, Seal retention, merges, real defeat, capture and donor-stat merge PASS")
 game.queue_free()
 await process_frame
 quit()
