extends "res://scripts/ui/editable_screen.gd"
const Repository=preload("res://scripts/history/local_ghost_repository.gd")
const Statistics=preload("res://scripts/history/ghost_statistics.gd")
const Snapshot=preload("res://scripts/history/history_snapshot.gd")
const Settings=preload("res://scripts/history/history_settings.gd")
const Data=preload("res://scripts/data/data_repository.gd")
var game:Control
var repository
var statistics
var selected_id:String=""
var pending_delete:Array=[]
var page:int=0
var rows:Array=[]
const PAGE_SIZE=30
func bind(controller:Control) -> void:
 game=controller
 $Tabs/GhostList/Detail.bind_snapshot({},"Select a recorded crew","")
 if not game.development_history_enabled():
  game.show_menu()
  return
 $Tabs.set_tab_title(0,"Overview")
 $Tabs.set_tab_title(1,"Ghost List")
 $Tabs.set_tab_title(2,"Balance Statistics")
 $Tabs/GhostOverview/Header.tooltip_text="Pool: enabled compatible ghosts / all stored ghosts. Averages use all stored teams."
 $Tabs/GhostOverview/Header.bind(["Round","Pool¹","Encounters","Wins","Losses","Draws","Win rate","Avg. ATK / HP"])
 $Tabs/BalanceStatistics/Header.bind(["Definition","Teams","Encounters","Wins","Losses","Draws","Win rate","Avg. stars"])
 repository=Repository.new(game.history_root)
 if repository.settings.is_empty():
  $Message.text="Invalid data/history.json configuration. History files remain unchanged."
  repository=null
  $Back.pressed.connect(game.show_menu)
  return
 statistics=Statistics.new(game.history_root)
 $Back.pressed.connect(game.show_menu)
 options($Filters/Revision,["Lifetime","Current balance"])
 $Filters/Revision.set_item_metadata(0,"")
 $Filters/Revision.set_item_metadata(1,repository.settings.balance_revision)
 for rev in statistics.revisions():
  if rev!=repository.settings.balance_revision:
   $Filters/Revision.add_item(str(rev))
   $Filters/Revision.set_item_metadata($Filters/Revision.item_count-1,rev)
 options($Tabs/GhostList/Filters/Status,["All statuses","Enabled","Disabled"])
 options($Tabs/GhostList/Filters/Compatibility,["Any compatibility","Compatible","Incompatible"])
 options($Tabs/GhostList/Filters/Sort,["Newest","Oldest","Round","Total ATK","Total HP","Encounters","Ghost win rate"])
 options($Tabs/GhostList/Actions/BulkMode,["Selected round","Disabled ghosts","Incompatible ghosts","All ghosts"])
 options($Tabs/BalanceStatistics/Category,["Pets","Seals","Relics"])
 for control in [$Filters/Revision,$Tabs/GhostList/Filters/Status,$Tabs/GhostList/Filters/Compatibility,$Tabs/GhostList/Filters/Sort,$Tabs/BalanceStatistics/Category]:
  control.item_selected.connect(func(_i): page=0;refresh())
 for control in [$Filters/Round,$Tabs/GhostList/Filters/Minimum]: control.value_changed.connect(func(_v):page=0;refresh())
 $Tabs/GhostList/Actions/Toggle.pressed.connect(toggle_selected)
 $Tabs/GhostList/Actions/Delete.pressed.connect(func(): request_delete([selected_id] if selected_id!="" else []))
 $Tabs/GhostList/Actions/BulkDelete.pressed.connect(func():
  var mode=["round","disabled","incompatible","all"][$Tabs/GhostList/Actions/BulkMode.selected]
  if mode=="round" and int($Filters/Round.value)==0:
   $Message.text="Choose a round greater than zero first."
   return
  request_delete(repository.deletion_candidates(mode,int($Filters/Round.value))))
 $Tabs/GhostList/Previous.pressed.connect(func():page=maxi(0,page-1);refresh_list())
 $Tabs/GhostList/Next.pressed.connect(func():page+=1;refresh_list())
 $ConfirmDelete.confirmed.connect(func():
  if repository.delete_ghosts(pending_delete):
   selected_id=""
   $Message.text="Deleted %d ghosts. Run history and aggregate statistics were preserved."%pending_delete.size()
  else: $Message.text="Deletion failed. Check history storage permissions."
  pending_delete=[]
  refresh())
 $ConfirmDelete.canceled.connect(func():pending_delete=[])
 refresh()
func options(control:OptionButton,labels:Array) -> void:
 control.clear()
 for label in labels: control.add_item(label)
func revision() -> String: return str($Filters/Revision.get_item_metadata($Filters/Revision.selected))
func clear_rows(container:Node) -> void:
 for child in container.get_children():
  container.remove_child(child)
  child.queue_free()
func add_row(container:Node,values:Array) -> void:
 var row=load("res://scenes/components/ghost_statistics_row.tscn").instantiate()
 container.add_child(row)
 row.bind(values)
func refresh() -> void:
 if repository==null: return
 refresh_list()
 refresh_statistics()
 if repository.last_error!="": $Message.text=repository.last_error
 elif statistics.last_error!="": $Message.text=statistics.last_error
func refresh_list() -> void:
 var filter={"round":int($Filters/Round.value),"revision":revision(),"status":["","enabled","disabled"][$Tabs/GhostList/Filters/Status.selected],"compatibility":["","compatible","incompatible"][$Tabs/GhostList/Filters/Compatibility.selected],"sort":["newest","oldest","round","atk","hp","encounters","win_rate"][$Tabs/GhostList/Filters/Sort.selected],"minimum_encounters":int($Tabs/GhostList/Filters/Minimum.value)}
 rows=repository.query(filter)
 page=clampi(page,0,maxi(0,ceili(float(rows.size())/PAGE_SIZE)-1))
 var entries=$Tabs/GhostList/List/Entries
 clear_rows(entries)
 for row in rows.slice(page*PAGE_SIZE,(page+1)*PAGE_SIZE):
  var entry=load("res://scenes/components/ghost_history_entry.tscn").instantiate()
  entries.add_child(entry)
  var composition:PackedStringArray=[]
  for pet in row.snapshot.get("team",[]):
   if pet is Dictionary and not pet.is_empty(): composition.append("%s %d★ [%s]"%[pet.get("kind","?"),pet.get("stars",1),", ".join(pet.get("seals",[]))])
  entry.bind("Round %d · %s"%[row.round,row.created_at],"Ghost %s · Run %s\nATK %d / HP %d · %d encounters · %s wins"%[str(row.id).left(10),str(row.run_id).left(8),row.atk,row.hp,row.statistics.encounters,Statistics.rate(row.statistics)]," / ".join(composition)+"\nRelics: "+", ".join(row.snapshot.get("relics",[])),("Enabled" if row.enabled else "Disabled")+" · "+("Compatible" if row.compatible else row.reason))
  entry.chosen.connect(func():select_ghost(row))
 $Tabs/GhostList/Page.text="%d ghosts · Page %d / %d"%[rows.size(),page+1,maxi(1,ceili(float(rows.size())/PAGE_SIZE))]
 $Tabs/GhostList/Previous.disabled=page==0
 $Tabs/GhostList/Next.disabled=(page+1)*PAGE_SIZE>=rows.size()
 $Tabs/GhostList/Actions/Toggle.disabled=selected_id==""
 $Tabs/GhostList/Actions/Delete.disabled=selected_id==""
 if selected_id!="":
  var selected=rows.filter(func(r):return r.id==selected_id)
  if not selected.is_empty(): select_ghost(selected[0])
  else: selected_id="";$Tabs/GhostList/Detail.bind_snapshot({},"No ghost selected","");$Tabs/GhostList/Actions/Toggle.disabled=true;$Tabs/GhostList/Actions/Delete.disabled=true
func select_ghost(row:Dictionary) -> void:
 selected_id=row.id
 $Tabs/GhostList/Detail.bind_snapshot(row.snapshot,"Historical crew · Round %d"%row.round,"Ghost: %s\nRun: %s\n%s · %s\n%d encounters · %s ghost wins · %s losses · %s draws\nFirst: %s · Last: %s\nAverage surviving pets on wins: %s\nAverage battle duration: N/A (simulation is instant)"%[row.id,row.run_id,"Enabled" if row.enabled else "Disabled","Compatible" if row.compatible else row.reason,row.statistics.encounters,Statistics.rate(row.statistics),Statistics.rate(row.statistics,"defeats"),Statistics.rate(row.statistics,"draws"),row.statistics.first,row.statistics.last,"N/A" if row.statistics.survivor_samples==0 else "%.1f"%(float(row.statistics.survivors)/row.statistics.survivor_samples)])
 $Tabs/GhostList/Actions/Toggle.text="Disable" if row.enabled else "Enable"
 $Tabs/GhostList/Actions/Toggle.disabled=false
 $Tabs/GhostList/Actions/Delete.disabled=false
func toggle_selected() -> void:
 if selected_id=="":return
 var info=repository.index_entry(selected_id)
 if not repository.set_enabled(selected_id,not info.get("enabled",false)): $Message.text="Could not update ghost status."
 refresh()
func request_delete(ids:Array) -> void:
 pending_delete=ids.duplicate()
 if ids.is_empty():
  $Message.text="No ghosts match this deletion."
  return
 $ConfirmDelete.dialog_text="Permanently delete %d ghost snapshots?\nCompleted runs and aggregate battle statistics will remain.\nAlready committed opponents remain recoverable."%ids.size()
 $ConfirmDelete.popup_centered()
func refresh_statistics() -> void:
 var round_number=int($Filters/Round.value)
 var pool=repository.list_history().filter(func(row):return round_number==0 or row.round==round_number)
 var aggregate=statistics.aggregate(round_number,revision())
 var summary:Dictionary=aggregate.summary
 $Tabs/GhostOverview/Summary.text="%d recorded ghosts  ·  %d enabled  ·  %d disabled  ·  %d incompatible\n%d completed ghost battles  ·  Ghost wins %s  ·  Player wins %s  ·  Draws %s"%[pool.size(),pool.filter(func(r):return r.enabled).size(),pool.filter(func(r):return not r.enabled).size(),pool.filter(func(r):return not r.compatible).size(),summary.encounters,Statistics.rate(summary),Statistics.rate(summary,"defeats"),Statistics.rate(summary,"draws")]
 var rounds:Dictionary={}
 var presence={"pets":{},"seals":{},"relics":{}}
 for row in pool:
  var number=str(row.round)
  if not rounds.has(number):rounds[number]={"count":0,"available":0,"atk":0,"hp":0}
  rounds[number].count+=1
  if row.enabled and row.compatible: rounds[number].available+=1
  rounds[number].atk+=row.atk
  rounds[number].hp+=row.hp
  var found=Snapshot.presence(row.snapshot)
  for category in presence:
   for id in found[category]:
    if not presence[category].has(id):presence[category][id]={"count":0,"stars":0.0}
    presence[category][id].count+=1
    if category=="pets":presence[category][id].stars+=float(found.pets[id].stars)/maxi(1,found.pets[id].instances)
 var keys=rounds.keys()
 for key in aggregate.rounds:
  if key not in keys:keys.append(key)
 keys.sort_custom(func(a,b):return int(a)<int(b))
 clear_rows($Tabs/GhostOverview/Scroll/Rows)
 for key in keys:
  var count=rounds.get(key,{"count":0,"available":0,"atk":0,"hp":0})
  var stats=aggregate.rounds.get(key,Statistics.empty_counter())
  add_row($Tabs/GhostOverview/Scroll/Rows,[key,"%d / %d"%[count.available,count.count],stats.encounters,stats.victories,stats.defeats,stats.draws,Statistics.rate(stats),"N/A" if count.count==0 else "%.1f / %.1f"%[float(count.atk)/count.count,float(count.hp)/count.count]])
 var category=["pets","seals","relics"][$Tabs/BalanceStatistics/Category.selected]
 keys=presence[category].keys()
 for key in aggregate[category]:
  if key not in keys:keys.append(key)
 keys.sort()
 clear_rows($Tabs/BalanceStatistics/Scroll/Rows)
 var minimum=int(repository.settings.ghost_statistics.minimum_sample_size)
 for key in keys:
  var stats=aggregate[category].get(key,Statistics.empty_counter())
  var count=presence[category].get(key,{"count":0,"stars":0.0})
  var name=str(Data.table(category).get(key,{}).get("name",key))
  if stats.encounters<minimum:name+=" *"
  add_row($Tabs/BalanceStatistics/Scroll/Rows,[name,count.count,stats.encounters,stats.victories,stats.defeats,stats.draws,Statistics.rate(stats),"—" if category!="pets" or count.count==0 else "%.1f"%(count.stars/count.count)])
 $Tabs/BalanceStatistics/Note.text="Team-presence observations, not causal strength. Each definition counts once per team per battle.\n* Fewer than %d encounters. Stored-team counts and average stars describe the current pool."%minimum
