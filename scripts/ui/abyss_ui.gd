class_name AbyssUI
extends RefCounted
## Interface-only design tokens. Neither these styles nor their feedback know about game state.

const FONT := preload("res://assets/AbyssUI.otf")
const INK := Color("#e8f4f8")
const MUTE := Color("#a8c3d2")
const OFF := Color("#7c9aad")
const AQUA := Color("#76f2d3")
const PEACH := Color("#f9bb79")
const PINK := Color("#f87e95")
const VIOLET := Color("#d7a4ff")
const LIME := Color("#a4ffa0")
const SKY := Color("#87eafa")
const ALERT := Color("#ff5d73")
const HIT_FLASH := Color("#ff7684")
const RISK := Color("#ffe09a")
const BLOOD := Color("#ff8fc4")
const BG_MODAL := Color("#0c1a2a")
const BG_MODAL_DEEP := Color("#081320f7")
const BG_CARD := Color("#0f1d2ce6")
const BG_RAISED := Color("#152a3d")
const BG_SUNKEN := Color("#0a1623")
const BG_CONTROL := Color("#1a3341")
const BG_CONTROL_HOVER := Color("#264a5a")
const BG_CONTROL_DOWN := Color("#0d232e")
const BG_CONTROL_OFF := Color("#142434")
const BORDER := Color("#2c4f63")
const BORDER_SOFT := Color("#223c4e")
const BORDER_STRONG := Color("#3f6d83")
const TRACK := Color("#0b1826")
const TRACK_EDGE := Color("#2a4557")
const SHADE := Color(0.016, 0.035, 0.058, 0.80)
const SHADOW := Color("#00050d")
const PRESSURE_BG := Color("#101f31f2")
const PRESSURE_EDGE := Color("#3d6f7d")
const PRESSURE_DIVIDER := Color("#2f5263")
const MAP_EDGE := Color("#557987")
const MAP_TRAP_INK := Color("#ffb4a8")
const SURVIVAL_INK := Color("#afe9cc")
const SYNERGY_INK := Color("#a6eefa")
const BLOOD_INK := Color("#ffb0cd")
const TALENT_EXPLORATION := Color("#85ecdc")
const TALENT_MOTION := Color("#ffb78c")
const TALENT_CONTROL := Color("#b4b0ff")
const TALENT_SURVIVAL := Color("#b9e997")
const TALENT_WIRE_OFF := Color("#40566b")
const TALENT_SURVIVAL_EDGE := Color("#4a756a")
const TALENT_LEARNED := Color("#194044")
const TALENT_AVAILABLE := Color("#393241")
const TALENT_LOCKED := Color("#182b3f")
const TALENT_LOCKED_EDGE := Color("#344c61")
const RESIST_INK := Color("#b9ceff")
const WEAK_INK := Color("#ffc18b")
const COMBO_FROST := Color("#a3eaf9")
const COMBO_BAIT := Color("#ffb5e4")
const COMBO_ARC := Color("#bdb0ff")
const COMBO_BALANCED := Color("#f8d99d")
const COMBO_PRISM := Color("#9ee9c0")
const COMBO_SUPPRESS := Color("#ffac91")
const COMBO_FROST_SHOCK := Color("#8ee7ff")
const COMBO_ECHO_SHOCK := Color("#ffd09a")

const T_MICRO := 12
const T_NOTE := 13
const T_BODY := 15
const T_BODY_STRONG := 17
const T_SUBTITLE := 20
const T_CARD := 24
const T_WINDOW := 34
const T_TITLE := 52

static func box(bg: Color, edge: Color, radius: int = 12, width: int = 1) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(width)
	style.set_corner_radius_all(radius)
	style.anti_aliasing = true
	# These boxes are drawn around explicitly positioned HUD controls, not containers.
	# Content insets stay independent of stroke weight so hover and focus cannot resize buttons.
	for side in [SIDE_LEFT, SIDE_RIGHT, SIDE_TOP, SIDE_BOTTOM]:
		style.set_content_margin(side, 0.0)
	return style

static func glow(style: StyleBoxFlat, pixels: int, offset: Vector2, ink: Color) -> StyleBoxFlat:
	style.shadow_color = ink
	style.shadow_size = pixels
	style.shadow_offset = offset
	return style

static func card(edge: Color = BORDER) -> StyleBoxFlat:
	return glow(box(BG_CARD, edge), 7, Vector2(0,3), Color(SHADOW,0.38))

static func modal(accent: Color = BORDER_STRONG) -> StyleBoxFlat:
	return glow(box(BG_MODAL, accent, 16, 2), 26, Vector2(0,8), Color(SHADOW,0.58))

static func inset(edge: Color = BORDER_SOFT, radius: int = 10) -> StyleBoxFlat:
	return box(BG_SUNKEN, edge, radius)

static func keycap(tint: Color) -> StyleBoxFlat:
	return box(Color(tint,0.12), Color(tint,0.62), 6)

static func button_active(tint: Color) -> StyleBoxFlat:
	# Composite over the modal color, then keep the surface opaque for text contrast.
	var surface := BG_MODAL.lerp(tint, 0.20)
	return glow(box(surface, tint, 8, 2), 8, Vector2(0,2), Color(tint,0.24))

static func button_style(state: String, tint: Color = AQUA) -> StyleBoxFlat:
	match state:
		"hover": return glow(box(BG_CONTROL_HOVER, tint, 8), 8, Vector2(0,2), Color(tint,0.26))
		"pressed": return box(BG_CONTROL_DOWN, tint, 8, 2)
		"disabled": return box(BG_CONTROL_OFF, BORDER_SOFT, 8)
		"focus":
			var focus := box(Color.TRANSPARENT, INK, 8, 2)
			focus.draw_center = false
			return focus
		_: return glow(box(BG_CONTROL, Color(tint,0.55), 8), 4, Vector2(0,2), Color(SHADOW,0.34))

static func bar_fill(tint: Color) -> StyleBoxFlat:
	return glow(box(tint,tint,5,0), 3, Vector2.ZERO, Color(tint,0.32))

static func make_theme(hud: bool) -> Theme:
	var result := Theme.new()
	result.default_font = FONT
	result.default_font_size = T_BODY
	result.set_color("font_color", "Label", INK)
	if hud:
		result.set_color("font_shadow_color", "Label", Color(SHADOW,0.55))
		result.set_constant("shadow_offset_x", "Label", 1)
		result.set_constant("shadow_offset_y", "Label", 1)
	for state in ["normal", "hover", "pressed", "focus", "disabled"]:
		result.set_stylebox(state, "Button", button_style(state))
	result.set_color("font_color", "Button", INK)
	result.set_color("font_hover_color", "Button", INK)
	result.set_color("font_pressed_color", "Button", INK)
	result.set_color("font_disabled_color", "Button", OFF)
	result.set_stylebox("normal", "LineEdit", inset(BORDER_STRONG,7))
	var focus := box(Color.TRANSPARENT,AQUA,7,2)
	focus.draw_center = false
	result.set_stylebox("focus", "LineEdit", focus)
	result.set_color("font_color", "LineEdit", INK)
	result.set_color("font_placeholder_color", "LineEdit", MUTE)
	result.set_color("caret_color", "LineEdit", AQUA)
	result.set_color("font_color", "TooltipLabel", INK)
	var tooltip := box(BG_MODAL_DEEP,BORDER_STRONG,8)
	tooltip.content_margin_left = 9
	tooltip.content_margin_right = 9
	tooltip.content_margin_top = 6
	tooltip.content_margin_bottom = 6
	result.set_stylebox("panel", "TooltipPanel", tooltip)
	return result
