class_name StatBlock
extends Resource
## Reusable character stat container plus the universal Haste formulas.
##
## haste is multiplicative (0.25 == +25%) and every time-based combat value
## derives from it, so tuning Haste never means editing individual spells.

@export var max_hp: float = 100.0
@export var armor: float = 0.0
@export var strength: float = 0.0
@export var intellect: float = 0.0
@export var stamina: float = 0.0
@export_range(0.0, 2.0, 0.001) var haste: float = 0.0
@export_range(0.0, 1.0, 0.001) var crit_chance: float = 0.05
@export_range(-1.0, 1.0, 0.001) var fire_res: float = 0.0
@export_range(-1.0, 1.0, 0.001) var phys_res: float = 0.0
@export var move_speed: float = 320.0

## Primary stat used for spell/weapon damage scaling on this spec.
@export var primary_stat: StringName = &"strength"


static func from_dict(data: Dictionary) -> StatBlock:
	var block := StatBlock.new()
	block.max_hp = float(data.get("max_hp", 100.0))
	block.armor = float(data.get("armor", 0.0))
	block.strength = float(data.get("strength", 0.0))
	block.intellect = float(data.get("intellect", 0.0))
	block.stamina = float(data.get("stamina", 0.0))
	block.haste = float(data.get("haste", 0.0))
	block.crit_chance = float(data.get("crit_chance", 0.05))
	block.fire_res = float(data.get("fire_res", 0.0))
	block.phys_res = float(data.get("phys_res", 0.0))
	block.move_speed = float(data.get("move_speed", 320.0))
	block.primary_stat = StringName(data.get("primary_stat", "strength"))
	return block


func copy() -> StatBlock:
	var other := StatBlock.new()
	other.max_hp = max_hp
	other.armor = armor
	other.strength = strength
	other.intellect = intellect
	other.stamina = stamina
	other.haste = haste
	other.crit_chance = crit_chance
	other.fire_res = fire_res
	other.phys_res = phys_res
	other.move_speed = move_speed
	other.primary_stat = primary_stat
	return other


## Effective APS = base APS * (1 + haste)
func effective_aps(base_aps: float) -> float:
	return base_aps * (1.0 + haste)


## Effective time = base time / (1 + haste) — casts, channels, durations.
func effective_time(base_time: float) -> float:
	return base_time / (1.0 + haste)


## Cooldown folds Haste only when the spell opts in (haste_reduces_cd).
func effective_cooldown(base_cooldown: float, haste_reduces_cd: bool) -> float:
	if not haste_reduces_cd:
		return base_cooldown
	return base_cooldown / (1.0 + haste)


## GCD = max(0.75, base GCD / (1 + haste)); the floor keeps inputs readable.
func effective_gcd(base_gcd: float = 1.5) -> float:
	return maxf(0.75, base_gcd / (1.0 + haste))


func primary_value() -> float:
	match primary_stat:
		&"intellect":
			return intellect
		&"agility":
			return strength
		_:
			return strength
