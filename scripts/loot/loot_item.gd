class_name LootItem
extends Resource
## One droppable thing: a coin, or a wearable greybox item with stat bonuses.
##
## Pure data, no nodes. The inventory sums the bonuses, PlayerCombat applies them
## and the bag overlay only formats what is here, so every number stays in one
## place and the UI can never drift from the maths.

const SLOT_LABELS := {
	"main_hand": "Main Hand",
	"off_hand": "Off Hand",
	"helm": "Helm",
	"chest": "Chest",
	"legs": "Legs",
	"cloak": "Cloak",
}

const STAT_LABELS := {
	"strength": "STR",
	"intellect": "INT",
	"stamina": "STA",
	"armor": "ARM",
	"haste": "HASTE",
	"crit": "CRIT",
}

const STAT_ORDER: Array[String] = [
	"strength", "intellect", "stamina", "armor", "haste", "crit",
]

var id: String = ""
var display_name: String = "Item"
var slot: String = "helm"
var rarity: String = "uncommon"
var bonuses: Dictionary = {}
var weapon_dps: float = 0.0
var gold: int = 0
var is_coin: bool = false


func rarity_color() -> Color:
	match rarity:
		"rare":
			return Color(0.46, 0.66, 1.0, 1.0)
		"epic":
			return Color(0.78, 0.52, 1.0, 1.0)
		_:
			return Color(0.50, 0.86, 0.58, 1.0)


func slot_label() -> String:
	return SLOT_LABELS.get(slot, "Slot")


func is_weapon() -> bool:
	return weapon_dps > 0.0


## "+6 STR · +4% HASTE" — percentages stay whole numbers for reading at a glance.
func bonus_text() -> String:
	var parts: Array[String] = []
	for key: String in STAT_ORDER:
		if not bonuses.has(key):
			continue
		var value: float = float(bonuses[key])
		if value == 0.0:
			continue
		if key == "haste" or key == "crit":
			parts.append("+%d%% %s" % [roundi(value * 100.0), STAT_LABELS[key]])
		else:
			parts.append("+%d %s" % [roundi(value), STAT_LABELS[key]])
	if weapon_dps > 0.0:
		parts.append("%d DPS" % roundi(weapon_dps))
	return " · ".join(parts) if not parts.is_empty() else "no bonus"


func summary() -> String:
	return "%s  ·  %s" % [display_name, bonus_text()]