class_name Inventory
extends Node
## Bag, equipped slots and gold. It owns no rendering and no combat rules: it
## sums the equipped bonuses and hands the totals to PlayerCombat, which is the
## only place that turns numbers into damage, haste or HP.

signal changed
signal equipped_changed(item: LootItem)

const SLOTS: Array[String] = ["main_hand", "off_hand", "helm", "chest", "legs", "cloak"]

var bag: Array[LootItem] = []
var equipped: Dictionary = {}
var gold: int = 0

var combat: PlayerCombat


func setup(target: PlayerCombat) -> void:
	combat = target
	_recalculate()


func add_item(item: LootItem) -> void:
	if item == null:
		return
	bag.append(item)
	changed.emit()


func add_gold(amount: int) -> void:
	gold += maxi(amount, 0)
	changed.emit()


## Equips from the bag. The item previously in that slot drops back into the bag,
## so nothing is ever lost by trying something new.
func equip(item: LootItem) -> bool:
	if item == null:
		return false
	var index: int = bag.find(item)
	if index < 0:
		return false
	bag.remove_at(index)
	var previous: LootItem = equipped.get(item.slot)
	if previous != null:
		bag.append(previous)
	equipped[item.slot] = item
	_recalculate()
	changed.emit()
	equipped_changed.emit(item)
	return true


func unequip(slot: String) -> void:
	var item: LootItem = equipped.get(slot)
	if item == null:
		return
	equipped.erase(slot)
	bag.append(item)
	_recalculate()
	changed.emit()


func equipped_in(slot: String) -> LootItem:
	return equipped.get(slot)


func bonus_totals() -> Dictionary:
	var totals: Dictionary = {}
	var dps: float = 0.0
	for slot: String in SLOTS:
		var item: LootItem = equipped.get(slot)
		if item == null:
			continue
		for key: String in item.bonuses.keys():
			totals[key] = float(totals.get(key, 0.0)) + float(item.bonuses[key])
		dps += item.weapon_dps
	if dps > 0.0:
		totals["weapon_dps"] = dps
	return totals


func weapon_dps() -> float:
	return float(bonus_totals().get("weapon_dps", 0.0))


func _recalculate() -> void:
	if combat != null:
		combat.set_gear(bonus_totals())