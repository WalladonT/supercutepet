extends RefCounted
const INK = Color("55435e")
const CREAM = Color("faf3e9")
const CORAL = Color("d6667e")
const MINT = Color("70a994")
const GOLD = Color("b98728")
const BLUE = Color("659fc1")
static func build() -> Theme:
	var ui_theme: Theme = Theme.new()
	ui_theme.default_font_size = 18
	ui_theme.set_color("font_color", "Label", INK)
	ui_theme.set_color("font_color", "Button", INK)
	ui_theme.set_color("font_hover_color", "Button", INK)
	ui_theme.set_color("font_pressed_color", "Button", INK)
	ui_theme.set_color("font_disabled_color", "Button", Color("a99da9"))
	ui_theme.set_stylebox("normal", "Button", box(Color("f2e4e5"), 12))
	ui_theme.set_stylebox("hover", "Button", box(Color("f8e9eb"), 12))
	ui_theme.set_stylebox("pressed", "Button", box(Color("e6b9c7"), 14))
	ui_theme.set_stylebox("disabled", "Button", box(Color("eee9e6"), 14))
	ui_theme.set_stylebox("focus", "Button", box(Color(0,0,0,0), 14, Color("9b7daf")))
	ui_theme.set_color("font_focus_color", "Button", INK)
	ui_theme.set_color("font_color", "OptionButton", INK)
	ui_theme.set_color("font_hover_color", "OptionButton", INK)
	ui_theme.set_color("font_focus_color", "OptionButton", INK)
	var dialog_frame: StyleBoxFlat = box(Color("fffaf4"), 16, Color("d8c8df"))
	dialog_frame.expand_margin_top = 36
	dialog_frame.expand_margin_left = 8
	dialog_frame.expand_margin_right = 8
	dialog_frame.expand_margin_bottom = 8
	ui_theme.set_stylebox("embedded_border", "Window", dialog_frame)
	ui_theme.set_color("title_color", "Window", INK)
	ui_theme.set_color("title_outline_modulate", "Window", Color.TRANSPARENT)
	ui_theme.set_stylebox("panel", "AcceptDialog", box(Color("fffaf4"), 16))
	ui_theme.set_stylebox("panel", "PopupMenu", box(Color("fffaf4"), 12))
	ui_theme.set_color("font_color", "PopupMenu", INK)
	ui_theme.set_stylebox("panel", "TooltipPanel", StyleBoxEmpty.new())
	return ui_theme

static func box(color: Color, radius: int = 22, border: Color = Color.TRANSPARENT) -> StyleBoxFlat:
	var s: StyleBoxFlat = StyleBoxFlat.new()
	s.bg_color = color
	s.set_corner_radius_all(radius)
	s.set_border_width_all(2)
	s.border_color = border
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 8
	s.content_margin_bottom = 8
	return s
