class_name SpecCatalog
extends RefCounted
## Loads data/specs.json into SpecDefinition objects (cached after first read).
##
## Data-driven on purpose: tuning numbers, costs and Haste flags is a JSON edit,
## never a code change.

const DATA_PATH := "res://data/specs.json"
const SPEC_ORDER: Array[String] = ["guardian", "fire"]

static var _cache: Dictionary = {}


static func load_all() -> Dictionary:
	if not _cache.is_empty():
		return _cache
	var file := FileAccess.open(DATA_PATH, FileAccess.READ)
	if file == null:
		push_error("SpecCatalog: cannot open %s" % DATA_PATH)
		return _cache
	var parsed: Variant = JSON.parse_string(file.get_as_text())
	file.close()
	if not parsed is Dictionary:
		push_error("SpecCatalog: %s is not a JSON object" % DATA_PATH)
		return _cache
	for spec_id: String in parsed.keys():
		_cache[spec_id] = _build_spec(spec_id, parsed[spec_id])
	return _cache


static func get_spec(spec_id: String) -> SpecDefinition:
	var specs: Dictionary = load_all()
	return specs.get(spec_id) as SpecDefinition


static func spec_ids() -> Array[String]:
	var ids: Array[String] = []
	var specs: Dictionary = load_all()
	for spec_id: String in SPEC_ORDER:
		if specs.has(spec_id):
			ids.append(spec_id)
	for spec_id: String in specs.keys():
		if not ids.has(spec_id):
			ids.append(spec_id)
	return ids


static func next_spec_id(current: String) -> String:
	var ids: Array[String] = spec_ids()
	if ids.is_empty():
		return current
	var index: int = ids.find(current)
	return ids[(index + 1) % ids.size()]


static func _build_spec(spec_id: String, data: Dictionary) -> SpecDefinition:
	var spec := SpecDefinition.new()
	spec.id = spec_id
	spec.display_name = str(data.get("name", spec_id.capitalize()))
	spec.role = str(data.get("class", "Warrior"))
	spec.blurb = str(data.get("blurb", ""))
	spec.stats = StatBlock.from_dict(data.get("stats", {}))
	spec.weapon = data.get("weapon", {})
	spec.resource = data.get("resource", {})
	for entry: Variant in data.get("class_abilities", []):
		if entry is Dictionary:
			spec.abilities.append(Ability.from_dict(entry))
	for entry: Variant in data.get("spec_abilities", data.get("abilities", [])):
		if entry is Dictionary:
			spec.abilities.append(Ability.from_dict(entry))
	spec.passives = data.get("passives", [])
	return spec
