extends PanelContainer
const Row=preload("res://scenes/components/battle_metric_row.tscn")
const Catalog=preload("res://scripts/core/catalog.gd")
@export var ally_color:Color=Color("69bd79")
@export var enemy_color:Color=Color("ed626c")
var text:String=""
var rows:Dictionary={}
func update_teams(teams:Array) -> void:
 var pets:Array=[]
 for side in 2:
  for p in teams[side]:pets.append(p)
 var summary:PackedStringArray=[]
 for metric in ["damage_dealt","damage_taken"]:
  var parent=get_node("Margin/Columns/"+("Dealt" if metric=="damage_dealt" else "Taken")+"/Scroll/Rows")
  var ranked=pets.duplicate()
  ranked.sort_custom(func(a,b):return int(a.get(metric,0))>int(b.get(metric,0)))
  var maximum:int=1
  for p in pets:maximum=maxi(maximum,int(p.get(metric,0)))
  for index in ranked.size():
   var p:Dictionary=ranked[index]
   var key=metric+":"+p.uid
   if not rows.has(key):
    rows[key]=Row.instantiate()
    parent.add_child(rows[key])
    rows[key].get_node("Portrait").texture=load(Catalog.PETS[p.kind].sprite)
    var fill=StyleBoxFlat.new()
    fill.bg_color=ally_color if p.side==0 else enemy_color
    fill.set_corner_radius_all(3)
    rows[key].get_node("Values/Bar").add_theme_stylebox_override("fill",fill)
   var row=rows[key]
   parent.move_child(row,index)
   var pet_name=Catalog.PETS[p.kind].name
   row.tooltip_text=("Ally · " if p.side==0 else "Enemy · ")+pet_name+"\nDamage dealt: %d\nDamage taken: %d\nHealing: %d\nAttacks: %d"%[p.get("damage_dealt",0),p.get("damage_taken",0),p.get("healing_done",0),p.get("attacks",0)]
   row.get_node("Values/Number").text=str(p.get(metric,0))
   var bar:ProgressBar=row.get_node("Values/Bar")
   bar.max_value=maximum
   bar.value=p.get(metric,0)
   summary.append(pet_name+" Dealt "+str(p.get("damage_dealt",0)))
 text="\n".join(summary)
