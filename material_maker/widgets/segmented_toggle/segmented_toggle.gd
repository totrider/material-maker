extends CheckBox

# Custom (C9): an On / Off segmented switch used for boolean parameters in graph nodes instead of a check box.
# It stays a CheckBox (same signals and button_pressed), so every code path that handles check boxes keeps working;
# only the drawing is replaced. It is drawn with the float edit's own style boxes, so it follows the theme.

const THEME_TYPE := "MM_NodeFloatEdit"

func _init() -> void:
	text = ""
	custom_minimum_size = Vector2(70, 20)
	var empty_style := StyleBoxEmpty.new()
	for s in ["normal", "hover", "pressed", "hover_pressed", "focus", "disabled",
			"normal_mirrored", "hover_mirrored", "pressed_mirrored", "hover_pressed_mirrored", "disabled_mirrored"]:
		add_theme_stylebox_override(s, empty_style)
	var empty_icon := ImageTexture.create_from_image(Image.create(1, 1, false, Image.FORMAT_RGBA8))
	for i in ["checked", "unchecked", "checked_disabled", "unchecked_disabled",
			"radio_checked", "radio_unchecked", "radio_checked_disabled", "radio_unchecked_disabled"]:
		add_theme_icon_override(i, empty_icon)
	toggled.connect(func(_on : bool): queue_redraw())
	mouse_entered.connect(queue_redraw)
	mouse_exited.connect(queue_redraw)

func _draw() -> void:
	var whole := Rect2(Vector2.ZERO, size)
	var half_width : float = floor(size.x * 0.5)
	# "On" is the left half, "Off" the right half
	var on_rect := Rect2(0, 0, half_width, size.y)
	var off_rect := Rect2(half_width, 0, size.x - half_width, size.y)
	var track : StyleBox = get_theme_stylebox("normal", THEME_TYPE) if has_theme_stylebox("normal", THEME_TYPE) else null
	var fill : StyleBox = get_theme_stylebox("fill_normal", THEME_TYPE) if has_theme_stylebox("fill_normal", THEME_TYPE) else null
	if track != null:
		draw_style_box(track, whole)
	else:
		draw_rect(whole, Color(0.5, 0.5, 0.5, 0.2))
	var selected : Rect2 = on_rect if button_pressed else off_rect
	if fill != null:
		draw_style_box(fill, selected)
	else:
		draw_rect(selected, Color(0.5, 0.5, 0.5, 0.5))
	var font : Font = get_theme_font("font", THEME_TYPE) if has_theme_font("font", THEME_TYPE) else get_theme_default_font()
	var font_size : int = 13
	var color : Color = get_theme_color("font_color", "Label")
	var dim : Color = Color(color, 0.4)
	var baseline : float = (size.y + font.get_ascent(font_size) - font.get_descent(font_size)) * 0.5
	draw_string(font, Vector2(on_rect.position.x, baseline), "On", HORIZONTAL_ALIGNMENT_CENTER, on_rect.size.x, font_size, color if button_pressed else dim)
	draw_string(font, Vector2(off_rect.position.x, baseline), "Off", HORIZONTAL_ALIGNMENT_CENTER, off_rect.size.x, font_size, dim if button_pressed else color)
