class_name StaircaseHotbar
extends Control
## `1x2x3` staircase active-ability hotbar.
##
## Six ACTIVE slots only: bottom row 1-3, middle row 4-5, top row 6.
## Passives and procs live in the separate Passives & Effects overlay.
## Slots are generated here so the future HUD layout editor can mirror and
## rescale them without touching scene structure.

signal slot_pressed(slot_index: int)

const SLOT_SIZE := 92.0
const GAP := 8.0
const ROW_Y: Array[float] = [204.0, 104.0, 4.0]   # bottom row first
const ROW_SLOTS: Array[int] = [3, 2, 1]

var _slots: Array[ActionSlot] = []
var _combat: PlayerCombat


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_slots()


func _build_slots() -> void:
	for row in ROW_Y.size():
		var count: int = ROW_SLOTS[row]
		var width: float = count * SLOT_SIZE + (count - 1) * GAP
		var start_x: float = (size.x - width) * 0.5
		for column in count:
			var index: int = _slot_index(row, column)
			var slot := ActionSlot.new()
			slot.name = "Slot%d" % (index + 1)
			slot.position = Vector2(start_x + column * (SLOT_SIZE + GAP), ROW_Y[row])
			slot.size = Vector2(SLOT_SIZE, SLOT_SIZE)
			slot.pressed.connect(_on_slot_pressed)
			add_child(slot)
			_slots.append(slot)


func _slot_index(row: int, column: int) -> int:
	# Bottom row 0,1,2 -> middle 3,4 -> top 5 (bottom-up staircase).
	var index: int = 0
	for r in row:
		index += ROW_SLOTS[r]
	return index + column


func _on_slot_pressed(index: int) -> void:
	slot_pressed.emit(index)


func set_combat(combat: PlayerCombat) -> void:
	_combat = combat
	if _combat != null:
		_combat.spec_changed.connect(_on_spec_changed)
		_on_spec_changed(_combat.spec)


func _on_spec_changed(spec: SpecDefinition) -> void:
	for i in _slots.size():
		var slot: ActionSlot = _slots[i]
		var ability: Ability = spec.ability_at(i) if spec != null else null
		slot.setup(i, ability)
		slot.set_dimmed(false)


func _process(_delta: float) -> void:
	if _combat == null or _combat.spec == null:
		return
	for i in _slots.size():
		var slot: ActionSlot = _slots[i]
		var ability: Ability = _combat.ability_at(i)
		slot.set_cooldown(_combat.cooldown_at(i), _combat.cooldown_total(i), _combat.gcd_left)
		if ability != null and ability.max_charges > 0:
			slot.set_charges(_combat.ability_charges(ability), ability.max_charges)
		else:
			slot.set_charges(0, 0)
		var unaffordable: bool = ability != null and ability.cost > 0.0 \
			and _combat.resource_value < ability.cost
		slot.set_dimmed(unaffordable)


func refresh_from_combat() -> void:
	if _combat == null:
		return
	for i in _slots.size():
		_slots[i].set_cooldown(_combat.cooldown_at(i), _combat.cooldown_total(i), _combat.gcd_left)


func flash_slot(index: int) -> void:
	if index >= 0 and index < _slots.size():
		_slots[index].flash()


func slot_count() -> int:
	return _slots.size()
