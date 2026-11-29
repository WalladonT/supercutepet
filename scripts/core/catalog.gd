class_name PetCatalog
extends RefCounted

const PETS = {
	"hamster": {"name":"Hamster", "atk":3, "hp":5, "ability":"After attacking: gain 1 ATK."},
	"penguin": {"name":"Penguin", "atk":2, "hp":6, "ability":"Start: friend behind gains 1 ATK / 1 HP."},
	"bunny": {"name":"Bunny", "atk":4, "hp":3, "ability":"Faint: first surviving friend gains 2 ATK."},
	"duck": {"name":"Duck", "atk":3, "hp":4, "ability":"Hurt and survive: gain 1 ATK."},
	"turtle": {"name":"Turtle", "atk":2, "hp":8, "ability":"Block 2 damage from the first hit."},
	"cat": {"name":"Cat", "atk":4, "hp":4, "ability":"Knock out an enemy: gain 1 ATK / 1 HP."},
	"raccoon": {"name":"Raccoon", "atk":3, "hp":5, "ability":"Start: gain 1 ATK per equipped item."},
	"dragon": {"name":"Baby Dragon", "atk":5, "hp":3, "ability":"After attack: splash 1 damage behind target."}
}
const ITEMS = {
	"sword": {"name":"Tiny Sword", "slot":"tool", "icon":"SW", "description":"+2 ATK while equipped."},
	"wand": {"name":"Magic Wand", "slot":"tool", "icon":"MW", "description":"First attack: +2 damage."},
	"spoon": {"name":"Wooden Spoon", "slot":"tool", "icon":"SP", "description":"After attack: heal friend behind for 1."},
	"glove": {"name":"Boxing Glove", "slot":"tool", "icon":"BG", "description":"Every second attack: +2 damage."},
	"shield": {"name":"Tiny Shield", "slot":"accessory", "icon":"SH", "description":"Block 2 damage from the first hit."},
	"bell": {"name":"Lucky Bell", "slot":"accessory", "icon":"LB", "description":"Start: gain 1 ATK / 1 HP."},
	"vest": {"name":"Spiky Vest", "slot":"accessory", "icon":"SV", "description":"Hurt and survive: retaliate for 1 damage."},
	"hat": {"name":"Chef Hat", "slot":"accessory", "icon":"CH", "description":"When actually healed: gain 1 ATK."}
}

static func pet(kind: String, uid: String, tool: String = "", accessory: String = "") -> Dictionary:
	return {"kind":kind, "uid":uid, "tool":tool, "accessory":accessory}

static func attack(p: Dictionary) -> int:
	return PETS[p.kind].atk + (2 if p.tool == "sword" else 0)

static func item_text(id: String) -> String:
	return "Empty" if id == "" else "[%s] %s" % [ITEMS[id].icon, ITEMS[id].name]

# Front-to-back; all builds use unmodified catalog stats and legal slots.
const GHOSTS = [
	{"name":"First Steps", "team":[["duck", "", ""]]},
	{"name":"Picnic Pals", "team":[["hamster", "", ""], ["bunny", "", ""]]},
	{"name":"Pond Patrol", "team":[["turtle", "", "shield"], ["duck", "", ""], ["penguin", "", ""]]},
	{"name":"Cozy Club", "team":[["penguin", "sword", "bell"], ["hamster", "glove", ""], ["cat", "", "shield"]]},
	{"name":"Pocket Rockets", "team":[["raccoon", "sword", "shield"], ["dragon", "wand", "bell"], ["bunny", "sword", "vest"]]},
	{"name":"Cuddle Champions", "team":[["turtle", "glove", "vest"], ["raccoon", "sword", "bell"], ["cat", "wand", "shield"]]}
]

static func ghost(wins: int, round_number: int) -> Dictionary:
	var tier: int = mini(wins, GHOSTS.size() - 1)
	if wins >= 5:
		tier = 4 + round_number % 2
	var preset: Dictionary = GHOSTS[tier]
	var team: Array = []
	for i in preset.team.size():
		var entry: Array = preset.team[i]
		team.append(pet(entry[0], "enemy_%d" % i, entry[1], entry[2]))
	return {"name":preset.name, "team":team}
