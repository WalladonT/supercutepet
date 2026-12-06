extends PanelContainer
signal chosen
func bind(record:Dictionary) -> void:
 $Rows/Select.text=str(record.ended_at).replace("T"," ").trim_suffix("Z")+" · "+str(record.result).capitalize()
 $Rows/Select.pressed.connect(func(): chosen.emit())
 $Rows/Summary.text="%d victories · %d defeats · %d draws"%[record.wins,record.defeats,record.draws]
 var team:Array=record.snapshot.get("team",[]).duplicate()
 while team.size()<5: team.append({})
 team=team.slice(0,5)
 team.reverse()
 for i in 5: $Rows/Team.get_child(i).bind(team[i])
 $Rows/Relics.text="Relics: "+(", ".join(record.get("relics",[])) if not record.get("relics",[]).is_empty() else "None")
