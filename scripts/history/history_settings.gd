extends RefCounted
const PATH="res://data/history.json"
static func get_config() -> Dictionary:
 var value=JSON.parse_string(FileAccess.get_file_as_string(PATH))
 if not value is Dictionary or value.get("schema_version")!=1: return {}
 if not value.get("ghost_matchmaking") is Dictionary or not value.get("ghost_statistics") is Dictionary: return {}
 for key in ["maximum_round_difference","maximum_ghosts_per_round","maximum_total_ghosts","maximum_run_history"]:
  if not value.ghost_matchmaking.get(key) is float and not value.ghost_matchmaking.get(key) is int: return {}
  if value.ghost_matchmaking[key]!=floor(value.ghost_matchmaking[key]): return {}
  if value.ghost_matchmaking[key]<0 or value.ghost_matchmaking[key]>100000: return {}
 for key in ["enabled","allow_nearby_rounds","avoid_repeat_opponents","allow_premade_fallback"]:
  if not value.ghost_matchmaking.get(key) is bool: return {}
 for key in ["enabled","track_balance_revision"]:
  if not value.ghost_statistics.get(key) is bool: return {}
 if not value.get("balance_revision") is String or value.balance_revision.is_empty(): return {}
 if not value.get("development_ui") is bool: return {}
 for key in ["display_name","game_version"]:
  if not value.get(key) is String or value[key].is_empty(): return {}
 var samples=value.ghost_statistics.get("minimum_sample_size")
 if not (samples is int or samples is float): return {}
 if samples!=floor(samples) or samples<0 or samples>1000000: return {}
 return value
static func development_enabled(debug_build:bool=OS.is_debug_build()) -> bool:
 return debug_build and bool(get_config().get("development_ui",false))
static func uid() -> String:
 return Crypto.new().generate_random_bytes(16).hex_encode()
static func now() -> String:
 return Time.get_datetime_string_from_system(true)+"Z"
