extends "res://scripts/ui/editable_screen.gd"
const Market=preload("res://scripts/marketplace/marketplace_repository.gd")
var game:Control
var entries:Array=[]
func bind(controller:Control) -> void:
 game=controller
 if not OS.is_debug_build() or not game.development_build:game.show_menu();return
 $Back.pressed.connect(game.show_menu)
 $Tier.clear()
 for index in Market.config().victory_milestones.size():$Tier.add_item("Tier %d"%(index+1))
 $Listings.item_selected.connect(inspect_listing)
 $Delete.pressed.connect(func():
  var selection=$Listings.get_selected_items()
  if not selection.is_empty():confirm_remove([entries[selection[0]].id]))
 $ClearIncompatible.pressed.connect(func():confirm_remove(entries.filter(func(item):return item.get("status")!="sold" and item.get("status")!="deleted" and Market.incompatibility(item)!="").map(func(item):return item.id)))
 $ClearTier.pressed.connect(func():confirm_remove(entries.filter(func(item):return item.get("status")=="available" and item.get("tier")==$Tier.selected+1).map(func(item):return item.id)))
 $ClearAll.pressed.connect(func():confirm_remove(entries.filter(func(item):return item.get("status")=="available").map(func(item):return item.id)))
 refresh()
func number(value) -> String:return "N/A" if value==null else "%.2f"%value
func popular(values:Dictionary) -> String:
 var best="N/A"
 var count=0
 for key in values:
  if values[key]>count:best=key;count=values[key]
 return best
func refresh() -> void:
 var repo=game.run.repository()
 if not repo.recover():$Message.text=repo.error;return
 entries=repo.all_listings()
 $Listings.clear()
 for item in entries:$Listings.add_item("Tier %s · %s · %s · %s gold"%[str(item.get("tier","?")),str(item.get("pet",{}).get("kind","Invalid")),str(item.get("status","Invalid")),str(item.get("price","?"))])
 var stats=repo.statistics()
 $Summary.text="Registered %d · Available %d · Sold %d · Incompatible %d · Purchases %d\nAverage listing: %s gold · Average purchase: %s gold"%[stats.registered,stats.available,stats.sold,stats.incompatible,stats.purchases,number(stats.average_price),number(stats.average_purchase)]
 var lines:PackedStringArray=[]
 for tier in stats.tiers:
  var row=stats.tiers[tier]
  lines.append("Tier %s: %d available / %d sold\nAverage ATK %s · HP %s · Stars %s · Purchase %s gold\nMost registered: %s · Most purchased: %s\n"%[tier,row.available,row.sold,number(row.atk/row.count if row.count else null),number(row.hp/row.count if row.count else null),number(row.stars/row.count if row.count else null),number(row.purchase_total/row.purchase_count if row.purchase_count else null),popular(row.registered_species),popular(row.purchased_species)])
 $DetailScroll/Details.text="\n".join(lines) if not lines.is_empty() else "No marketplace activity yet."
 if not repo.migrations.is_empty():$Message.text="Price migration: "+"; ".join(repo.migrations)
func inspect_listing(index:int) -> void:
 var item=entries[index]
 $DetailScroll/Details.text=JSON.stringify(item,"  ")
func confirm_remove(ids:Array) -> void:
 if ids.is_empty():$Message.text="No matching available listings.";return
 var dialog=load("res://scenes/components/confirmation.tscn").instantiate()
 dialog.dialog_text="Remove %d listing(s)? Pets will not return to their runs. Completed transactions are preserved."%ids.size()
 add_child(dialog)
 dialog.confirmed.connect(func():
  $Message.text="Removed %d listing(s)."%ids.size() if game.run.repository().remove_available(ids) else game.run.repository().error
  refresh()
  dialog.queue_free())
 dialog.canceled.connect(dialog.queue_free)
 dialog.popup_centered()
