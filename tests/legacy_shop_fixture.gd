extends RefCounted
const Repo=preload("res://scripts/data/data_repository.gd")
static func install() -> void:
 Repo.load_disk()
 var data: Dictionary=Repo.documents.duplicate(true)
 data.shop.upgrade_base_costs=[8,14]
 data.shop.minimum_upgrade_cost=2
 data.shop.upgrade_discount_per_round=2
 data.shop.offer_counts=[3,4,5]
 data.shop.rarity_weights=[{"Common":100,"Rare":0,"Epic":0},{"Common":70,"Rare":30,"Epic":0},{"Common":50,"Rare":35,"Epic":15}]
 data.shop.seal_tier_weights=[{"1":100,"2":0,"3":0},{"1":35,"2":65,"3":0},{"1":10,"2":25,"3":65}]
 data.relic_rewards.milestones=[]
 assert(Repo.install(data))
