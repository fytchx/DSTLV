class_name SpecDefinition
extends Resource
## One playable specialization: stats, weapon, resource loop and 6 actives.

var id: String = ""
var display_name: String = ""
var role: String = "Warrior"
var blurb: String = ""
var stats: StatBlock
var weapon: Dictionary = {}
var resource: Dictionary = {}
var abilities: Array[Ability] = []
var passives: Array = []


func ability_at(slot: int) -> Ability:
	if slot < 0 or slot >= abilities.size():
		return null
	return abilities[slot]


func resource_kind() -> String:
	return str(resource.get("kind", "rage"))


func resource_max() -> float:
	return float(resource.get("max", 100.0))


## Weapon rest pose, read by the animator from the spec's weapon data.
func weapon_rest_angle_deg() -> float:
	return float(weapon.get("rest_angle_deg", 0.0))


func weapon_two_handed() -> bool:
	return bool(weapon.get("two_handed", false))
