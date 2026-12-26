extends Node

var controller: PalaceGameController
var table_3d: PalaceTable3D
var hud: PalaceHUD
var sfx: SoundManager
var intro_splash: IntroSplash = null

var _hinted_cards: Array[CardData] = []
var _speed_modes: Array[float] = [1.0, 1.6, 2.5]
var _speed_index: int = 0


func _ready() -> void:
	sfx = SoundManager.new()
	sfx.name = "SoundManager"
	add_child(sfx)

	controller = PalaceGameController.new()
	controller.name = "PalaceGameController"
	add_child(controller)

	table_3d = PalaceTable3D.new()
	table_3d.name = "PalaceTable3D"
	add_child(table_3d)

	hud = PalaceHUD.new()
	hud.name = "PalaceHUD"
	add_child(hud)
	hud.visible = false

	_wire_signals()

	# Play minimalistic DJ Nightmare intro immediately on pure black screen
	intro_splash = IntroSplash.new()
	intro_splash.name = "IntroSplash"
	intro_splash.setup(sfx)
	intro_splash.intro_finished.connect(func() -> void:
		hud.visible = true
	)
	add_child(intro_splash)


func _wire_signals() -> void:
	# HUD -> Main
	hud.start_match_requested.connect(_on_start_match)
	hud.setup_auto_pick_requested.connect(_on_setup_auto_pick)
	hud.setup_confirm_requested.connect(_on_setup_confirm)
	hud.play_selected_requested.connect(_on_play_selected)
	hud.pickup_pile_requested.connect(_on_pickup_requested)
	hud.hint_requested.connect(_on_hint_requested)
	hud.camera_cycle_requested.connect(_on_camera_cycle)
	hud.speed_cycle_requested.connect(_on_speed_cycle)
	hud.mute_toggled.connect(func(m: bool) -> void: sfx.set_muted(m))
	hud.back_style_changed.connect(func(style: String) -> void:
		sfx.play_sfx("ui_click")
		table_3d.set_card_back_style(style)
	)
	hud.return_to_menu_requested.connect(_on_return_to_menu)
	hud.play_again_requested.connect(_on_play_again)

	# 3D Table -> Main
	table_3d.card_clicked.connect(_on_card_clicked)
	table_3d.card_hovered.connect(_on_card_hovered)
	table_3d.discard_pile_clicked.connect(_on_discard_pile_clicked)

	# Game Controller -> 3D Table + HUD + SFX
	controller.phase_changed.connect(_on_phase_changed)
	controller.match_started.connect(_on_match_started)
	controller.card_dealt.connect(_on_card_dealt)
	controller.setup_completed_for_player.connect(_on_setup_completed)
	controller.start_card_flipped.connect(_on_start_card_flipped)
	controller.cards_played.connect(_on_cards_played)
	controller.blind_card_flipped.connect(_on_blind_card_flipped)
	controller.pile_burned.connect(_on_pile_burned)
	controller.pile_picked_up.connect(_on_pile_picked_up)
	controller.card_drawn.connect(_on_card_drawn)
	controller.turn_changed.connect(_on_turn_changed)
	controller.announcement.connect(func(t: String, s: String, c: Color) -> void: hud.show_announcement(t, s, c))
	controller.bot_callout.connect(func(idx: int, txt: String) -> void: hud.set_bot_callout(idx, txt))
	controller.winner_crowned.connect(_on_winner_crowned)


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_rules"):
		sfx.play_sfx("ui_click")
		hud.toggle_rules_modal()
	elif event.is_action_pressed("toggle_camera") and controller.phase != PalaceGameController.Phase.MENU:
		_on_camera_cycle()
	elif event.is_action_pressed("quick_hint") and controller.phase == PalaceGameController.Phase.TURN_ACTIVE:
		_on_hint_requested()
	elif event.is_action_pressed("confirm_play"):
		if controller.phase == PalaceGameController.Phase.SETUP_PALACE:
			_on_setup_confirm()
		elif controller.phase == PalaceGameController.Phase.TURN_ACTIVE and controller.current_player_index == 0:
			_on_play_selected()


func _on_start_match(p_count: int, diff: int, back_style: String) -> void:
	sfx.play_sfx("card_shuffle", -2.0)
	_hinted_cards.clear()
	table_3d.set_card_back_style(back_style)
	hud.show_gameplay()
	controller.start_new_match(p_count, diff)


func _on_play_again() -> void:
	_on_start_match(controller.player_count, controller.difficulty, table_3d.card_back_style)


func _on_return_to_menu() -> void:
	sfx.play_sfx("ui_click")
	controller._match_generation += 1
	controller.phase = PalaceGameController.Phase.MENU
	table_3d.menu_orbit_active = true
	table_3d.set_active_seat(-1)
	table_3d.set_discard_pickup_urgent(false)
	table_3d._build_showcase_menu_cards()
	hud.show_menu()


func _on_match_started(players: Array, _draw_count: int) -> void:
	var typed_players: Array[PlayerState] = []
	for p in players:
		typed_players.append(p)
	hud.build_opponent_badges(typed_players)
	table_3d.prepare_match_table(typed_players.size(), controller.draw_pile)
	hud.update_state_display(controller)


func _on_card_dealt(_card: CardData, _owner_index: int, _zone: String, _slot_index: int, _deal_order: int) -> void:
	sfx.play_sfx("card_slide", -8.0, 0.10)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.24)
	hud.update_state_display(controller)


func _on_setup_completed(_player_index: int, _face_up_cards: Array) -> void:
	sfx.play_sfx("card_place", -4.0)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.34)
	_refresh_highlights_and_hud()


func _on_start_card_flipped(_card: CardData, _player_index: int) -> void:
	sfx.play_sfx("card_flip", -2.0)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.40)
	hud.update_state_display(controller)


func _on_cards_played(_player_index: int, _cards: Array, _from_zone: String, special_event: String) -> void:
	_hinted_cards.clear()
	sfx.play_sfx("card_place", -3.0)
	if special_event == "reset_2":
		sfx.play_sfx("special_reset_2", -2.0, 0.03)
		table_3d.trigger_reset_effect()
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.32)
	_refresh_highlights_and_hud()


func _on_blind_card_flipped(_player_index: int, card: CardData, _slot_index: int, _succeeded: bool) -> void:
	_hinted_cards.clear()
	sfx.play_sfx("card_flip", -2.0)
	table_3d.animate_blind_reveal(card)
	hud.update_state_display(controller)


func _on_pile_burned(_reason: String, _burned_cards: Array, _acting_player_index: int) -> void:
	sfx.play_sfx("special_burn_10", -1.5, 0.03)
	table_3d.trigger_burn_effect()
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.42)
	_refresh_highlights_and_hud()


func _on_pile_picked_up(_player_index: int, _picked_cards: Array, _failed_blind_card: CardData) -> void:
	_hinted_cards.clear()
	sfx.play_sfx("pickup_pile", -2.5)
	table_3d.set_discard_pickup_urgent(false)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.42)
	_refresh_highlights_and_hud()


func _on_card_drawn(_player_index: int, _card: CardData) -> void:
	sfx.play_sfx("card_slide", -7.0)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.28)
	hud.update_state_display(controller)


func _on_turn_changed(player_index: int, _is_extra_turn: bool) -> void:
	_hinted_cards.clear()
	table_3d.set_active_seat(player_index)
	table_3d.sync_all_card_layouts(controller.players, controller.draw_pile, controller.discard_pile, controller.burn_pile, 0.28)
	_refresh_highlights_and_hud()


func _on_phase_changed(_new_phase: int) -> void:
	_refresh_highlights_and_hud()


func _on_winner_crowned(winner: PlayerState, stats: Dictionary) -> void:
	table_3d.set_discard_pickup_urgent(false)
	table_3d.trigger_victory_effect(winner.is_human)
	if winner.is_human:
		sfx.play_sfx("victory_fanfare", -1.0, 0.0)
	else:
		sfx.play_sfx("defeat_chord", -2.0, 0.0)
	hud.update_state_display(controller)
	hud.show_game_over(winner, stats)


func _on_card_clicked(card_data: CardData, double_clicked: bool) -> void:
	if controller.phase == PalaceGameController.Phase.SETUP_PALACE:
		if controller.toggle_human_setup_card(card_data):
			sfx.play_sfx("ui_click", -5.0)
			_refresh_highlights_and_hud()
		return

	if controller.phase == PalaceGameController.Phase.TURN_ACTIVE and controller.current_player_index == 0:
		var res := controller.handle_human_card_click(card_data, double_clicked)
		if res["handled"]:
			if not res["auto_played"]:
				sfx.play_sfx("ui_click", -5.0)
			_refresh_highlights_and_hud()
		elif not String(res["error"]).is_empty():
			sfx.play_sfx("pickup_pile", -10.0)
			hud.show_announcement("CANNOT PLAY THAT CARD", res["error"], Color(0.95, 0.36, 0.32))


func _on_card_hovered(card_data: CardData) -> void:
	if card_data == null or controller.players.is_empty():
		hud.set_hover_card_info(null, false, false)
		return
	var human: PlayerState = controller.players[0]
	var is_blind := (human.find_face_down_slot(card_data) >= 0)
	var is_ok := (controller.phase == PalaceGameController.Phase.SETUP_PALACE) or PalaceRules.can_play_card(card_data, controller.discard_pile)
	hud.set_hover_card_info(card_data, is_blind, is_ok)


func _on_discard_pile_clicked() -> void:
	if controller.phase == PalaceGameController.Phase.TURN_ACTIVE and controller.current_player_index == 0:
		if not controller.request_human_pickup():
			var human: PlayerState = controller.players[0]
			if not PalaceRules.get_playable_cards(human, controller.discard_pile).is_empty():
				hud.show_announcement("YOU HAVE A LEGAL PLAY!", "Palace rule: you must play a glowing card if you can!", Color(0.95, 0.78, 0.28))


func _on_setup_auto_pick() -> void:
	sfx.play_sfx("ui_click")
	controller.auto_pick_human_setup()
	_refresh_highlights_and_hud()


func _on_setup_confirm() -> void:
	if controller.confirm_human_setup():
		sfx.play_sfx("card_place")


func _on_play_selected() -> void:
	if controller.confirm_human_play():
		sfx.play_sfx("card_place")


func _on_pickup_requested() -> void:
	controller.request_human_pickup()


func _on_hint_requested() -> void:
	if controller.phase != PalaceGameController.Phase.TURN_ACTIVE or controller.current_player_index != 0:
		return
	sfx.play_sfx("ui_click")
	var human: PlayerState = controller.players[0]
	var rec := BotAI.choose_turn_action(human, controller.discard_pile, BotAI.Difficulty.GRANDMASTER, controller.draw_pile.size())
	_hinted_cards.clear()
	var act: String = rec["action"]
	var reason: String = rec["reason"]
	if act == "pickup":
		hud.show_announcement("ROYAL HINT: PICK UP PILE", reason, Color(0.96, 0.56, 0.22))
	else:
		for c in rec["cards"]:
			_hinted_cards.append(c)
		# Also pre-select recommended playable cards for extra idiot-proof convenience!
		if act == "play":
			controller.human_turn_selection = _hinted_cards.duplicate()
		hud.show_announcement("ROYAL HINT", reason, Color(0.26, 0.94, 0.90))
	_refresh_highlights_and_hud()


func _on_camera_cycle() -> void:
	sfx.play_sfx("ui_click")
	table_3d.cycle_camera_preset()
	hud.set_camera_label(table_3d.get_camera_preset_name())


func _on_speed_cycle() -> void:
	sfx.play_sfx("ui_click")
	_speed_index = (_speed_index + 1) % _speed_modes.size()
	var m: float = _speed_modes[_speed_index]
	controller.speed_multiplier = m
	table_3d.speed_multiplier = m
	hud.set_speed_label(m)


func _refresh_highlights_and_hud() -> void:
	if controller.players.is_empty():
		return
	var human: PlayerState = controller.players[0]
	var is_my_turn := (controller.phase == PalaceGameController.Phase.TURN_ACTIVE and controller.current_player_index == 0)
	table_3d.update_human_highlights(
		human,
		controller.phase,
		is_my_turn,
		controller.discard_pile,
		controller.human_setup_selection,
		controller.human_turn_selection,
		_hinted_cards
	)

	var must_pickup := false
	if is_my_turn:
		var zone := PalaceRules.get_active_zone(human)
		if zone != "face_down" and PalaceRules.get_playable_cards(human, controller.discard_pile).is_empty() and not controller.discard_pile.is_empty():
			must_pickup = true
	table_3d.set_discard_pickup_urgent(must_pickup)
	hud.update_state_display(controller)
