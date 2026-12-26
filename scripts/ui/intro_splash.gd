class_name IntroSplash
extends CanvasLayer

signal intro_finished()

const TYPED_PHRASE := "Developed by"
const STUDIO_NAME := "DJ Nightmare"

var _bg: ColorRect
var _tl_holder: Control
var _typed_label: Label
var _cursor_rect: ColorRect
var _br_holder: Control
var _studio_label: Label
var _accent_line: ColorRect

var _sfx: SoundManager = null
var _mono_font: Font = null
var _blink_active: bool = false
var _blink_timer: float = 0.0
var _is_done: bool = false
var _skip_requested: bool = false


func setup(p_sfx: SoundManager) -> void:
	_sfx = p_sfx


func _ready() -> void:
	layer = 100
	if ResourceLoader.exists("res://assets/fonts/JetBrainsMono.ttf"):
		_mono_font = load("res://assets/fonts/JetBrainsMono.ttf")
	elif ResourceLoader.exists("res://assets/fonts/Inter.ttf"):
		_mono_font = load("res://assets/fonts/Inter.ttf")

	_build_layout()
	_play_sequence()


func _build_layout() -> void:
	# Pure pitch-black full-screen canvas
	_bg = ColorRect.new()
	_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	_bg.color = Color(0.0, 0.0, 0.0, 1.0)
	_bg.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_bg)

	# ------------------------------------------------------------------
	# TOP-LEFT QUADRANT (0%..50% X, 0%..50% Y) — Digital Typewriter
	# ------------------------------------------------------------------
	var tl_quad := CenterContainer.new()
	tl_quad.anchor_left = 0.0
	tl_quad.anchor_right = 0.5
	tl_quad.anchor_top = 0.0
	tl_quad.anchor_bottom = 0.5
	tl_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(tl_quad)

	# Fixed-width centered holder so characters type cleanly left-to-right with zero jitter
	_tl_holder = Control.new()
	_tl_holder.custom_minimum_size = Vector2(360, 64)
	_tl_holder.modulate.a = 0.0
	_tl_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_quad.add_child(_tl_holder)

	var tl_hbox := HBoxContainer.new()
	tl_hbox.set_anchors_preset(Control.PRESET_FULL_RECT)
	tl_hbox.alignment = BoxContainer.ALIGNMENT_BEGIN
	tl_hbox.add_theme_constant_override("separation", 4)
	tl_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tl_holder.add_child(tl_hbox)

	_typed_label = Label.new()
	_typed_label.text = ""
	_typed_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_typed_label.add_theme_font_size_override("font_size", 42)
	_typed_label.add_theme_color_override("font_color", Color(0.93, 0.94, 0.96, 1.0))
	if _mono_font != null:
		_typed_label.add_theme_font_override("font", _mono_font)
	tl_hbox.add_child(_typed_label)

	var cursor_wrap := CenterContainer.new()
	cursor_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl_hbox.add_child(cursor_wrap)

	_cursor_rect = ColorRect.new()
	_cursor_rect.custom_minimum_size = Vector2(4, 44)
	_cursor_rect.color = Color(0.95, 0.96, 0.98, 1.0)
	_cursor_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	cursor_wrap.add_child(_cursor_rect)

	# ------------------------------------------------------------------
	# BOTTOM-RIGHT QUADRANT (50%..100% X, 50%..100% Y) — Minimalist Fade
	# ------------------------------------------------------------------
	var br_quad := CenterContainer.new()
	br_quad.anchor_left = 0.5
	br_quad.anchor_right = 1.0
	br_quad.anchor_top = 0.5
	br_quad.anchor_bottom = 1.0
	br_quad.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bg.add_child(br_quad)

	var br_vbox := VBoxContainer.new()
	br_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	br_vbox.add_theme_constant_override("separation", 12)
	br_vbox.modulate.a = 0.0
	br_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_quad.add_child(br_vbox)
	_br_holder = br_vbox

	_studio_label = Label.new()
	_studio_label.text = STUDIO_NAME
	_studio_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_studio_label.add_theme_font_size_override("font_size", 54)
	_studio_label.add_theme_color_override("font_color", Color(0.97, 0.97, 0.99, 1.0))
	if _mono_font != null:
		var fv := FontVariation.new()
		fv.base_font = _mono_font
		fv.spacing_glyph = 4
		_studio_label.add_theme_font_override("font", fv)
	br_vbox.add_child(_studio_label)

	# Ultra-minimalist hairline accent beneath DJ Nightmare
	var line_center := CenterContainer.new()
	line_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	br_vbox.add_child(line_center)

	_accent_line = ColorRect.new()
	_accent_line.custom_minimum_size = Vector2(0, 2)
	_accent_line.color = Color(0.92, 0.93, 0.96, 0.38)
	_accent_line.mouse_filter = Control.MOUSE_FILTER_IGNORE
	line_center.add_child(_accent_line)


func _process(delta: float) -> void:
	if _blink_active and _cursor_rect != null:
		_blink_timer += delta
		# Crisp digital terminal blink (~50% duty cycle)
		var cycle := fmod(_blink_timer, 0.56)
		_cursor_rect.modulate.a = 1.0 if cycle < 0.32 else 0.08


func _input(event: InputEvent) -> void:
	if _is_done or _skip_requested:
		return
	var wants_skip := false
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		wants_skip = true
	elif event is InputEventKey and event.pressed and not event.echo:
		if event.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER, KEY_ESCAPE]:
			wants_skip = true
	if wants_skip:
		get_viewport().set_input_as_handled()
		_skip_intro()


func _wait_or_skip(seconds: float) -> bool:
	var elapsed := 0.0
	while elapsed < seconds:
		if _skip_requested or _is_done:
			return false
		await get_tree().process_frame
		# Clamp delta so cold-start 3D asset loading spikes never skip intro beats!
		elapsed += minf(get_process_delta_time(), 0.05)
	return not _skip_requested and not _is_done


func _play_sequence() -> void:
	# 1. Open on pure black screen
	if not await _wait_or_skip(0.45):
		return

	# 2. Reveal blinking digital cursor in center of Top-Left Quadrant
	_blink_active = true
	_blink_timer = 0.0
	var tw_in := create_tween()
	tw_in.tween_property(_tl_holder, "modulate:a", 1.0, 0.25)
	if not await _wait_or_skip(0.55):
		return

	# 3. Type "Developed by" on the digital typewriter
	for i in range(TYPED_PHRASE.length()):
		if _skip_requested or _is_done:
			return
		var ch := TYPED_PHRASE.substr(i, 1)
		_typed_label.text = TYPED_PHRASE.substr(0, i + 1)
		_blink_timer = 0.0 # Keep cursor lit on each keystroke like a real terminal
		_cursor_rect.modulate.a = 1.0
		if ch != " " and _sfx != null:
			_sfx.play_sfx("intro_keytick", -7.5, 0.08)
		var char_delay := 0.11 if ch == " " else 0.078
		if not await _wait_or_skip(char_delay):
			return

	# 4. Hold briefly with cursor blinking
	if not await _wait_or_skip(0.95):
		return

	# 5. Fade "Developed by" smoothly to pure black
	var tw_tl_out := create_tween()
	tw_tl_out.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tw_tl_out.tween_property(_tl_holder, "modulate:a", 0.0, 0.65)
	if not await _wait_or_skip(0.75):
		return
	_blink_active = false

	# 6. Clean beat of pure black
	if not await _wait_or_skip(0.35):
		return

	# 7. Fade in "DJ Nightmare" in center of Bottom-Right Quadrant (NO typing!)
	if _sfx != null:
		_sfx.play_sfx("intro_reveal", -6.0, 0.0)
	var tw_br_in := create_tween().set_parallel(true)
	tw_br_in.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw_br_in.tween_property(_br_holder, "modulate:a", 1.0, 1.05)
	tw_br_in.tween_property(_accent_line, "custom_minimum_size:x", 410.0, 1.15)
	if not await _wait_or_skip(2.40):
		return

	# 8. Fade "DJ Nightmare" smoothly to black
	var tw_br_out := create_tween()
	tw_br_out.set_ease(Tween.EASE_IN_OUT).set_trans(Tween.TRANS_CUBIC)
	tw_br_out.tween_property(_br_holder, "modulate:a", 0.0, 0.75)
	if not await _wait_or_skip(0.90):
		return

	# 9. Dissolve black curtain seamlessly into Royal Palace 3D
	_finish_with_fade(0.65)


func _skip_intro() -> void:
	_skip_requested = true
	_blink_active = false
	_finish_with_fade(0.28)


func _finish_with_fade(duration: float) -> void:
	if _is_done:
		return
	_is_done = true
	intro_finished.emit()
	_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var tw := create_tween()
	tw.set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_CUBIC)
	tw.tween_property(_bg, "modulate:a", 0.0, duration)
	tw.finished.connect(queue_free)
