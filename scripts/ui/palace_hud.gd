class_name PalaceHUD
extends CanvasLayer

signal start_match_requested(player_count: int, difficulty: int, back_style: String)
signal setup_auto_pick_requested()
signal setup_confirm_requested()
signal play_selected_requested()
signal pickup_pile_requested()
signal hint_requested()
signal camera_cycle_requested()
signal speed_cycle_requested()
signal mute_toggled(muted: bool)
signal back_style_changed(style: String)
signal return_to_menu_requested()
signal play_again_requested()

const COL_BG_DARK := Color(0.055, 0.085, 0.075, 0.90)
const COL_BG_CARD := Color(0.08, 0.13, 0.11, 0.94)
const COL_GOLD := Color(0.92, 0.76, 0.34, 1.0)
const COL_GOLD_DIM := Color(0.68, 0.56, 0.26, 0.75)
const COL_EMERALD := Color(0.14, 0.52, 0.34, 1.0)
const COL_CRIMSON := Color(0.74, 0.20, 0.22, 1.0)
const COL_AMBER := Color(0.88, 0.48, 0.14, 1.0)
const COL_TEXT := Color(0.96, 0.94, 0.89, 1.0)
const COL_MUTED := Color(0.75, 0.78, 0.74, 1.0)

var font_display: Font = null
var font_body: Font = null

var selected_player_count: int = 4
var selected_difficulty: int = BotAI.Difficulty.ROYAL_GUARD
var selected_back_style: String = "red"
var guided_hints_enabled: bool = true
var is_muted: bool = false

# Root overlays
var _menu_overlay: Control
var _game_hud: Control
var _rules_modal: Control
var _gameover_modal: Control

# Menu controls
var _player_btns: Array[Button] = []
var _diff_btns: Array[Button] = []
var _back_btns: Array[Button] = []
var _hints_btn: Button

# Top bar & opponents
var _turn_badge_panel: PanelContainer
var _turn_badge_label: Label
var _target_pill_label: Label
var _pile_counts_label: Label
var _camera_btn: Button
var _speed_btn: Button
var _mute_btn: Button
var _opponents_hbox: HBoxContainer
var _opponent_cards: Dictionary = {} # player_index -> Dictionary of labels/panel

# Announcements & hover inspector
var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _banner_tween: Tween = null
var _hover_tooltip_panel: PanelContainer
var _hover_tooltip_label: Label

# Bottom idiot-proof coach & action bar
var _coach_label: Label
var _setup_auto_btn: Button
var _setup_confirm_btn: Button
var _play_btn: Button
var _pickup_btn: Button
var _hint_btn: Button

# Game over controls
var _go_title: Label
var _go_subtitle: Label
var _go_stats: Label


func _ready() -> void:
	layer = 10
	if ResourceLoader.exists("res://assets/fonts/Cinzel.ttf"):
		font_display = load("res://assets/fonts/Cinzel.ttf")
	if ResourceLoader.exists("res://assets/fonts/Inter.ttf"):
		font_body = load("res://assets/fonts/Inter.ttf")

	_build_game_hud()
	_build_menu_overlay()
	_build_rules_modal()
	_build_gameover_modal()

	show_menu()


func _make_panel_style(bg: Color, border: Color, radius: int = 12, border_w: int = 2, pad_h: int = 14, pad_v: int = 10) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
	sb.shadow_size = 10
	sb.shadow_offset = Vector2(0, 4)
	return sb


func _style_button(btn: Button, bg: Color, border: Color, text_col: Color = COL_TEXT, font_sz: int = 16, use_display: bool = false) -> void:
	var normal := _make_panel_style(bg, border, 10, 2, 16, 9)
	var hover := _make_panel_style(bg.lightened(0.14), COL_GOLD, 10, 2, 16, 9)
	var pressed := _make_panel_style(bg.darkened(0.12), COL_GOLD, 10, 2, 16, 9)
	var disabled := _make_panel_style(Color(0.14, 0.16, 0.15, 0.65), Color(0.35, 0.35, 0.35, 0.4), 10, 1, 16, 9)
	btn.add_theme_stylebox_override("normal", normal)
	btn.add_theme_stylebox_override("hover", hover)
	btn.add_theme_stylebox_override("pressed", pressed)
	btn.add_theme_stylebox_override("focus", hover)
	btn.add_theme_stylebox_override("disabled", disabled)
	btn.add_theme_color_override("font_color", text_col)
	btn.add_theme_color_override("font_hover_color", Color.WHITE)
	btn.add_theme_color_override("font_pressed_color", COL_GOLD)
	btn.add_theme_color_override("font_disabled_color", Color(0.55, 0.56, 0.54, 0.7))
	btn.add_theme_font_size_override("font_size", font_sz)
	if use_display and font_display != null:
		btn.add_theme_font_override("font", font_display)
	elif font_body != null:
		btn.add_theme_font_override("font", font_body)
	btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func _make_label(txt: String, size: int = 16, col: Color = COL_TEXT, use_display: bool = false) -> Label:
	var lbl := Label.new()
	lbl.text = txt
	lbl.add_theme_font_size_override("font_size", size)
	lbl.add_theme_color_override("font_color", col)
	if use_display and font_display != null:
		lbl.add_theme_font_override("font", font_display)
	elif font_body != null:
		lbl.add_theme_font_override("font", font_body)
	return lbl


func _build_menu_overlay() -> void:
	_menu_overlay = Control.new()
	_menu_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_menu_overlay)

	# Subtle vignette backdrop so the live 3D candlelit Palace Table shines behind the menu
	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.02, 0.035, 0.03, 0.42)
	_menu_overlay.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_menu_overlay.add_child(center)

	var card := PanelContainer.new()
	card.custom_minimum_size = Vector2(620, 0)
	card.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.09, 0.075, 0.92), COL_GOLD, 18, 2, 34, 28))
	center.add_child(card)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	card.add_child(vbox)

	# Crown Header
	var crown_lbl := _make_label("ROYAL PALACE", 44, COL_GOLD, true)
	crown_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(crown_lbl)

	var tagline := _make_label("Be the first to play all of your cards to rule the Palace!", 16, COL_TEXT, false)
	tagline.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(tagline)

	var div1 := HSeparator.new()
	div1.modulate = COL_GOLD_DIM
	vbox.add_child(div1)

	# Players Selector (2..6)
	var p_lbl := _make_label("NUMBER OF PLAYERS  (2P = 1 Deck • 3–6P = 2 Decks)", 13, COL_GOLD, true)
	vbox.add_child(p_lbl)

	var p_row := HBoxContainer.new()
	p_row.add_theme_constant_override("separation", 8)
	p_row.alignment = BoxContainer.ALIGNMENT_CENTER
	vbox.add_child(p_row)
	_player_btns.clear()
	for cnt in [2, 3, 4, 5, 6]:
		var btn := Button.new()
		btn.text = "%d Players" % cnt
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			selected_player_count = cnt
			_refresh_menu_button_styles()
		)
		p_row.add_child(btn)
		_player_btns.append(btn)

	# Bot Skill Selector
	var d_lbl := _make_label("BOT OPPONENT SKILL", 13, COL_GOLD, true)
	vbox.add_child(d_lbl)

	var d_row := HBoxContainer.new()
	d_row.add_theme_constant_override("separation", 10)
	vbox.add_child(d_row)
	_diff_btns.clear()
	var diff_names := ["Casual", "Royal Guard", "Grandmaster"]
	for idx in range(3):
		var btn := Button.new()
		btn.text = diff_names[idx]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(func() -> void:
			selected_difficulty = idx
			_refresh_menu_button_styles()
		)
		d_row.add_child(btn)
		_diff_btns.append(btn)

	# Card Back & Guided Hints Row
	var opt_row := HBoxContainer.new()
	opt_row.add_theme_constant_override("separation", 12)
	vbox.add_child(opt_row)

	var back_box := VBoxContainer.new()
	back_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	back_box.add_theme_constant_override("separation", 6)
	opt_row.add_child(back_box)
	back_box.add_child(_make_label("CARD BACK", 13, COL_GOLD, true))
	var back_row := HBoxContainer.new()
	back_row.add_theme_constant_override("separation", 8)
	back_box.add_child(back_row)
	_back_btns.clear()
	for pair in [["Royal Crimson", "red"], ["Sapphire Crown", "blue"]]:
		var btn := Button.new()
		btn.text = pair[0]
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style_key: String = pair[1]
		btn.pressed.connect(func() -> void:
			selected_back_style = style_key
			_refresh_menu_button_styles()
			back_style_changed.emit(style_key)
		)
		back_row.add_child(btn)
		_back_btns.append(btn)

	var hint_box := VBoxContainer.new()
	hint_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint_box.add_theme_constant_override("separation", 6)
	opt_row.add_child(hint_box)
	hint_box.add_child(_make_label("GUIDED COACH", 13, COL_GOLD, true))
	_hints_btn = Button.new()
	_hints_btn.text = "Guided Hints: ON"
	_hints_btn.pressed.connect(func() -> void:
		guided_hints_enabled = not guided_hints_enabled
		_refresh_menu_button_styles()
	)
	hint_box.add_child(_hints_btn)

	# Quick Idiot-Proof Power Cheat Strip
	var cheat_panel := PanelContainer.new()
	cheat_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.12, 0.85), COL_GOLD_DIM, 10, 1, 14, 10))
	vbox.add_child(cheat_panel)
	var cheat_lbl := _make_label(
		"QUICK RULES:  Play equal or higher (3 → A)  •  2 = Reset pile to 2  •  10 = Burn pile & go again!  •  4 of a kind = Burn pile!",
		13, Color(0.95, 0.92, 0.80), false
	)
	cheat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cheat_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	cheat_panel.add_child(cheat_lbl)

	# CTA Buttons
	var cta_row := HBoxContainer.new()
	cta_row.add_theme_constant_override("separation", 14)
	vbox.add_child(cta_row)

	var play_now := Button.new()
	play_now.text = "PLAY ROYAL PALACE"
	play_now.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_now.custom_minimum_size = Vector2(0, 54)
	_style_button(play_now, Color(0.68, 0.50, 0.14, 0.98), COL_GOLD, Color(0.06, 0.05, 0.02), 20, true)
	play_now.pressed.connect(func() -> void:
		start_match_requested.emit(selected_player_count, selected_difficulty, selected_back_style)
	)
	cta_row.add_child(play_now)

	var how_btn := Button.new()
	how_btn.text = "Full Rules"
	how_btn.custom_minimum_size = Vector2(145, 54)
	_style_button(how_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 16, false)
	how_btn.pressed.connect(func() -> void: _rules_modal.visible = true)
	cta_row.add_child(how_btn)

	_refresh_menu_button_styles()


func _refresh_menu_button_styles() -> void:
	var counts := [2, 3, 4, 5, 6]
	for i in range(_player_btns.size()):
		var active: bool = (counts[i] == selected_player_count)
		_style_button(_player_btns[i], COL_EMERALD if active else COL_BG_CARD, COL_GOLD if active else COL_GOLD_DIM, Color.WHITE if active else COL_MUTED, 14)

	for i in range(_diff_btns.size()):
		var active: bool = (i == selected_difficulty)
		_style_button(_diff_btns[i], COL_EMERALD if active else COL_BG_CARD, COL_GOLD if active else COL_GOLD_DIM, Color.WHITE if active else COL_MUTED, 14)

	var styles := ["red", "blue"]
	for i in range(_back_btns.size()):
		var active: bool = (styles[i] == selected_back_style)
		_style_button(_back_btns[i], COL_EMERALD if active else COL_BG_CARD, COL_GOLD if active else COL_GOLD_DIM, Color.WHITE if active else COL_MUTED, 14)

	_hints_btn.text = "Guided Hints: ON" if guided_hints_enabled else "Guided Hints: OFF"
	_style_button(_hints_btn, COL_EMERALD if guided_hints_enabled else COL_BG_CARD, COL_GOLD if guided_hints_enabled else COL_GOLD_DIM, Color.WHITE if guided_hints_enabled else COL_MUTED, 14)


func _build_game_hud() -> void:
	_game_hud = Control.new()
	_game_hud.set_anchors_preset(Control.PRESET_FULL_RECT)
	_game_hud.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_game_hud)

	# 1. TOP BAR
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.0
	top_bar.anchor_right = 1.0
	top_bar.anchor_top = 0.0
	top_bar.anchor_bottom = 0.0
	top_bar.offset_left = 14
	top_bar.offset_right = -14
	top_bar.offset_top = 10
	top_bar.offset_bottom = 66
	top_bar.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_GOLD_DIM, 12, 1, 14, 8))
	_game_hud.add_child(top_bar)

	var top_hbox := HBoxContainer.new()
	top_hbox.add_theme_constant_override("separation", 12)
	top_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	top_bar.add_child(top_hbox)

	# Active Turn Pill
	_turn_badge_panel = PanelContainer.new()
	_turn_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_EMERALD, COL_GOLD, 8, 2, 14, 4))
	top_hbox.add_child(_turn_badge_panel)
	_turn_badge_label = _make_label("YOUR TURN", 15, Color.WHITE, true)
	_turn_badge_panel.add_child(_turn_badge_label)

	# Target Rule Pill (centerpiece clarity!)
	var target_panel := PanelContainer.new()
	target_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	target_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.08, 0.14, 0.12, 0.9), COL_GOLD_DIM, 8, 1, 14, 4))
	top_hbox.add_child(target_panel)
	var target_hbox := HBoxContainer.new()
	target_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	target_hbox.add_theme_constant_override("separation", 20)
	target_panel.add_child(target_hbox)

	_target_pill_label = _make_label("PLAY: ANY CARD", 15, COL_GOLD, false)
	target_hbox.add_child(_target_pill_label)
	_pile_counts_label = _make_label("Draw: 52  •  Discard: 0  •  Burned: 0", 14, COL_MUTED, false)
	target_hbox.add_child(_pile_counts_label)

	# Toolbar utility buttons
	_hint_btn = Button.new()
	_hint_btn.text = "Hint (H)"
	_style_button(_hint_btn, Color(0.11, 0.34, 0.38, 0.92), Color(0.32, 0.88, 0.88), Color.WHITE, 13)
	_hint_btn.pressed.connect(func() -> void: hint_requested.emit())
	top_hbox.add_child(_hint_btn)

	var rules_btn := Button.new()
	rules_btn.text = "Rules (R)"
	_style_button(rules_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 13)
	rules_btn.pressed.connect(func() -> void: toggle_rules_modal())
	top_hbox.add_child(rules_btn)

	_camera_btn = Button.new()
	_camera_btn.text = "Cam: Royal"
	_style_button(_camera_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 13)
	_camera_btn.pressed.connect(func() -> void: camera_cycle_requested.emit())
	top_hbox.add_child(_camera_btn)

	_speed_btn = Button.new()
	_speed_btn.text = "Speed: 1x"
	_style_button(_speed_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 13)
	_speed_btn.pressed.connect(func() -> void: speed_cycle_requested.emit())
	top_hbox.add_child(_speed_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "SFX: ON"
	_style_button(_mute_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 13)
	_mute_btn.pressed.connect(func() -> void:
		is_muted = not is_muted
		_mute_btn.text = "SFX: OFF" if is_muted else "SFX: ON"
		mute_toggled.emit(is_muted)
	)
	top_hbox.add_child(_mute_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Menu"
	_style_button(menu_btn, Color(0.28, 0.12, 0.12, 0.9), COL_GOLD_DIM, COL_TEXT, 13)
	menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())
	top_hbox.add_child(menu_btn)

	# 2. OPPONENTS ROW (compact badges cleanly beneath top bar)
	_opponents_hbox = HBoxContainer.new()
	_opponents_hbox.anchor_left = 0.0
	_opponents_hbox.anchor_right = 1.0
	_opponents_hbox.anchor_top = 0.0
	_opponents_hbox.anchor_bottom = 0.0
	_opponents_hbox.offset_left = 20
	_opponents_hbox.offset_right = -20
	_opponents_hbox.offset_top = 74
	_opponents_hbox.offset_bottom = 148
	_opponents_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	_opponents_hbox.add_theme_constant_override("separation", 12)
	_opponents_hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_game_hud.add_child(_opponents_hbox)

	# 3. DRAMATIC EVENT BANNER (upper center, click-through!)
	_banner_panel = PanelContainer.new()
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.anchor_top = 0.0
	_banner_panel.anchor_bottom = 0.0
	_banner_panel.offset_left = -280
	_banner_panel.offset_right = 280
	_banner_panel.offset_top = 158
	_banner_panel.offset_bottom = 224
	_banner_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.modulate.a = 0.0
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.07, 0.90), COL_GOLD, 12, 2, 18, 8))
	_game_hud.add_child(_banner_panel)

	var b_vbox := VBoxContainer.new()
	b_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	b_vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_banner_panel.add_child(b_vbox)
	_banner_title = _make_label("ROYAL PALACE", 21, COL_GOLD, true)
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_vbox.add_child(_banner_title)
	_banner_sub = _make_label("", 13, COL_TEXT, false)
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	b_vbox.add_child(_banner_sub)

	# 4. HOVER INSPECTOR PILL (bottom-left above coach bar)
	_hover_tooltip_panel = PanelContainer.new()
	_hover_tooltip_panel.anchor_left = 0.0
	_hover_tooltip_panel.anchor_right = 0.0
	_hover_tooltip_panel.anchor_top = 1.0
	_hover_tooltip_panel.anchor_bottom = 1.0
	_hover_tooltip_panel.offset_left = 18
	_hover_tooltip_panel.offset_right = 330
	_hover_tooltip_panel.offset_top = -124
	_hover_tooltip_panel.offset_bottom = -82
	_hover_tooltip_panel.visible = false
	_hover_tooltip_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hover_tooltip_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.10, 0.09, 0.92), COL_GOLD, 10, 1, 14, 6))
	_game_hud.add_child(_hover_tooltip_panel)
	_hover_tooltip_label = _make_label("", 14, COL_GOLD, false)
	_hover_tooltip_panel.add_child(_hover_tooltip_label)

	# 5. BOTTOM IDIOT-PROOF COACH + ACTION BAR (sleek 64px strip along very bottom, never hides 3D hand!)
	var bottom_bar := PanelContainer.new()
	bottom_bar.anchor_left = 0.0
	bottom_bar.anchor_right = 1.0
	bottom_bar.anchor_top = 1.0
	bottom_bar.anchor_bottom = 1.0
	bottom_bar.offset_left = 14
	bottom_bar.offset_right = -14
	bottom_bar.offset_top = -70
	bottom_bar.offset_bottom = -10
	bottom_bar.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_GOLD_DIM, 12, 1, 16, 8))
	_game_hud.add_child(bottom_bar)

	var bot_hbox := HBoxContainer.new()
	bot_hbox.add_theme_constant_override("separation", 12)
	bot_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bottom_bar.add_child(bot_hbox)

	_coach_label = _make_label("Welcome to Royal Palace!", 15, COL_TEXT, false)
	_coach_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_coach_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bot_hbox.add_child(_coach_label)

	# Context-sensitive Action Buttons
	_setup_auto_btn = Button.new()
	_setup_auto_btn.text = "Auto-Pick Best 3"
	_style_button(_setup_auto_btn, Color(0.14, 0.34, 0.44, 0.95), Color(0.42, 0.82, 0.96), Color.WHITE, 14)
	_setup_auto_btn.pressed.connect(func() -> void: setup_auto_pick_requested.emit())
	_setup_auto_btn.visible = false
	bot_hbox.add_child(_setup_auto_btn)

	_setup_confirm_btn = Button.new()
	_setup_confirm_btn.text = "Confirm Palace (0/3)"
	_style_button(_setup_confirm_btn, Color(0.68, 0.50, 0.14, 0.98), COL_GOLD, Color(0.06, 0.05, 0.02), 15, true)
	_setup_confirm_btn.pressed.connect(func() -> void: setup_confirm_requested.emit())
	_setup_confirm_btn.visible = false
	bot_hbox.add_child(_setup_confirm_btn)

	_play_btn = Button.new()
	_play_btn.text = "PLAY SELECTED (Space)"
	_style_button(_play_btn, Color(0.14, 0.58, 0.34, 0.98), COL_GOLD, Color.WHITE, 15, true)
	_play_btn.pressed.connect(func() -> void: play_selected_requested.emit())
	_play_btn.visible = false
	bot_hbox.add_child(_play_btn)

	_pickup_btn = Button.new()
	_pickup_btn.text = "PICK UP DISCARD PILE"
	_style_button(_pickup_btn, COL_AMBER, COL_GOLD, Color.WHITE, 15, true)
	_pickup_btn.pressed.connect(func() -> void: pickup_pile_requested.emit())
	_pickup_btn.visible = false
	bot_hbox.add_child(_pickup_btn)


func _build_rules_modal() -> void:
	_rules_modal = Control.new()
	_rules_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_modal.visible = false
	_rules_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_rules_modal)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.0, 0.0, 0.65)
	_rules_modal.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rules_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(720, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.09, 0.08, 0.97), COL_GOLD, 16, 2, 28, 24))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 12)
	panel.add_child(vbox)

	var title := _make_label("HOW TO PLAY PALACE", 28, COL_GOLD, true)
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(title)

	var rules_text := """OBJECTIVE: Be the first player to play all of your cards (Hand, Face-Up, and Face-Down) to become Ruler of the Palace!

THE DEAL & SETUP:
• 2 Players use 1 deck (52 cards). 3–6 Players use 2 decks (104 cards).
• Everyone gets 3 Face-Down cards (no peeking!) + 6 Hand cards.
• Choose 3 strong cards (10s, 2s, Aces, Kings) from your hand to place Face-Up on top of your Face-Down cards.

PLAYING YOUR TURN:
• Play a card EQUAL TO or HIGHER than the Discard Pile (3 → 4 → 5 → 6 → 7 → 8 → 9 → J → Q → K → A).
• Stack multiples: click multiple glowing cards of the SAME rank to play them together!
• After your turn, you automatically draw back up to 3 cards until the Draw Pile runs out.
• You MUST play if you can. If you cannot beat the top card, pick up the entire Discard Pile into your hand.

SPECIAL POWER CARDS:
• 2 (RESET): Playable on ANY card! Resets the pile to 2 so anything can be played next.
• 10 (BURN): Playable on ANY card! Removes the Discard Pile from the game, draws up to 3, and YOU PLAY AGAIN!
• FOUR OF A KIND: 4 matching ranks in a row clears the Discard Pile — the next player plays any card!

ENDGAME PHASES:
1. Empty your Hand first (if you ever pick up the pile, you must clear your Hand again).
2. Play your 3 Face-Up Palace cards in front of you.
3. Flip your 3 Blind Face-Down cards one at a time! If it plays legally, it stays; if not, pick up the pile!"""

	var body := _make_label(rules_text, 14, COL_TEXT, false)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(body)

	var close_btn := Button.new()
	close_btn.text = "GOT IT — BACK TO TABLE"
	close_btn.custom_minimum_size = Vector2(260, 44)
	close_btn.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_style_button(close_btn, COL_EMERALD, COL_GOLD, Color.WHITE, 15, true)
	close_btn.pressed.connect(func() -> void: _rules_modal.visible = false)
	vbox.add_child(close_btn)


func _build_gameover_modal() -> void:
	_gameover_modal = Control.new()
	_gameover_modal.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.visible = false
	_gameover_modal.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_gameover_modal)

	var shade := ColorRect.new()
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	shade.color = Color(0.0, 0.0, 0.0, 0.56)
	_gameover_modal.add_child(shade)

	var center := CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	_gameover_modal.add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(540, 0)
	panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.06, 0.09, 0.08, 0.96), COL_GOLD, 18, 2, 32, 28))
	center.add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 16)
	panel.add_child(vbox)

	_go_title = _make_label("RULER OF THE PALACE!", 34, COL_GOLD, true)
	_go_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_go_title)

	_go_subtitle = _make_label("You played every last card!", 17, COL_TEXT, false)
	_go_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vbox.add_child(_go_subtitle)

	var stats_panel := PanelContainer.new()
	stats_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.09, 0.14, 0.12, 0.9), COL_GOLD_DIM, 10, 1, 18, 12))
	vbox.add_child(stats_panel)
	_go_stats = _make_label("", 15, COL_TEXT, false)
	_go_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	stats_panel.add_child(_go_stats)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 14)
	vbox.add_child(btn_row)

	var replay_btn := Button.new()
	replay_btn.text = "PLAY AGAIN"
	replay_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	replay_btn.custom_minimum_size = Vector2(0, 48)
	_style_button(replay_btn, Color(0.68, 0.50, 0.14, 0.98), COL_GOLD, Color(0.06, 0.05, 0.02), 17, true)
	replay_btn.pressed.connect(func() -> void: play_again_requested.emit())
	btn_row.add_child(replay_btn)

	var menu_btn := Button.new()
	menu_btn.text = "Main Menu"
	menu_btn.custom_minimum_size = Vector2(150, 48)
	_style_button(menu_btn, COL_BG_CARD, COL_GOLD_DIM, COL_TEXT, 16)
	menu_btn.pressed.connect(func() -> void: return_to_menu_requested.emit())
	btn_row.add_child(menu_btn)


func show_menu() -> void:
	_menu_overlay.visible = true
	_game_hud.visible = false
	_gameover_modal.visible = false
	_rules_modal.visible = false


func show_gameplay() -> void:
	_menu_overlay.visible = false
	_game_hud.visible = true
	_gameover_modal.visible = false


func toggle_rules_modal() -> void:
	_rules_modal.visible = not _rules_modal.visible


func build_opponent_badges(players: Array[PlayerState]) -> void:
	for child in _opponents_hbox.get_children():
		child.queue_free()
	_opponent_cards.clear()

	for p in players:
		if p.is_human:
			continue
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(190, 0)
		panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_DARK, COL_GOLD_DIM, 10, 1, 12, 6))
		_opponents_hbox.add_child(panel)

		var vbox := VBoxContainer.new()
		vbox.add_theme_constant_override("separation", 2)
		vbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		panel.add_child(vbox)

		var name_lbl := _make_label(p.display_name, 14, p.accent_color.lightened(0.25), true)
		vbox.add_child(name_lbl)

		var counts_lbl := _make_label("Hand: 3  •  Up: 3  •  Down: 3", 12, COL_TEXT, false)
		vbox.add_child(counts_lbl)

		var callout_lbl := _make_label(p.title_role, 12, COL_MUTED, false)
		vbox.add_child(callout_lbl)

		_opponent_cards[p.index] = {
			"panel": panel,
			"name": name_lbl,
			"counts": counts_lbl,
			"callout": callout_lbl,
			"accent": p.accent_color
		}


func set_bot_callout(player_index: int, text: String) -> void:
	if not _opponent_cards.has(player_index):
		return
	var entry: Dictionary = _opponent_cards[player_index]
	var lbl: Label = entry["callout"]
	lbl.text = text
	lbl.add_theme_color_override("font_color", COL_GOLD)


func update_state_display(controller: PalaceGameController) -> void:
	if controller.players.is_empty():
		return

	# Top Bar: Pile Counts & Target Rule
	var top_desc := PalaceRules.get_target_description(controller.discard_pile)
	if controller.discard_pile.is_empty():
		_target_pill_label.text = "DISCARD EMPTY  •  PLAY: ANY CARD!"
	else:
		var top_card: CardData = controller.discard_pile.back()
		var streak := PalaceRules.top_streak_count(controller.discard_pile)
		var streak_str := ("  (x%d streak!)" % streak) if streak >= 2 else ""
		_target_pill_label.text = "TOP: %s%s   •   PLAY: %s" % [top_card.get_display_name(), streak_str, top_desc]

	_pile_counts_label.text = "Draw: %d  •  Discard: %d  •  Burned: %d" % [
		controller.draw_pile.size(),
		controller.discard_pile.size(),
		controller.burn_pile.size()
	]

	# Active Turn Badge
	var active := controller.get_current_player()
	if controller.phase == PalaceGameController.Phase.DEALING:
		_turn_badge_label.text = "DEALING..."
		_turn_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_BG_CARD, COL_GOLD_DIM, 8, 1, 14, 4))
	elif controller.phase == PalaceGameController.Phase.SETUP_PALACE:
		_turn_badge_label.text = "PALACE SETUP"
		_turn_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.56, 0.42, 0.12), COL_GOLD, 8, 2, 14, 4))
	elif active != null and active.is_human:
		_turn_badge_label.text = "YOUR TURN (FREE!)" if controller.is_extra_turn else "YOUR TURN"
		_turn_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(COL_EMERALD, COL_GOLD, 8, 2, 14, 4))
	elif active != null:
		_turn_badge_label.text = "%s's TURN" % active.display_name.to_upper()
		_turn_badge_panel.add_theme_stylebox_override("panel", _make_panel_style(active.accent_color.darkened(0.45), active.accent_color, 8, 2, 14, 4))

	# Update Opponent Badges
	for p in controller.players:
		if p.is_human or not _opponent_cards.has(p.index):
			continue
		var entry: Dictionary = _opponent_cards[p.index]
		var counts_lbl: Label = entry["counts"]
		var up_names: PackedStringArray = []
		for uc in p.get_face_up_cards():
			up_names.append(uc.get_display_name())
		var up_str := ("[%s]" % " ".join(up_names)) if not up_names.is_empty() else "—"
		counts_lbl.text = "Hand:%d  Up:%s  Down:%d" % [p.hand.size(), up_str, p.get_face_down_count()]
		var is_active := (controller.phase == PalaceGameController.Phase.TURN_ACTIVE or controller.phase == PalaceGameController.Phase.RESOLVING) and controller.current_player_index == p.index
		var panel: PanelContainer = entry["panel"]
		var accent: Color = entry["accent"]
		panel.add_theme_stylebox_override("panel", _make_panel_style(
			Color(0.11, 0.16, 0.14, 0.96) if is_active else COL_BG_DARK,
			accent if is_active else COL_GOLD_DIM,
			10, 2 if is_active else 1, 12, 6
		))

	# Bottom Coach & Context Buttons
	var human: PlayerState = controller.players[0]
	_setup_auto_btn.visible = false
	_setup_confirm_btn.visible = false
	_play_btn.visible = false
	_pickup_btn.visible = false
	_hint_btn.disabled = true

	if controller.phase == PalaceGameController.Phase.DEALING:
		_coach_label.text = "Dealing 3 Face-Down Palace cards and 6 Hand cards to each player..."
	elif controller.phase == PalaceGameController.Phase.SETUP_PALACE:
		var sel_cnt := controller.human_setup_selection.size()
		_coach_label.text = "PALACE SETUP (%d/3): Click 3 strong cards from your hand to place Face-Up on your table (Tip: 10s, 2s, Aces, Kings!)." % sel_cnt
		_setup_auto_btn.visible = true
		_setup_confirm_btn.visible = true
		_setup_confirm_btn.text = "Confirm Palace (%d/3)" % sel_cnt
		_setup_confirm_btn.disabled = (sel_cnt != 3)
	elif controller.phase == PalaceGameController.Phase.FLIP_START:
		_coach_label.text = "Turning over the Start Card from the Draw Pile..."
	elif controller.phase == PalaceGameController.Phase.TURN_ACTIVE and active != null and active.is_human:
		_hint_btn.disabled = false
		var zone := PalaceRules.get_active_zone(human)
		var playable := PalaceRules.get_playable_cards(human, controller.discard_pile)
		if guided_hints_enabled:
			_coach_label.text = PalaceRules.get_idiot_proof_coach_text(
				human, controller.discard_pile, controller.human_turn_selection, controller.is_extra_turn
			)
		else:
			_coach_label.text = "Your Turn (%s Phase)" % zone.capitalize()

		if zone != "face_down" and playable.is_empty() and not controller.discard_pile.is_empty():
			_pickup_btn.visible = true
			var cnt := controller.discard_pile.size()
			_pickup_btn.text = "PICK UP PILE (%d %s)" % [cnt, "Card" if cnt == 1 else "Cards"]
		elif zone != "face_down":
			_play_btn.visible = true
			var sc := controller.human_turn_selection.size()
			_play_btn.disabled = (sc == 0)
			if sc > 0:
				_play_btn.text = "PLAY %dx %s (Space)" % [sc, controller.human_turn_selection[0].get_rank_label()]
			else:
				_play_btn.text = "SELECT A GLOWING CARD"
	elif controller.phase == PalaceGameController.Phase.GAME_OVER:
		_coach_label.text = "Match Complete!"
	elif active != null and not active.is_human:
		_coach_label.text = "%s is thinking..." % active.display_name


func show_announcement(title: String, subtitle: String, accent: Color) -> void:
	_banner_title.text = title
	_banner_title.add_theme_color_override("font_color", accent)
	_banner_sub.text = subtitle
	_banner_panel.add_theme_stylebox_override("panel", _make_panel_style(Color(0.05, 0.08, 0.07, 0.92), accent, 12, 2, 18, 8))

	if _banner_tween != null and _banner_tween.is_valid():
		_banner_tween.kill()
	_banner_panel.modulate.a = 0.0
	_banner_tween = create_tween()
	_banner_tween.tween_property(_banner_panel, "modulate:a", 1.0, 0.22)
	_banner_tween.tween_interval(2.1)
	_banner_tween.tween_property(_banner_panel, "modulate:a", 0.0, 0.45)


func set_hover_card_info(card: CardData, is_blind: bool, is_playable: bool) -> void:
	if card == null:
		_hover_tooltip_panel.visible = false
		return
	_hover_tooltip_panel.visible = true
	if is_blind:
		_hover_tooltip_label.text = "Mystery Face-Down Card — Click to Flip!"
		_hover_tooltip_label.add_theme_color_override("font_color", COL_GOLD)
		return
	var power := ""
	if card.is_reset_card():
		power = "  •  SPECIAL: Resets pile to 2!"
	elif card.is_burn_card():
		power = "  •  SPECIAL: Burns pile & go again!"
	elif not is_playable:
		power = "  •  Too low for current pile"
	else:
		power = "  •  Playable!"
	_hover_tooltip_label.text = "%s%s" % [card.get_display_name(), power]
	_hover_tooltip_label.add_theme_color_override("font_color", COL_GOLD if is_playable else Color(0.95, 0.45, 0.42))


func set_camera_label(preset_name: String) -> void:
	_camera_btn.text = "Cam: %s" % preset_name


func set_speed_label(mult: float) -> void:
	if mult < 1.2:
		_speed_btn.text = "Speed: 1x"
	elif mult < 2.0:
		_speed_btn.text = "Speed: 1.6x"
	else:
		_speed_btn.text = "Speed: 2.5x"


func show_game_over(winner: PlayerState, stats: Dictionary) -> void:
	_gameover_modal.visible = true
	if winner.is_human:
		_go_title.text = "YOU RULE THE PALACE!"
		_go_title.add_theme_color_override("font_color", COL_GOLD)
		_go_subtitle.text = "Congratulations! You played every hand, face-up, and blind card!"
	else:
		_go_title.text = "%s RULES THE PALACE!" % winner.display_name.to_upper()
		_go_title.add_theme_color_override("font_color", winner.accent_color.lightened(0.2))
		_go_subtitle.text = "%s (%s) emptied their Palace first." % [winner.display_name, winner.title_role]

	_go_stats.text = "Players: %d   •   Total Turns: %d   •   Piles Burned: %d\nWinner Burns: %d   •   Winner Pickups: %d" % [
		stats.get("player_count", 4),
		stats.get("turns", 0),
		stats.get("burns", 0),
		stats.get("winner_burns", 0),
		stats.get("winner_pickups", 0)
	]
