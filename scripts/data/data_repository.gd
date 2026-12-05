class_name GameData
extends RefCounted
const Validator = preload("res://scripts/data/data_validator.gd")
const Scaling = preload("res://scripts/combat/ability_scaling.gd")
const FILES = ["pets","seals","relics","relic_rewards","abilities","balance","shop","ghosts","triggers","effects"]
static var documents: Dictionary = {}
static var tables: Dictionary = {}
static var errors: Array = []
static var warnings: Array = []
static var attempted: bool = false

static func normalize(value: Variant) -> Variant:
	if value is float and value == floor(value): return int(value)
	if value is Array:
		for i in value.size(): value[i] = normalize(value[i])
	if value is Dictionary:
		for k in value: value[k] = normalize(value[k])
	return value

static func load_disk() -> bool:
	attempted = true
	var bundle: Dictionary = {}
	if FileAccess.file_exists("res://data/.write-lock"):
		errors = ["Data write is in progress or was interrupted. Use the balance editor Restore action."]
		return false
	for name in FILES:
		var parser := JSON.new()
		var path: String = "res://data/" + name + ".json"
		if not FileAccess.file_exists(path) or parser.parse(FileAccess.get_file_as_string(path)) != OK:
			errors = [path + ": missing or invalid JSON"]
			return false
		bundle[name] = parser.data
	return install(bundle)

static func install(bundle: Dictionary) -> bool:
	var result: Dictionary = Validator.validate(bundle)
	errors = result.errors
	warnings = result.warnings
	attempted = true
	if not errors.is_empty(): return false
	documents = normalize(bundle.duplicate(true))
	tables.clear()
	for name in ["pets","seals","relics","abilities","triggers","effects"]: tables[name] = Validator.index(documents[name].items.duplicate(true))
	for pet in tables.pets.values(): pet.ability = ability_text(pet.abilities)
	return true

static func doc(name: String) -> Dictionary:
	if not attempted: load_disk()
	return documents.get(name,{})

static func table(name: String) -> Dictionary:
	if not attempted: load_disk()
	return tables.get(name,{})

static func balance(key: String, fallback: Variant = 0) -> Variant:
	return doc("balance").get(key,fallback)

static func levels() -> int:
	return doc("shop").get("offer_counts",[3]).size()

static func ability_text(ids: Array, names_only: bool = false, stars: int = 1, source: String = "innate") -> String:
	var parts: PackedStringArray = []
	for id in ids:
		if table("abilities").has(id) and table("abilities")[id].enabled:
			var a: Dictionary = table("abilities")[id]
			parts.append(a.name if names_only else Scaling.describe(a,stars,source))
	return " / ".join(parts)
