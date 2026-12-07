extends SceneTree
const R=preload("res://scripts/data/data_repository.gd")
const C=preload("res://scripts/core/catalog.gd")
func _initialize():
 assert(R.load_disk())
 var roster={}
 var counts={}
 for rarity in C.RARITY_COLORS:
  roster[rarity]={"enabled":true,"min_shop_level":1,"weight":1,"rarity":rarity}
  counts[rarity]=0
 var rng=RandomNumberGenerator.new()
 rng.seed=23
 for i in 20000:counts[C.roll_pet(rng,5,roster)]+=1
 assert(counts.Mythical>0 and counts.Mythical<counts.Legendary and counts.Legendary<counts.Epic)
 for level in [1,2,3]:
  for i in 300:assert(C.roll_pet(rng,level,roster) not in ["Legendary","Mythical"])
 for i in 300:assert(C.roll_pet(rng,4,roster)!="Mythical")
 for i in 100:assert(C.roll_pet(rng,5)!="")
 print("FIVE RARITIES: weighted rarity ordering, level eligibility and empty pool fallback PASS")
 quit()
