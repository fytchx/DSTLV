class_name BagOverlay
extends Control
## Bag & character sheet, opened from the console header.
##
## Layout follows the HUD tokens: iron plate, one ember accent, five-step type
## scale. Everything shown is read from Inventory and PlayerCombat on refresh —
## tapping a row equips it, which pushes new totals into combat and redraws the
## sheet, so what the player sees can never disagree with the damage maths.

const PANEL_SIZE := Vector2(696, 750)
const ROW_HEIGHT := 54
const STAT_COL_WIDTH := 312.0
const STAT_ROW_HEIGHT := 34.0
const EQUIP_ROW_HEIGHT := 34.0
const BAG_SCROLL_RECT := Rect2(20, 458, 656, 268)

var inventory: Inventory
var combat: PlayerCombat

var _list: VBoxContainer
var _scroll: ScrollContainer
var _close: Button


func _ready() -> void:
	size = PANEL_SIZE
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build()


func bind(target_inventory: Inventory, target_combat: PlayerCombat) -> void:
	inventory = target_inventory
	combat = target_combat
	if inventory != null and not inventory.changed.is_connected(refresh):
		inventory.changed.connect(refresh)
	refresh()


func is_open() -> bool:
	return visible


func set_open(open: bool) -> void:
	visible = open
	if open:
		refresh()


func toggle() -> void:
	set_open(not visible)


func _build() -> void:
	_close = Button.new()
	_close.name = "CloseButton"
	_close.text = "X"
	_close.position = Vector2(632, 10)
	_close.size = Vector2(48, 44)
	_close.focus_mode = Control.FOCUS_NONE
	_close.add_theme_font_size_override("font_size", UITokens.FONT_BODY)
	_close.add_theme_color_override("font_color", UITokens.TEXT)
	_close.add_theme_color_override("font_hover_color", UITokens.ACCENT)
	_close.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER))
	_close.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT))
	_close.pressed.connect(func() -> void: set_open(false))
	add_child(_close)

	_scroll = ScrollContainer.new()
	_scroll.name = "BagScroll"
	_scroll.position = BAG_SCROLL_RECT.position
	_scroll.size = BAG_SCROLL_RECT.size
	_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(_scroll)

	_list = VBoxContainer.new()
	_list.name = "BagList"
	_list.custom_minimum_size = Vector2(BAG_SCROLL_RECT.size.x - 12.0, 0.0)
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", UITokens.SPACE_2)
	_scroll.add_child(_list)


func refresh() -> void:
	if inventory == null or combat == null:
		return
	for child: Node in _list.get_children():
		child.queue_free()
	if inventory.bag.is_empty():
		var empty := Label.new()
		empty.text = "Bag empty — break something and pick up its loot."
		empty.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
		empty.add_theme_color_override("font_color", UITokens.TEXT_DIM)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_list.add_child(empty)
	else:
		for item: LootItem in inventory.bag:
			_list.add_child(_make_row(item))
	queue_redraw()


func _make_row(item: LootItem) -> Button:
	var button := Button.new()
	button.text = "  [%s]  %s" % [item.slot_label().to_upper(), item.summary()]
	button.custom_minimum_size = Vector2(0, ROW_HEIGHT)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.focus_mode = Control.FOCUS_NONE
	button.clip_text = true
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.add_theme_font_size_override("font_size", UITokens.FONT_SMALL)
	button.add_theme_color_override("font_color", item.rarity_color())
	button.add_theme_color_override("font_hover_color", UITokens.TEXT)
	button.add_theme_color_override("font_pressed_color", UITokens.ACCENT)
	button.add_theme_stylebox_override("normal",
		UITokens.panel_style(UITokens.SURFACE_RAISED, UITokens.BORDER, UITokens.RADIUS_SM, 1))
	button.add_theme_stylebox_override("hover",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, item.rarity_color(), UITokens.RADIUS_SM, 2))
	button.add_theme_stylebox_override("pressed",
		UITokens.panel_style(UITokens.SURFACE_PRESSED, UITokens.ACCENT, UITokens.RADIUS_SM, 2))
	button.pressed.connect(_on_row_pressed.bind(item))
	return button


func _on_row_pressed(item: LootItem) -> void:
	if inventory == null:
		return
	inventory.equip(item)


func _draw() -> void:
	var font: Font = ThemeDB.fallback_font
	draw_style_box(UITokens.panel_style(Color(0.055, 0.06, 0.08, 1.0),
		UITokens.ACCENT, UITokens.RADIUS_LG, 3), Rect2(Vector2.ZERO, PANEL_SIZE))
	draw_string(font, Vector2(24, 44), "BAG & STATS",
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_TITLE, UITokens.TEXT)
	if inventory == null or combat == null:
		return
	draw_string(font, Vector2(392, 42), "%d GOLD" % inventory.gold,
		HORIZONTAL_ALIGNMENT_RIGHT, 228, UITokens.FONT_SMALL, UITokens.ACCENT)

	_draw_stats(font)

	draw_string(font, Vector2(24, 446), "BAG", HORIZONTAL_ALIGNMENT_LEFT, -1,
		UITokens.FONT_SMALL, UITokens.TEXT_MUTED)
	draw_string(font, Vector2(80, 446), "%d ITEMS · TAP TO EQUIP" % inventory.bag.size(),
		HORIZONTAL_ALIGNMENT_LEFT, -1, UITokens.FONT_MICRO, UITokens.TEXT_DIM)


func _draw_stats(font: Font) -> void:
	var stats: StatBlock = combat.stats
	if stats == null:
		return
	var cells: Array = [
		["HP", "%d / %d" % [int(ceil(combat.hp)), int(ceil(combat.max_hp()))], UITokens.TEXT],
		["ARMOR", "%d" % roundi(stats.armor), UITokens.TEXT],
		["STRENGTH", "%d" % roundi(stats.strength), UITokens.TEXT],
		["INTELLECT", "%d" % roundi(stats.intellect), UITokens.TEXT],
		["HASTE", "%d%%" % roundi(stats.haste * 100.0), UITokens.TEXT],
		["CRIT", "%d%%" % roundi(stats.crit_chance * 100.0), UITokens.TEXT],
		["WEAPON DPS", "%.1f" % combat.weapon_dps(), UITokens.ACCENT],
		["SPEED", "%.0f" % stats.move_speed, UITokens.TEXT],
	]
	for i in cells.size():
		var col: int = i % 2
		var row: int = i / 2
		var x: float = 20.0 + col * (STAT_COL_WIDTH + 16.0)
		var y: float = 68.0 + row * STAT_ROW_HEIGHT
		draw_rect(Rect2(x, y, STAT_COL_WIDTH, STAT_ROW_HEIGHT - 6.0),
			Color(0.14, 0.15, 0.19, 0.75))
		draw_string(font, Vector2(x + 12, y + 19), cells[i][0],
			HORIZONTAL_ALIGNMENT_LEFT, 140, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
		draw_string(font, Vector2(x + 140, y + 19), cells[i][1],
			HORIZONTAL_ALIGNMENT_RIGHT, STAT_COL_WIDTH - 152, UITokens.FONT_SMALL, cells[i][2])

	var hint_y: float = 68.0 + 4.0 * STAT_ROW_HEIGHT + 18.0
	draw_string(font, Vector2(22, hint_y), "EQUIPPED", HORIZONTAL_ALIGNMENT_LEFT, -1,
		UITokens.FONT_SMALL, UITokens.TEXT_MUTED)
	# Tier accent: the sheet states how upgraded the cosmetic set is, in the
	# same colour the rig glows with.
	var tier: int = combat.gear_tier
	var tier_color: Color = UITokens.TEXT_DIM.lerp(UITokens.ACCENT, float(tier - 1) / 2.0)
	draw_string(font, Vector2(120, hint_y), "TIER %d" % tier,
		HORIZONTAL_ALIGNMENT_LEFT, 120, UITokens.FONT_SMALL, tier_color)
	var slot_y: float = hint_y + 10.0
	for slot: String in Inventory.SLOTS:
		var item: LootItem = inventory.equipped_in(slot)
		var rect := Rect2(20, slot_y, 656, EQUIP_ROW_HEIGHT - 6.0)
		draw_rect(rect, Color(0.12, 0.13, 0.17, 0.6))
		draw_string(font, Vector2(32, slot_y + 19), LootItem.SLOT_LABELS[slot].to_upper(),
			HORIZONTAL_ALIGNMENT_LEFT, 130, UITokens.FONT_MICRO, UITokens.TEXT_MUTED)
		if item != null:
			draw_string(font, Vector2(168, slot_y + 19), item.display_name,
				HORIZONTAL_ALIGNMENT_LEFT, 300, UITokens.FONT_SMALL, item.rarity_color())
			draw_string(font, Vector2(472, slot_y + 19), item.bonus_text(),
				HORIZONTAL_ALIGNMENT_RIGHT, 192, UITokens.FONT_MICRO, UITokens.TEXT_DIM)
		else:
			draw_string(font, Vector2(168, slot_y + 19), "— empty —",
				HORIZONTAL_ALIGNMENT_LEFT, 300, UITokens.FONT_SMALL, UITokens.TEXT_DIM)
		slot_y += EQUIP_ROW_HEIGHT
