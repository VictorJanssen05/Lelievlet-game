class_name CourseUiStyle
extends RefCounted
## WP-3.1 — Gedeelde dark-glass stijl (zelfde look als hud_controller.gd) voor parkoers-HUD, keuzescherm en eindscherm.

const TEXT := Color(0.93, 0.95, 0.97)
const TEXT_DIM := Color(0.72, 0.78, 0.86)
const GOLD := Color(1.0, 0.82, 0.36)
const RED := Color(0.753, 0.224, 0.169)


static func glass_panel() -> PanelContainer:
	var p := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.035, 0.055, 0.10, 0.80)
	sb.border_color = Color(1.0, 0.86, 0.68, 0.24)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(12)
	sb.set_content_margin_all(12)
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.38)
	sb.shadow_size = 6
	sb.shadow_offset = Vector2(0, 2)
	p.add_theme_stylebox_override("panel", sb)
	return p


static func label(txt: String, font_size: int, col: Color = TEXT) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", col)
	return l


static func button(txt: String, font_size: int = 14, accent: bool = false) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_font_size_override("font_size", font_size)
	var sb := StyleBoxFlat.new()
	sb.bg_color = RED if accent else Color(0.04, 0.065, 0.12, 0.80)
	sb.border_color = Color(1.0, 0.84, 0.62, 0.30)
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(9)
	sb.set_content_margin_all(8)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = Color(0.85, 0.30, 0.22) if accent else Color(0.10, 0.15, 0.24, 0.90)
	sb_h.border_color = Color(1.0, 0.78, 0.42, 0.70)
	var sb_d := sb.duplicate() as StyleBoxFlat
	sb_d.bg_color = Color(0.06, 0.07, 0.10, 0.55)
	b.add_theme_stylebox_override("normal", sb)
	b.add_theme_stylebox_override("hover", sb_h)
	b.add_theme_stylebox_override("pressed", sb_h)
	b.add_theme_stylebox_override("disabled", sb_d)
	b.add_theme_color_override("font_disabled_color", Color(0.6, 0.6, 0.65))
	return b


## Volledig scherm donkere achtergrond met een gecentreerde kaart; geeft [achtergrond, VBox in de kaart].
static func modal(width: float) -> Array:
	var bg := ColorRect.new()
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.14, 0.58)
	bg.mouse_filter = Control.MOUSE_FILTER_STOP
	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg.add_child(center)
	var card := glass_panel()
	card.custom_minimum_size = Vector2(width, 0)
	center.add_child(card)
	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 10)
	card.add_child(vb)
	return [bg, vb]
