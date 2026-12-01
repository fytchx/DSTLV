class_name LootTable
extends RefCounted
## Greybox loot rolls: rarity, slot, name and randomized stat bonuses.
##
## Every roll takes an optional RandomNumberGenerator so tests and future seeded
## dungeon runs are reproducible; without one it uses its own generator.

const RARE_CHANCE := 0.3

const PREFIXES := {
	"uncommon": ["Ash-Worn", "Vaultguard", "Cindered", "Bonecast", "Sootfall"],
	"rare": ["Emberforged", "Leyglass", "Gravetide", "Dreadspire", "Emberwrought"],
}

const NOUNS := {
	"main_hand": ["Blade", "Mace", "Wand", "Staff"],
	"off_hand": ["Bulwark", "Tome"],
	"helm": ["Sallet", "Hood", "Crown"],
	"chest": ["Hauberk", "Robe", "Cuirass"],
	"legs": ["Greaves", "Treads", "Legguards"],
	"cloak": ["Cloak", "Drape", "Mantle"],
}

const SLOTS: Array[String] = ["main_hand", "off_hand", "helm", "chest", "legs", "cloak"]

const STAT_RANGES := {
	"strength": Vector2(4.0, 9.0),
	"intellect": Vector2(4.0, 9.0),
	"stamina": Vector2(3.0, 7.0),
	"armor": Vector2(6.0, 16.0),
	"haste": Vector2(0.02, 0.06),
	"crit": Vector2(0.01, 0.04),
}


static func roll_gear(rng: RandomNumberGenerator = null, elite: bool = false) -> LootItem:
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var item := LootItem.new()
	item.rarity = "rare" if (elite or r.randf() < RARE_CHANCE) else "uncommon"
	item.slot = SLOTS[r.randi_range(0, SLOTS.size() - 1)]

	var prefixes: Array = PREFIXES[item.rarity]
	var nouns: Array = NOUNS[item.slot]
	var prefix: String = prefixes[r.randi_range(0, prefixes.size() - 1)]
	var noun: String = nouns[r.randi_range(0, nouns.size() - 1)]
	item.display_name = "%s %s" % [prefix, noun]
	item.id = "%s_%s" % [String(item.display_name).to_lower().replace(" ", "_"),
		str(r.randi_range(100, 999))]

	var rolls: int = 3 if item.rarity == "rare" else 2
	var scale: float = 1.35 if item.rarity == "rare" else 1.0
	var keys: Array = STAT_RANGES.keys()
	keys.shuffle()
	for i in range(mini(rolls, keys.size())):
		var key: String = keys[i]
		var span: Vector2 = STAT_RANGES[key]
		var value: float = r.randf_range(span.x, span.y) * scale
		if key == "haste" or key == "crit":
			value = snappedf(value, 0.01)
		else:
			value = roundf(value)
		item.bonuses[key] = value

	if item.slot == "main_hand" or item.slot == "off_hand":
		item.weapon_dps = roundf(r.randf_range(6.0, 13.0) * scale)
	return item


static func roll_gold(rng: RandomNumberGenerator = null, base: int = 6) -> int:
	var r: RandomNumberGenerator = rng if rng != null else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	return r.randi_range(base, base * 2)