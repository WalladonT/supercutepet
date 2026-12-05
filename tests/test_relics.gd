extends SceneTree
const Repo=preload("res://scripts/data/data_repository.gd")
const Run=preload("res://scripts/core/chaos_run.gd")
const Combat=preload("res://scripts/combat/combat.gd")
const Catalog=preload("res://scripts/core/catalog.gd")
const Relics=preload("res://scripts/core/relics.gd")
var checks: int=0
var failures: int=0
func check(ok: bool, description: String) -> void:
 checks+=1
 if not ok:
  failures+=1
  printerr("FAIL: "+description)
func pet(kind: String="hamster",id: String="p") -> Dictionary: return Catalog.pet(kind,id)
func arena(ids: Array, pets: Array=[]) -> Variant:
 var c=Combat.new()
 c.teams=[c.clone_team([pet()] if pets.is_empty() else pets,0),c.clone_team([pet("turtle","enemy")],1)]
 c.relic_teams=[ids,[]]
 c.rng.seed=42
 return c
func offer(r: Variant,type: String,id: String) -> void:
 r.offers[0]={"type":type,"id":id,"price":3,"uid":"test_offer","rarity":"Common"} if type=="pet" else {"type":type,"id":id,"price":3,"uid":"test_offer","tier":1}
func _initialize() -> void:
 if not Repo.load_disk():
  printerr(Repo.errors);quit(1);return
 Repo.documents.balance.chaos.spoils.enabled=false
 check(Repo.table("relics").size()==18,"18 canonical Relics")
 for tier in [1,2,3]:check(Repo.table("relics").values().filter(func(x: Dictionary) -> bool:return x.tier==tier).size()==6,"six per tier")
 var r=Run.new();r.new_run(123);r.team[0]=pet()
 r.battles=1;r.round_number=2;complete(r,"victory")
 check(r.pending_relic_milestone==2 and r.pending_relic_choices.size()==3,"first milestone")
 var pending: Array=r.pending_relic_choices.duplicate()
 r.next_shop();check(r.phase=="results","cannot skip pending reward")
 check(r.save_run("user://relic_test.json"),"save pending choices")
 var loaded=Run.new();check(loaded.load_run("user://relic_test.json"),"load pending choices")
 check(loaded.pending_relic_choices==pending and loaded.rng.state==r.rng.state,"exact reward and RNG restored")
 check(not loaded.claim_relic("not_a_choice"),"reject foreign choice")
 check(loaded.claim_relic(pending[0]) and not loaded.claim_relic(pending[0]),"selection atomic and double-click safe")
 loaded.next_shop();check(loaded.phase=="shop" and loaded.owned_relics.size()==1,"reward to shop")
 for outcome in ["draw","defeat"]:
  r=Run.new();r.new_run(123);r.team[0]=pet();complete(r,outcome)
  check(r.pending_relic_choices.is_empty(),outcome+" no reward")
 var rng=RandomNumberGenerator.new();rng.seed=45
 for milestone in Repo.doc("relic_rewards").progression:
  for repeat in 30:
   var choices: Array=Relics.choices(rng,["lucky_clover"],milestone)
   check(choices.size()==3 and choices[0]!=choices[1] and choices[1]!=choices[2] and choices[0]!=choices[2] and "lucky_clover" not in choices,"unique unowned rewards")
 var owned: Array=Repo.table("relics").keys();owned.erase("chaos_crown")
 check(Relics.choices(rng,owned,Repo.doc("relic_rewards").progression[0])==["chaos_crown"],"fallback to sole remaining tier")
 check(Relics.choices(rng,Repo.table("relics").keys(),Repo.doc("relic_rewards").progression[0]).is_empty(),"exhausted pool safe")
 r=Run.new();r.new_run(1);r.team[0]=pet();r.owned_relics=["lucky_clover","seal_coupon","seal_mastery","golden_ticket","training_book"]
 r.gold=0
 check(r.cost_quote("reroll",1).amount==0 and r.reroll() and not r.reroll(),"free first reroll then paid")
 check(r.save_run("user://relic_test.json") and loaded.load_run("user://relic_test.json") and loaded.cost_quote("reroll",1).amount==1,"used discount survives reload")
 offer(r,"seal","rage")
 check(r.offer_price(0)==0 and not r.buy(0,0,true,false) and r.offer_price(0)==0,"cancelled Seal consumes nothing")
 check(r.buy(0,0,true,true) and r.gold==0 and r.cost_quote("seal",3).amount==3,"stacked coupon and free Seal consumed together")
 offer(r,"pet","hamster")
 check(r.buy(0,0,true) and Catalog.health(r.team[0])==8 and r.team[0].copies==2,"free pet and recruited bonus merge once")
 check(r.cost_quote("pet",3).amount==3,"free pet used")
 r.gold=3;offer(r,"pet","hamster");check(r.buy(0,0,true) and r.team[0].stars==2 and Catalog.health(r.team[0])==11,"training bonus stays additive at star up")
 r.owned_relics=["star_collector","merchants_coin"]
 r.team[0]=pet();r.team[0].copies=2;r.team[1]=pet("hamster","donor");r.gold=0
 check(r.drop_pet(1,0) and r.gold==2 and not r.drop_pet(1,0) and r.gold==2,"star event once")
 check(r.sell(0) and r.gold==3+int(Repo.balance("sell_refund")) and not r.sell(0),"sell event once")
 r=Run.new();r.new_run(1);r.team[0]=pet();r.owned_relics=["lucky_clover"];r.reroll();complete(r,"draw");r.next_shop()
 check(r.cost_quote("reroll",1).amount==0,"shop state resets next phase")
 var c=arena(["war_banner","family_bond","rainbow_blessing"],[pet(),pet("hamster","p2"),pet("duck","p3"),pet("cat","p4")])
 var original: int=c.teams[0][0].atk
 for p in c.teams[0]:c.executor.dispatch(c,"battle_start",p)
 check(c.teams[0][0].atk==original+4,"war family rainbow stack")
 c=arena(["tiny_shield_totem"]);var p: Dictionary=c.teams[0][0];p.hp=20;p.max_hp=20
 check(c.raw_damage(p,3,c.teams[1][0],false)==3,"nonattack does not consume shield")
 check(c.raw_damage(p,3,c.teams[1][0],true)==2 and c.raw_damage(p,3,c.teams[1][0],true)==3,"one shield per pet")
 c=arena(["guardian_angel"],[pet(),pet("duck","p2")]);p=c.teams[0][0]
 var first_hp: int=p.hp
 check(c.raw_damage(p,100,c.teams[1][0],true)==first_hp-1 and p.hp==1,"angel prevents first lethal")
 var second: Dictionary=c.teams[0][1]
 c.raw_damage(second,100,c.teams[1][0],true)
 check(second.hp==0,"angel is team-wide once")
 c=arena(["healing_fountain"],[pet(),pet("duck","healer")]);p=c.teams[0][0];p.max_hp=20;p.hp=20
 c.heal(p,1,c.teams[0][1],"test");p.hp=10;c.heal(p,1,c.teams[0][1],"test")
 check(p.hp==13,"first effective heal gains two; full HP does not consume")
 c.heal(p,1,c.teams[0][1],"test");check(p.hp==14,"fountain only once per recipient")
 c=arena(["lasting_friendship"],[pet(),pet("duck","p2"),pet("cat","p3")]);p=c.teams[0][0];original=c.teams[0][1].atk
 c.raw_damage(p,100,c.teams[1][0],true);c.resolve_faints()
 check(c.teams[0][1].atk==original+2,"friendship selects living pet behind dead position")
 c=arena(["seal_resonance"]);p=c.teams[0][0];p.seals=["rage","berserker","echo"];original=p.atk
 c.executor.dispatch(c,"battle_start",p);check(p.atk==original+3,"full Seal resonance")
 var penguin: Dictionary=pet("penguin");penguin.stars=3;penguin.copies=6
 c=arena(["echo_clock"],[penguin,pet("hamster","recipient")]);p=c.teams[0][0];original=c.teams[0][1].atk
 c.executor.dispatch(c,"battle_start",p)
 var normal=arena([],[penguin,pet("hamster","recipient")]);normal.executor.dispatch(normal,"battle_start",normal.teams[0][0])
 check(c.teams[0][1].atk-original==6 and c.teams[0][1].atk-original==2*(normal.teams[0][1].atk-original),"echo repeats scaled innate exactly once")
 c=arena(["double_strike_banner"]);p=c.teams[0][0];p.atk=5;c.teams[1][0].kind="hamster";c.teams[1][0].hp=100;c.teams[1][0].max_hp=100
 c.echo(p);c.echo(p)
 check(p.attacks==1 and c.teams[1][0].hp==97,"extra basic attack ceil and once")
 c=arena(["chaos_crown"],[pet(),pet("cat","p2")]);c.rng.seed=86
 for f in c.teams[0]:c.executor.dispatch(c,"battle_start",f)
 check(c.team_boons.size()==1,"one chaos roll for entire team")
 var input: Array=[pet(),pet("penguin","p2")];var copy: Array=input.duplicate(true)
 var options: Dictionary={"relics":[["chaos_crown","echo_clock","guardian_angel","double_strike_banner","war_banner"],[]],"seed":888}
 var battle: Dictionary=Combat.new().simulate(input,[pet("dragon","enemy")],options)
 check(battle==Combat.new().simulate(input,[pet("dragon","enemy")],options),"seeded combat is deterministic")
 check(input==copy,"combat Relics never modify run team")
 r=Run.new();r.new_run(15);r.team[0]=pet();r.owned_relics=["war_banner"]
 var snap: Dictionary=r.team_snapshot();check(snap.relic_ids==r.owned_relics and snap.relic_config_version==1,"snapshot has Relic IDs and version")
 # Thirty-win reward/retirement flow is exercised by test_chaos.gd.
 r=Run.new();r.new_run(12);r.team[0]=pet();r.team[0].bonus_hp=7;r.save_run("user://relic_old.json")
 var old: Dictionary=JSON.parse_string(FileAccess.get_file_as_string("user://relic_old.json"))
 old.version=6
 old.team=old.team.slice(0,5)
 for key in ["owned_relics","claimed_milestones","pending_relic_milestone","pending_relic_choices","shop_ability_counts"]:old.erase(key)
 var file=FileAccess.open("user://relic_old.json",FileAccess.WRITE);file.store_string(JSON.stringify(old));file.close()
 loaded=Run.new();check(loaded.load_run("user://relic_old.json") and loaded.owned_relics.is_empty() and loaded.team[0].bonus_hp==7,"version six migrates without losing build")
 # Frozen / invalid operations must not consume discounts or RNG.
 r=Run.new();r.new_run(33);r.owned_relics=["lucky_clover","golden_ticket","seal_coupon"];r.team[0]=pet();r.gold=0;r.shop_frozen=true
 var state_before: int=r.rng.state
 check(not r.reroll() and r.cost_quote("reroll",1).amount==0 and r.rng.state==state_before,"frozen reroll preserves free use and RNG")
 offer(r,"pet","duck");check(not r.buy(0,0,true) and r.offer_price(0)==0,"invalid merge preserves free pet purchase")
 offer(r,"seal","rage");check(not r.buy(0,0,true,true) and r.cost_quote("seal",3).amount==2,"unaffordable discounted Seal remains available")
 check(r.price_description("seal",3).contains("Seal Coupon"),"price tooltip names applicable discount")
 r.owned_relics=["guardian_angel","golden_ticket"]
 check(r.team_snapshot().relic_ids==["guardian_angel"],"Arena snapshots omit economy Relics")
 # Effective-heal counters belong to individual recipients, not the healer.
 c=arena(["healing_fountain"],[pet(),pet("duck","p2"),pet("penguin","healer")])
 for f in c.teams[0]:f.max_hp=20;f.hp=10
 c.heal(c.teams[0][0],1,c.teams[0][2],"test");c.heal(c.teams[0][1],1,c.teams[0][2],"test")
 check(c.teams[0][0].hp==13 and c.teams[0][1].hp==13,"each recipient gets its own first-heal bonus")
 # Earlier damage reduction must resolve before the global lethal prevention.
 c=arena(["guardian_angel","tiny_shield_totem"]);p=c.teams[0][0];p.hp=4;p.max_hp=4
 check(c.raw_damage(p,4,c.teams[1][0],true)==3 and p.hp==1,"shield makes hit nonlethal before angel")
 check(c.raw_damage(p,10,c.teams[1][0],true)==0 and p.hp==1,"angel still available after nonlethal shielded hit")
 c=arena(["seal_resonance"]);p=c.teams[0][0];p.seals=["rage","",""];original=p.atk
 c.executor.dispatch(c,"battle_start",p);check(p.atk==original,"partial Seals do not resonate")
 # Echo never repeats Seal battle-start abilities or opt-out innate abilities.
 var canonical: Dictionary=Repo.documents.duplicate(true)
 var altered: Dictionary=canonical.duplicate(true)
 var shared: Dictionary=altered.abilities.items[0].duplicate(true)
 shared.id="test_seal_start";shared.trigger="battle_start";shared.conditions=[];shared.effects[0].parameters.attack=7
 altered.abilities.items.append(shared);altered.seals.items[0].abilities=[shared.id]
 check(Repo.install(altered),"custom Seal start definition validates")
 penguin=pet("penguin");penguin.seals=["rage","",""]
 c=arena(["echo_clock"],[penguin,pet("hamster","recipient")]);p=c.teams[0][0];original=p.atk
 c.executor.dispatch(c,"battle_start",p)
 check(p.atk==original+7 and c.teams[0][1].atk==Catalog.attack(pet())+2,"Echo repeats innate only, never Seal")
 for a in altered.abilities.items:
  if a.id=="penguin_ability":a.repeatable=false
 check(Repo.install(altered),"repeatability metadata validates")
 c=arena(["echo_clock"],[pet("penguin"),pet("hamster","recipient")]);c.executor.dispatch(c,"battle_start",c.teams[0][0])
 check(c.teams[0][1].atk==Catalog.attack(pet())+1,"nonrepeatable innate is not repeated")
 Repo.install(canonical)
 var seen_boons: Dictionary={}
 for seed_value in range(1,30):
  c=arena(["chaos_crown"],[pet(),pet("penguin","p2")]);c.rng.seed=seed_value
  var before_stats: Array=[[c.teams[0][0].atk,c.teams[0][0].hp],[c.teams[0][1].atk,c.teams[0][1].hp]]
  for f in c.teams[0]:c.executor.dispatch(c,"battle_start",f)
  var boon: Dictionary=c.team_boons[0];seen_boons[boon.kind]=true
  if boon.kind=="healing":
   p=c.teams[0][0];p.max_hp=30;p.hp=10
   c.executor.dispatch(c,"after_receive_attack",p);c.executor.dispatch(c,"after_receive_attack",p)
   check(p.hp==13,"Chaos recovery once per pet")
  elif boon.kind=="attack":check(c.teams[0][0].atk==before_stats[0][0]+3 and c.teams[0][1].atk==before_stats[1][0]+3,"Chaos attack boon shared")
  else:check(c.teams[0][0].hp==before_stats[0][1]+3 and c.teams[0][1].hp==before_stats[1][1]+3,"Chaos health boon shared")
 check(seen_boons.size()==3,"seeded Chaos exercises all three choices")
 # Stable explicit event identity prevents the same star event being replayed.
 r=Run.new();r.new_run(8);r.owned_relics=["star_collector"];r.team[0]=pet();r.gold=0
 r.shop_event("pet_star_up",r.team[0],{"event_id":"upgrade_1"});r.shop_event("pet_star_up",r.team[0],{"event_id":"upgrade_1"})
 check(r.gold==2,"duplicate event identity suppressed")
 # Approximate 65/35 independent first-choice tier distribution over many seeded trials.
 rng.seed=2468
 var tier_two: int=0
 for i in 2000:
  var choices: Array=Relics.choices(rng,[],Repo.doc("relic_rewards").progression[1])
  if Repo.table("relics")[choices[0]].tier==2:tier_two+=1
 check(tier_two>1100 and tier_two<1300,"weighted reward probabilities near configured 60 percent")
 r.save_run("user://relic_event.json");loaded=Run.new();loaded.load_run("user://relic_event.json")
 loaded.shop_event("pet_star_up",loaded.team[0],{"event_id":"upgrade_1"})
 check(loaded.gold==2,"event deduplication survives save reload")
 altered=canonical.duplicate(true)
 for a in altered.abilities.items:
  if a.id=="relic_lucky_clover":a.limits={"times_per_battle":null,"times_per_exchange":1}
 Repo.install(altered)
 r=Run.new();r.new_run(34);r.owned_relics=["lucky_clover"];r.team[0]=pet();r.reroll();r.save_run("user://relic_limit.json")
 loaded=Run.new();loaded.load_run("user://relic_limit.json")
 check(loaded.cost_quote("reroll",1).amount==1,"designer round limit persists across quotes and reload")
 Repo.install(canonical)
 # Failed reward checkpoints must leave the exact pending reward available to retry.
 r=Run.new();r.new_run(907);r.team[0]=pet();r.battles=1;r.round_number=2;complete(r,"victory")
 var reward_before: Array=r.pending_relic_choices.duplicate()
 var reward_rng: int=r.rng.state
 var missing_path: String="user://missing_relic_directory_%d/run.json" % Time.get_ticks_usec()
 check(not r.claim_relic(reward_before[0],missing_path),"failed reward save rejected")
 check(r.owned_relics.is_empty() and r.claimed_milestones.is_empty() and r.pending_relic_milestone==2 and r.pending_relic_choices==reward_before and r.rng.state==reward_rng,"failed save rolls back ownership and preserves exact choices and RNG")
 r.next_shop();check(r.phase=="results","failed save cannot skip pending reward")
 check(r.claim_relic(reward_before[0],"user://relic_claim.json"),"reward checkpoint retry succeeds")
 loaded=Run.new();check(loaded.load_run("user://relic_claim.json") and loaded.owned_relics==[reward_before[0]] and loaded.pending_relic_choices.is_empty() and loaded.phase=="results","successful claim persists before next shop")
 check(not r.claim_relic(reward_before[0],"user://relic_claim.json"),"duplicate checkpoint cannot grant twice")
 print("RELICS: %d checks, %d failures" % [checks,failures])
 quit(1 if failures else 0)

func complete(r: Variant,outcome: String) -> void:
 var snap=Run.Ghost.make([pet("duck","enemy")],[],r.battles,r.wins,3)
 r.start_battle(snap)
 r.apply_result(outcome)
