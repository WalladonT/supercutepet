extends RefCounted
const C = preload("res://scripts/core/catalog.gd")
const S = preload("res://scripts/core/seals.gd")


static func panel(text: String) -> Control:
 var frame=load("res://scenes/components/tooltip.tscn").instantiate()
 frame.get_node("Text").text=text
 return frame

static func stars(p: Dictionary) -> String:
 return "%d-star • %s" % [int(p.get("stars",1)), C.merge_progress(p)]

static func pet(p: Dictionary) -> String:
 return "Classes: " + ", ".join(C.PETS[p.kind].get("classes",[])) + "\n" + "%s • %s\n%s\nBase ATK / HP: %d / %d   •   Current: %d / %d\n\n%s — %s\n\n%s" % [C.PETS[p.kind].name,C.PETS[p.kind].rarity,stars(p),C.PETS[p.kind].atk,C.PETS[p.kind].hp,p.get("atk",C.attack(p)),p.get("hp",C.health(p)),C.Repo.ability_text(C.PETS[p.kind].abilities,true),C.Repo.ability_text(C.PETS[p.kind].abilities,false,int(p.get("stars",1))),S.description(p)]

static func seal(id: String, tier: int, context: String = "Equipped") -> String:
 if id == "": return "Empty Tier %s socket\nAccepts one permanent Seal of this tier." % S.ROMAN[tier]
 return "%s • Tier %s • %s\n%s" % [S.DATA[id].name,S.ROMAN[tier],context,S.DATA[id].description] + "\n" + C.Repo.ability_text(S.DATA[id].abilities,false,1,"seal")

static func offer(o: Dictionary, team: Array) -> String:
 if o.type == "seal": return seal(o.id,int(S.DATA[o.id].tier)-1,"Shop offer") + "\nCost: %d gold • Drop onto a pet to buy and attach permanently." % int(o.get("price",S.DATA[o.id].price))
 var merges: int = 0
 for p in team:
  if not p.is_empty() and p.kind == o.id and int(p.copies) < C.Repo.balance("chaos").max_copies: merges += 1
 return pet(C.pet(o.id,"preview")) + "\n\nCost: %d gold • %d matching upgrade targets.\nDrag to recruit or merge." % [int(o.get("price",C.Repo.balance("pet_price"))),merges]

static func enable_focus(control: Control) -> void:
 # Keep keyboard navigation; information panels are created only by native hover.
 control.focus_mode = Control.FOCUS_ALL
