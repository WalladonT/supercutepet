extends PanelContainer
const C=preload("res://scripts/core/catalog.gd")
const Data=preload("res://scripts/data/data_repository.gd")
func bind_snapshot(snapshot:Dictionary,title:String,metadata:String) -> void:
 $Scroll/Rows/Title.text=title
 $Scroll/Rows/Metadata.text=metadata
 var team:Array=snapshot.get("team",[]).duplicate(true)
 while team.size()<5: team.append({})
 team=team.slice(0,5)
 team.reverse()
 for i in 5: $Scroll/Rows/Team.get_child(i).bind(team[i])
 var reserve:Array=snapshot.get("reserve",[])
 $Scroll/Rows/ReserveLabel.visible=reserve.any(func(p): return p is Dictionary and not p.is_empty())
 $Scroll/Rows/Reserve.visible=$Scroll/Rows/ReserveLabel.visible
 for i in 3: $Scroll/Rows/Reserve.get_child(i).bind(reserve[i] if i<reserve.size() else {})
 for child in $Scroll/Rows/Relics.get_children():
  $Scroll/Rows/Relics.remove_child(child)
  child.queue_free()
 for id in snapshot.get("relics",[]):
  if not Data.table("relics").has(id): continue
  var icon=load("res://scenes/components/relic_icon.tscn").instantiate()
  $Scroll/Rows/Relics.add_child(icon)
  icon.custom_minimum_size=icon.size
  icon.texture=load(Data.table("relics")[id].icon_path)
  icon.tooltip_text=Data.table("relics")[id].name+"\n"+Data.table("relics")[id].description
 var details:String="Recorded formation: front on the right. Combat uses the active five only.\n"
 for i in snapshot.get("team",[]).size():
  var p:Dictionary=snapshot.team[i]
  if p.is_empty():
   details+="Slot %d: Empty\n"%(i+1)
   continue
  details+="Slot %d · %s · %d★ / %d copies · %d ATK / %d HP\nSeals: %s\nInstance: %s\n"%[i+1,p.get("kind","?"),p.get("stars",1),p.get("copies",1),int(p.get("permanent_atk",0))+int(p.get("bonus_atk",0)),int(p.get("permanent_hp",0))+int(p.get("bonus_hp",0)),", ".join(p.get("seals",[])),p.get("uid","")]
 details+="\nRelics: "+(", ".join(snapshot.get("relics",[])) if not snapshot.get("relics",[]).is_empty() else "None")
 $Scroll/Rows/Details.text=details
func append_details(text:String) -> void: $Scroll/Rows/Details.text+="\n\n"+text
