class_name PalaceGameController
extends Node

enum Phase {
	MENU,
	DEALING,
	SETUP_PALACE,
	FLIP_START,
	TURN_ACTIVE,
	RESOLVING,
	GAME_OVER
}

signal phase_changed(new_phase: int)
signal match_started(players: Array, draw_count: int)
signal card_dealt(card: CardData, owner_index: int, zone: String, slot_index: int, deal_order: int)
signal setup_completed_for_player(player_index: int, face_up_cards: Array)
signal start_card_flipped(card: CardData, player_index: int)
signal cards_played(player_index: int, cards: Array, from_zone: String, special_event: String)
signal blind_card_flipped(player_index: int, card: CardData, slot_index: int, succeeded: bool)
signal pile_burned(reason: String, burned_cards: Array, acting_player_index: int)
signal pile_picked_up(player_index: int, picked_cards: Array, failed_blind_card: CardData)
signal card_drawn(player_index: int, card: CardData)
signal turn_changed(player_index: int, is_extra_turn: bool)
signal announcement(title: String, subtitle: String, accent: Color)
signal bot_callout(player_index: int, text: String)
signal winner_crowned(winner: PlayerState, stats: Dictionary)

var phase: int = Phase.MENU
var players: Array[PlayerState] = []
var draw_pile: Array[CardData] = []
var discard_pile: Array[CardData] = []
var burn_pile: Array[CardData] = []

var current_player_index: int = 0
var difficulty: int = BotAI.Difficulty.ROYAL_GUARD
var player_count: int = 4
var speed_multiplier: float = 1.0 # 1.0 = Normal, 1.6 = Brisk, 2.5 = Turbo

var turn_number: int = 0
var total_burns_in_match: int = 0
var is_extra_turn: bool = false
var _match_generation: int = 0

## Human setup selection (up to 3 cards from the 6-card opening hand)
var human_setup_selection: Array[CardData] = []
## Human turn card selection (1+ cards of the same rank)
var human_turn_selection: Array[CardData] = []


func _wait(seconds: float) -> void:
	var adjusted := maxf(0.05, seconds / maxf(0.5, speed_multiplier))
	await get_tree().create_timer(adjusted).timeout


func start_new_match(p_player_count: int, p_difficulty: int) -> void:
	_match_generation += 1
	var gen := _match_generation

	player_count = clampi(p_player_count, 2, 6)
	difficulty = p_difficulty
	players.clear()
	draw_pile.clear()
	discard_pile.clear()
	burn_pile.clear()
	human_setup_selection.clear()
	human_turn_selection.clear()
	turn_number = 0
	total_burns_in_match = 0
	is_extra_turn = false
	current_player_index = 0

	# Build players: index 0 is always the Human player
	players.append(PlayerState.new(0, "You", true, "Royal Challenger", Color(0.95, 0.78, 0.28)))
	for i in range(1, player_count):
		var meta: Dictionary = BotAI.BOT_ROSTER[(i - 1) % BotAI.BOT_ROSTER.size()]
		players.append(PlayerState.new(i, meta["name"], false, meta["title"], meta["color"]))

	# Create & shuffle shoe (1 deck for 2 players, 2 decks for 3-6 players)
	var num_decks := PalaceRules.decks_for_player_count(player_count)
	draw_pile = CardData.create_shoe(num_decks)
	draw_pile.shuffle()

	_set_phase(Phase.DEALING)
	match_started.emit(players, draw_pile.size())
	announcement.emit(
		"DEALING THE PALACE",
		"%d Players • %d %s (%d Cards)" % [player_count, num_decks, "Deck" if num_decks == 1 else "Decks", draw_pile.size()],
		Color(0.95, 0.80, 0.35)
	)

	await _wait(0.35)
	if gen != _match_generation:
		return

	# Deal 3 face-down cards to each player
	var deal_order := 0
	for slot in range(3):
		for p in players:
			var card: CardData = draw_pile.pop_back()
			p.face_down[slot] = card
			card_dealt.emit(card, p.index, "face_down", slot, deal_order)
			deal_order += 1
			await _wait(0.045)
			if gen != _match_generation:
				return

	# Deal 6 hand cards to each player
	for _c in range(6):
		for p in players:
			var card: CardData = draw_pile.pop_back()
			p.hand.append(card)
			card_dealt.emit(card, p.index, "hand", p.hand.size() - 1, deal_order)
			deal_order += 1
			await _wait(0.035)
			if gen != _match_generation:
				return

	for p in players:
		p.sort_hand()

	await _wait(0.35)
	if gen != _match_generation:
		return

	# Bots immediately choose their 3 face-up cards during setup!
	_set_phase(Phase.SETUP_PALACE)
	for i in range(1, players.size()):
		var bot: PlayerState = players[i]
		var chosen := BotAI.choose_setup_face_up(bot.hand, difficulty)
		_place_setup_cards(bot, chosen)
		setup_completed_for_player.emit(bot.index, chosen)
		bot_callout.emit(bot.index, "Palace Ready!")
		await _wait(0.16)
		if gen != _match_generation:
			return

	announcement.emit(
		"BUILD YOUR PALACE",
		"Choose 3 strong cards (10, 2, A, K) to place face-up on your table!",
		Color(0.95, 0.82, 0.36)
	)


func _place_setup_cards(player: PlayerState, chosen: Array[CardData]) -> void:
	for slot in range(mini(3, chosen.size())):
		var card: CardData = chosen[slot]
		player.hand.erase(card)
		player.face_up[slot] = card
	player.sort_hand()


func toggle_human_setup_card(card: CardData) -> bool:
	if phase != Phase.SETUP_PALACE:
		return false
	var human: PlayerState = players[0]
	if not human.hand.has(card):
		return false
	if human_setup_selection.has(card):
		human_setup_selection.erase(card)
		return true
	if human_setup_selection.size() >= 3:
		# Swap out the oldest selected card for effortless UX
		human_setup_selection.pop_front()
	human_setup_selection.append(card)
	return true


func auto_pick_human_setup() -> void:
	if phase != Phase.SETUP_PALACE:
		return
	var human: PlayerState = players[0]
	human_setup_selection = BotAI.choose_setup_face_up(human.hand, BotAI.Difficulty.GRANDMASTER)


func confirm_human_setup() -> bool:
	if phase != Phase.SETUP_PALACE or human_setup_selection.size() != 3:
		return false
	var gen := _match_generation
	var human: PlayerState = players[0]
	var chosen := human_setup_selection.duplicate()
	human_setup_selection.clear()
	_place_setup_cards(human, chosen)
	setup_completed_for_player.emit(0, chosen)

	# Transition to flipping the Start card from Draw pile!
	_begin_first_turn_start_card(gen)
	return true


func _begin_first_turn_start_card(gen: int) -> void:
	_set_phase(Phase.FLIP_START)
	await _wait(0.55)
	if gen != _match_generation:
		return

	if not draw_pile.is_empty():
		var start_card: CardData = draw_pile.pop_back()
		discard_pile.append(start_card)
		start_card_flipped.emit(start_card, 0)
		announcement.emit(
			"START CARD: %s" % start_card.get_display_name(),
			"Play %s to begin the battle for the Palace!" % PalaceRules.get_target_description(discard_pile),
			Color(0.30, 0.85, 0.58)
		)
	await _wait(0.75)
	if gen != _match_generation:
		return

	current_player_index = 0
	is_extra_turn = false
	_start_active_turn(gen)


func _start_active_turn(gen: int) -> void:
	if gen != _match_generation:
		return
	turn_number += 1
	human_turn_selection.clear()
	_set_phase(Phase.TURN_ACTIVE)

	var active := get_current_player()
	turn_changed.emit(active.index, is_extra_turn)

	if not active.is_human:
		_run_bot_turn(gen, active)


func _run_bot_turn(gen: int, bot: PlayerState) -> void:
	await _wait(0.65)
	if gen != _match_generation or phase != Phase.TURN_ACTIVE or get_current_player() != bot:
		return

	var decision := BotAI.choose_turn_action(bot, discard_pile, difficulty, draw_pile.size())
	var act: String = decision["action"]
	var cards: Array = decision["cards"]

	match act:
		"play":
			var typed: Array[CardData] = []
			for c in cards:
				typed.append(c)
			var msg := "Played %s" % typed[0].get_display_name()
			if typed.size() > 1:
				msg = "Played %dx %s!" % [typed.size(), typed[0].get_rank_label()]
			bot_callout.emit(bot.index, msg)
			await _execute_play(gen, bot, typed)
		"flip_blind":
			var blind_card: CardData = cards[0]
			bot_callout.emit(bot.index, "Flipping blind card...")
			await _execute_blind_flip(gen, bot, blind_card)
		"pickup":
			bot_callout.emit(bot.index, "Picked up %d cards!" % discard_pile.size())
			await _execute_pickup(gen, bot, null)


## Human card click handler during TURN_ACTIVE
## Returns dictionary { "handled": bool, "auto_played": bool, "error": String }
func handle_human_card_click(card: CardData, double_clicked: bool = false) -> Dictionary:
	if phase != Phase.TURN_ACTIVE:
		return {"handled": false, "auto_played": false, "error": ""}
	var human: PlayerState = players[0]
	if current_player_index != 0:
		return {"handled": false, "auto_played": false, "error": "Wait for your turn!"}

	var zone := PalaceRules.get_active_zone(human)

	# Blind Face-Down phase: single click flips & plays immediately!
	if zone == "face_down":
		if human.find_face_down_slot(card) >= 0:
			_execute_blind_flip(_match_generation, human, card)
			return {"handled": true, "auto_played": true, "error": ""}
		return {"handled": false, "auto_played": false, "error": "Pick one of your face-down table cards!"}

	# Ensure card belongs to the player's current active zone
	var in_active_zone := (zone == "hand" and human.hand.has(card)) or (zone == "face_up" and human.find_face_up_slot(card) >= 0)
	if not in_active_zone:
		if zone == "hand":
			return {"handled": false, "auto_played": false, "error": "Play all cards from your hand first!"}
		return {"handled": false, "auto_played": false, "error": "Play your face-up Palace cards before flipping face-down cards!"}

	if not PalaceRules.can_play_card(card, discard_pile):
		return {
			"handled": false,
			"auto_played": false,
			"error": "%s cannot beat %s! Need %s." % [
				card.get_display_name(),
				discard_pile.back().get_display_name(),
				PalaceRules.get_target_description(discard_pile)
			]
		}

	# Manage multi-select of matching rank
	if human_turn_selection.has(card):
		if double_clicked:
			confirm_human_play()
			return {"handled": true, "auto_played": true, "error": ""}
		human_turn_selection.erase(card)
		return {"handled": true, "auto_played": false, "error": ""}

	if not human_turn_selection.is_empty() and human_turn_selection[0].rank != card.rank:
		# Switching to a different playable rank replaces selection cleanly
		human_turn_selection.clear()

	human_turn_selection.append(card)
	if double_clicked:
		confirm_human_play()
		return {"handled": true, "auto_played": true, "error": ""}

	return {"handled": true, "auto_played": false, "error": ""}


func confirm_human_play() -> bool:
	if phase != Phase.TURN_ACTIVE or current_player_index != 0:
		return false
	if human_turn_selection.is_empty():
		return false
	if not PalaceRules.can_play_cards(human_turn_selection, discard_pile):
		return false
	var cards_to_play := human_turn_selection.duplicate()
	human_turn_selection.clear()
	_execute_play(_match_generation, players[0], cards_to_play)
	return true


func request_human_pickup() -> bool:
	if phase != Phase.TURN_ACTIVE or current_player_index != 0:
		return false
	var human: PlayerState = players[0]
	var zone := PalaceRules.get_active_zone(human)
	if zone == "face_down":
		return false # Must flip a blind card first!
	if not PalaceRules.get_playable_cards(human, discard_pile).is_empty():
		return false # Palace rule: you MUST play a card if you can!
	if discard_pile.is_empty():
		return false
	human_turn_selection.clear()
	_execute_pickup(_match_generation, human, null)
	return true


func _execute_play(gen: int, player: PlayerState, cards: Array[CardData]) -> void:
	_set_phase(Phase.RESOLVING)
	var from_zone := PalaceRules.get_active_zone(player)
	for c in cards:
		player.remove_card(c)
		discard_pile.append(c)

	var played_rank := cards[0].rank
	var is_ten := (played_rank == 10)
	var is_two := (played_rank == 2)
	var is_four_kind := (not is_ten) and PalaceRules.has_four_of_a_kind_on_top(discard_pile)

	var special_event := ""
	if is_ten:
		special_event = "burn_10"
	elif is_four_kind:
		special_event = "burn_4"
	elif is_two:
		special_event = "reset_2"

	cards_played.emit(player.index, cards, from_zone, special_event)

	if is_two:
		announcement.emit("RESET TO 2!", "%s played a 2 — any card can play next!" % player.display_name, Color(0.32, 0.72, 0.98))

	await _wait(0.45)
	if gen != _match_generation:
		return

	# Check immediate victory FIRST (if player played their final card!)
	if PalaceRules.has_won(player) and draw_pile.is_empty():
		_crown_winner(player)
		return

	# Handle 10 Burn -> Clear pile, draw up to 3, SAME player goes again!
	if is_ten:
		var burned := discard_pile.duplicate()
		discard_pile.clear()
		burn_pile.append_array(burned)
		player.total_burns += 1
		total_burns_in_match += 1
		pile_burned.emit("burn_10", burned, player.index)
		announcement.emit("10 — PALACE BURN!", "%s burned %d cards & plays again!" % [player.display_name, burned.size()], Color(1.0, 0.48, 0.18))
		if not player.is_human:
			bot_callout.emit(player.index, "10 BURN! Going again!")
		await _wait(0.55)
		if gen != _match_generation:
			return

		await _refill_hand_to_three(gen, player)
		if gen != _match_generation:
			return

		# Check victory again after potential refill (if draw pile was empty)
		if PalaceRules.has_won(player):
			_crown_winner(player)
			return

		is_extra_turn = true
		_start_active_turn(gen)
		return

	# Draw back up to 3 cards from Draw Pile
	await _refill_hand_to_three(gen, player)
	if gen != _match_generation:
		return

	if PalaceRules.has_won(player):
		_crown_winner(player)
		return

	# Handle 4-of-a-Kind Burn -> Clear pile, NEXT player plays any card!
	if is_four_kind:
		var burned := discard_pile.duplicate()
		discard_pile.clear()
		burn_pile.append_array(burned)
		player.total_burns += 1
		total_burns_in_match += 1
		pile_burned.emit("burn_4", burned, player.index)
		announcement.emit("FOUR OF A KIND!", "Four %ss cleared %d cards! Next player plays anything!" % [cards[0].get_rank_label(), burned.size()], Color(1.0, 0.72, 0.22))
		if not player.is_human:
			bot_callout.emit(player.index, "4-OF-A-KIND BURN!")
		await _wait(0.65)
		if gen != _match_generation:
			return

	# Advance to next player
	is_extra_turn = false
	current_player_index = (current_player_index + 1) % players.size()
	_start_active_turn(gen)


func _execute_blind_flip(gen: int, player: PlayerState, card: CardData) -> void:
	_set_phase(Phase.RESOLVING)
	var slot_index := player.find_face_down_slot(card)
	var succeeded := PalaceRules.can_play_card(card, discard_pile)

	player.remove_card(card)
	blind_card_flipped.emit(player.index, card, slot_index, succeeded)

	if succeeded:
		announcement.emit(
			"BLIND FLIP: %s — SAFE!" % card.get_display_name(),
			"%s flipped a legal card from their Palace!" % player.display_name,
			Color(0.28, 0.88, 0.56)
		)
		discard_pile.append(card)
		await _wait(0.70)
		if gen != _match_generation:
			return

		if PalaceRules.has_won(player):
			_crown_winner(player)
			return

		if card.is_burn_card():
			var burned := discard_pile.duplicate()
			discard_pile.clear()
			burn_pile.append_array(burned)
			player.total_burns += 1
			total_burns_in_match += 1
			pile_burned.emit("burn_10", burned, player.index)
			announcement.emit("BLIND 10 BURN!", "%s burned the pile & goes again!" % player.display_name, Color(1.0, 0.48, 0.18))
			await _wait(0.60)
			if gen != _match_generation:
				return
			is_extra_turn = true
			_start_active_turn(gen)
			return

		if PalaceRules.has_four_of_a_kind_on_top(discard_pile):
			var burned := discard_pile.duplicate()
			discard_pile.clear()
			burn_pile.append_array(burned)
			player.total_burns += 1
			total_burns_in_match += 1
			pile_burned.emit("burn_4", burned, player.index)
			announcement.emit("BLIND 4-OF-A-KIND!", "Cleared the pile! Next player plays anything!", Color(1.0, 0.72, 0.22))
			await _wait(0.60)
			if gen != _match_generation:
				return

		if card.is_reset_card():
			announcement.emit("BLIND 2 — RESET!", "%s reset the pile to 2!" % player.display_name, Color(0.32, 0.72, 0.98))

		is_extra_turn = false
		current_player_index = (current_player_index + 1) % players.size()
		_start_active_turn(gen)
	else:
		announcement.emit(
			"BLIND FLIP: %s — TOO LOW!" % card.get_display_name(),
			"%s couldn't beat %s and must pick up the pile!" % [player.display_name, discard_pile.back().get_display_name()],
			Color(0.95, 0.35, 0.32)
		)
		await _wait(0.85)
		if gen != _match_generation:
			return
		await _execute_pickup(gen, player, card)


func _execute_pickup(gen: int, player: PlayerState, failed_blind_card: CardData) -> void:
	_set_phase(Phase.RESOLVING)
	var picked := discard_pile.duplicate()
	discard_pile.clear()
	if failed_blind_card != null:
		picked.append(failed_blind_card)

	for c in picked:
		player.hand.append(c)
	player.sort_hand()
	player.total_pickups += 1
	player.largest_pickup = maxi(player.largest_pickup, picked.size())

	pile_picked_up.emit(player.index, picked, failed_blind_card)
	if failed_blind_card == null:
		announcement.emit(
			"PICKED UP PILE (%d)" % picked.size(),
			"%s added the discard pile to their hand. Next player plays any card!" % player.display_name,
			Color(0.94, 0.62, 0.25)
		)

	await _wait(0.55)
	if gen != _match_generation:
		return

	is_extra_turn = false
	current_player_index = (current_player_index + 1) % players.size()
	_start_active_turn(gen)


func _refill_hand_to_three(gen: int, player: PlayerState) -> void:
	while player.hand.size() < 3 and not draw_pile.is_empty():
		var drawn: CardData = draw_pile.pop_back()
		player.hand.append(drawn)
		player.sort_hand()
		card_drawn.emit(player.index, drawn)
		await _wait(0.14)
		if gen != _match_generation:
			return


func _crown_winner(winner: PlayerState) -> void:
	_set_phase(Phase.GAME_OVER)
	var stats := {
		"turns": turn_number,
		"burns": total_burns_in_match,
		"winner_burns": winner.total_burns,
		"winner_pickups": winner.total_pickups,
		"human_won": winner.is_human,
		"player_count": player_count
	}
	announcement.emit(
		"RULER OF THE PALACE!" if winner.is_human else "%s RULES THE PALACE!" % winner.display_name.to_upper(),
		"%s cleared every card in %d turns!" % [winner.display_name, turn_number],
		Color(1.0, 0.84, 0.28)
	)
	winner_crowned.emit(winner, stats)


func get_current_player() -> PlayerState:
	if players.is_empty():
		return null
	return players[current_player_index]


func _set_phase(p: int) -> void:
	phase = p
	phase_changed.emit(phase)
