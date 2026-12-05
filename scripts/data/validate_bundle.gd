extends SceneTree
const Validator = preload("res://scripts/data/data_validator.gd")
const Scaling = preload("res://scripts/combat/ability_scaling.gd")
const Repo = preload("res://scripts/data/data_repository.gd")
func _initialize() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.is_empty():
		print("VALIDATION_RESULT:" + JSON.stringify({"errors":["Missing bundle path"],"warnings":[]}))
		quit(1)
		return
	var value: Variant = JSON.parse_string(FileAccess.get_file_as_string(args[0]))
	value = Repo.normalize(value)
	var result: Dictionary = Validator.validate(value) if value is Dictionary else {"errors":["Invalid JSON bundle"],"warnings":[]}
	if result.errors.is_empty() and args.size() > 1:
		result.previews = {}
		for ability in value.abilities.items:
			if ability.id != args[1]: continue
			for source in ["innate","seal","relic"]:
				var rows: Array = []
				for star in [1,2,3,5,10,100]:
					var effects: Array = []
					for effect in ability.effects: effects.append(Scaling.resolve(effect,star,source).parameters)
					rows.append({"stars":star,"description":Scaling.describe(ability,star,source),"parameters":effects})
				result.previews[source] = rows
	print("VALIDATION_RESULT:" + JSON.stringify(result))
	quit(1 if not result.errors.is_empty() else 0)
