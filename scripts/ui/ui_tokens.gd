class_name UITokens
extends RefCounted
## Single source of truth for HUD colour, type scale, spacing and radii.
##
## Direction: dark iron + one amber ember accent. Everything the HUD draws or
## styles reads from here so no screen invents a one-off colour or size.

# --- Surfaces & lines -------------------------------------------------------
const BG := Color(0.055, 0.06, 0.075)          # deepest iron, behind the arena
const SURFACE := Color(0.10, 0.105, 0.13)      # console plate
const SURFACE_RAISED := Color(0.145, 0.15, 0.185)
const SURFACE_PRESSED := Color(0.19, 0.18, 0.20)
const BORDER := Color(0.26, 0.275, 0.33)
const BORDER_STRONG := Color(0.42, 0.44, 0.51)

# --- Text -------------------------------------------------------------------
const TEXT := Color(0.91, 0.92, 0.95)          # 15.5:1 on SURFACE
const TEXT_MUTED := Color(0.64, 0.67, 0.74)    # 6.4:1 on SURFACE
const TEXT_DIM := Color(0.47, 0.50, 0.57)      # 3.1:1 — non-essential only

# --- Accent & semantics -----------------------------------------------------
const ACCENT := Color(0.85, 0.60, 0.28)        # ember amber
const ACCENT_DIM := Color(0.55, 0.39, 0.19)
const HEALTH := Color(0.73, 0.27, 0.22)
const HEALTH_MISS := Color(0.24, 0.12, 0.12)
const RAGE := Color(0.80, 0.29, 0.19)
const MANA := Color(0.30, 0.49, 0.86)
const SHIELD := Color(0.80, 0.72, 0.42)
const FIRE := Color(0.95, 0.48, 0.18)
const PHYSICAL := Color(0.85, 0.86, 0.90)
const CRIT := Color(1.0, 0.80, 0.30)
const DANGER := Color(0.86, 0.33, 0.28)
const READY := Color(0.46, 0.78, 0.52)
const GUARD := Color(0.55, 0.72, 0.90)
const COOLDOWN_VEIL := Color(0.02, 0.02, 0.04, 0.66)

# --- Type scale (five steps) ------------------------------------------------
const FONT_MICRO := 12
const FONT_SMALL := 15
const FONT_BODY := 18
const FONT_TITLE := 24
const FONT_DISPLAY := 34

# --- Spacing (4px base) & radii --------------------------------------------
const SPACE_1 := 4
const SPACE_2 := 8
const SPACE_3 := 12
const SPACE_4 := 16
const SPACE_6 := 24
const RADIUS_SM := 8
const RADIUS_LG := 14

# --- Motion -----------------------------------------------------------------
const MOTION_FAST := 0.12
const MOTION_MED := 0.24
const MOTION_SLOW := 0.40


static func panel_style(bg: Color = SURFACE,
		border: Color = BORDER,
		radius: int = RADIUS_LG,
		border_width: int = 2) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(radius)
	box.content_margin_left = SPACE_3
	box.content_margin_right = SPACE_3
	box.content_margin_top = SPACE_2
	box.content_margin_bottom = SPACE_2
	return box


static func school_color(school: String) -> Color:
	match school:
		"Fire":
			return FIRE
		"Frost":
			return Color(0.42, 0.72, 0.92)
		"Shadow":
			return Color(0.62, 0.42, 0.82)
		"Holy":
			return Color(0.94, 0.86, 0.52)
		"Arcane":
			return Color(0.62, 0.52, 0.95)
		_:
			return PHYSICAL
