extends "res://scripts/ui/editable_screen.gd"
const Repository=preload("res://scripts/history/run_history_repository.gd")
var game:Control
var records:Array=[]
func bind(controller:Control) -> void:
 game=controller
 $Back.pressed.connect(game.show_menu)
 var repository=Repository.new(game.history_root)
 records=repository.list_runs()
 $Detail.bind_snapshot({},"Select a completed run","")
 if repository.io.last_error!="": $Empty.text=repository.io.last_error
 $Empty.visible=records.is_empty()
 for record in records:
  var entry=load("res://scenes/components/run_history_entry.tscn").instantiate()
  $List/Entries.add_child(entry)
  entry.bind(record)
  entry.chosen.connect(func(): select_record(record))
 if not records.is_empty(): select_record(records[0])
func select_record(record:Dictionary) -> void:
 $Detail.bind_snapshot(record.snapshot,"Your "+str(record.result).capitalize()+" Run","%s → %s\n%d victories · %d defeats · %d draws · %d completed rounds\nHearts %d · Shop %d · Run %s"%[record.started_at,record.ended_at,record.wins,record.defeats,record.draws,record.battles,record.hearts,record.shop_level,record.id])
 var opponents:String="Opponents encountered:\n"
 for opponent in record.get("opponents",[]):
  opponents+="Round %d · %s · %s\n"%[opponent.round,opponent.name,str(opponent.result).capitalize()]
 $Detail.append_details(opponents)
