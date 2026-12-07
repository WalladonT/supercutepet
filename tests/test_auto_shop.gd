extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const Run=preload("res://scripts/core/chaos_run.gd")
func _initialize():
 assert(R.load_disk())
 var r=Run.new()
 r.new_run(123)
 var original=r.offers.duplicate(true)
 var stage=1+ceili(float(r.UPGRADE_BASE_COSTS[1])/float(R.doc("shop").upgrade_discount_per_round))
 r.round_number=stage-1
 assert(r.upgrade_cost()>0 and not r.auto_upgrade_shop())
 r.round_number=stage
 r.phase="results"
 r.shop_frozen=true
 r.next_shop()
 assert(r.shop_level==2 and r.gold==R.balance("gold_per_round"))
 assert(r.last_upgrade_round==stage and r.upgrade_available_round==stage)
 for i in original.size():assert(r.offers[i]==original[i])
 assert(r.offers.size()==r.shop_capacity())
 assert(not r.auto_upgrade_shop())
 var saved=r.save_data()
 var other=Run.new()
 other.restore_data(saved)
 assert(not other.auto_upgrade_shop() and other.save_data()==saved)
 r.shop_level=R.levels()
 assert(not r.auto_upgrade_shop())
 print("AUTO SHOP: boundary, free upgrade, frozen offers, capacity, once-per-round and reload PASS")
 quit()
