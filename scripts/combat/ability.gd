class_name Ability
extends Resource
## One hotbar ability, loaded from data/specs.json.
##
## Numbers live in data; the behaviour for each `id` is resolved by
## PlayerCombat so tuning never touches the spec classes' core code.

var id: String = ""
var display_name: String = ""
var short_name: String = ""
var kind: String = "melee_strike"
var cost: float = 0.0
var cast_time: float = 0.0            # base seconds, before Haste
var cooldown: float = 0.0             # base seconds, before Haste opt-in
var haste_reduces_cd: bool = false
var can_cast_while_moving: bool = true
var off_gcd: bool = false
var damage_min: float = 0.0
var damage_max: float = 0.0
var range_tiles: float = 1.4
var radius_tiles: float = 0.0
var distance_tiles: float = 0.0
var duration: float = 0.0
var tick_interval: float = 1.0
var magnitude: float = 0.0
var magnitude_hp: float = 0.0
var haste_bonus: float = 0.0
var crit_bonus: float = 0.0
var charge_damage_bonus: float = 0.0
var charges_gained: int = 0
var grants_guaranteed_crit: float = 0.0
var rage_gain: float = 0.0
## Charge pool: uses before a recharge. 0 means a plain single cooldown.
var max_charges: int = 0
var recharge: float = 0.0
## Needs a living enemy in range before it will fire (spends nothing otherwise).
var requires_target: bool = false
## How many enemies an arc strikes; 0 means every enemy in the arc.
var max_targets: int = 0
var school: String = "Physical"
## Shared animation template (see ProceduralAnimator.TEMPLATES) and its speed.
## Motion comes from the template; only the look is per ability.
var anim: String = ""
var anim_speed: float = 1.0
## Look, separate from motion: trail colour (hex, "" = school colour) and which
## effect the VFX layer should play ("slash", "impact" or "cast").
var fx_color: String = ""
var fx_style: String = ""


static func from_dict(data: Dictionary) -> Ability:
	var ability := Ability.new()
	ability.id = str(data.get("id", ""))
	ability.display_name = str(data.get("name", ability.id.capitalize()))
	ability.short_name = str(data.get("short", ability.display_name.to_upper()))
	ability.kind = str(data.get("kind", "melee_strike"))
	ability.cost = float(data.get("cost", 0.0))
	ability.cast_time = float(data.get("cast_time", 0.0))
	ability.cooldown = float(data.get("cooldown", 0.0))
	ability.haste_reduces_cd = bool(data.get("haste_reduces_cd", false))
	ability.can_cast_while_moving = bool(data.get("can_cast_while_moving", true))
	ability.off_gcd = bool(data.get("off_gcd", false))
	ability.damage_min = float(data.get("damage_min", 0.0))
	ability.damage_max = float(data.get("damage_max", 0.0))
	ability.range_tiles = float(data.get("range_tiles", 1.4))
	ability.radius_tiles = float(data.get("radius_tiles", 0.0))
	ability.distance_tiles = float(data.get("distance_tiles", 0.0))
	ability.duration = float(data.get("duration", 0.0))
	ability.tick_interval = float(data.get("tick_interval", 1.0))
	ability.magnitude = float(data.get("magnitude", 0.0))
	ability.magnitude_hp = float(data.get("magnitude_hp", 0.0))
	ability.haste_bonus = float(data.get("haste_bonus", 0.0))
	ability.crit_bonus = float(data.get("crit_bonus", 0.0))
	ability.charge_damage_bonus = float(data.get("charge_damage_bonus", 0.0))
	ability.charges_gained = int(data.get("charges_gained", 0))
	ability.grants_guaranteed_crit = float(data.get("grants_guaranteed_crit", 0.0))
	ability.rage_gain = float(data.get("rage_gain", 0.0))
	ability.max_charges = int(data.get("max_charges", 0))
	ability.recharge = float(data.get("recharge", 0.0))
	ability.requires_target = bool(data.get("requires_target", false))
	ability.max_targets = int(data.get("max_targets", 0))
	ability.school = str(data.get("school", "Physical"))
	ability.anim = str(data.get("anim", ""))
	ability.anim_speed = float(data.get("anim_speed", 1.0))
	ability.fx_color = str(data.get("fx_color", ""))
	ability.fx_style = str(data.get("fx_style", ""))
	return ability


## Trail colour: the ability's own hex, else the school colour.
func trail_color() -> Color:
	var fallback: Color = UITokens.school_color(school)
	if fx_color == "":
		return fallback
	var parsed: Color = Color.from_string(fx_color, fallback)
	return parsed


## Which effect the VFX layer plays: the ability's own, else by ability kind.
func effect_style() -> String:
	if fx_style != "":
		return fx_style
	return "slash" if kind.begins_with("melee") else "cast"


func range_px() -> float:
	return range_tiles * CombatMath.TILE


func radius_px() -> float:
	return radius_tiles * CombatMath.TILE


func has_damage() -> bool:
	return damage_max > 0.0
