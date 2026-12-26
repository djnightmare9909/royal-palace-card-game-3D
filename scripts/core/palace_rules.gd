class_name PalaceRules
extends RefCounted


static func decks_for_player_count(player_count: int) -> int:
	return 1 if player_count <= 2 else 2


static func get_active_zone(player: PlayerState) -> String:
	if not player.hand.is_empty():
		return "hand"
	if player.get_face_up_count() > 0:
		return "face_up"
	if player.get_face_down_count() > 0:
		return "face_down"
	return "won"


static func has_won(player: PlayerState) -> bool:
	return get_active_zone(player) == "won"


## Core Palace legality check:
## - Empty discard pile: any card is legal.
## - 2 (Reset) and 10 (Burn): always legal on any card.
## - Otherwise: card.rank >= top_card.rank (note: if top_card is 2, rank is 2, so everything 3..14 >= 2!).
static func can_play_card(card: CardData, discard_pile: Array[CardData]) -> bool:
	if card == null:
		return false
	if discard_pile.is_empty():
		return true
	if card.is_reset_card() or card.is_burn_card():
		return true
	var top: CardData = discard_pile.back()
	return card.rank >= top.rank


static func can_play_cards(cards: Array[CardData], discard_pile: Array[CardData]) -> bool:
	if cards.is_empty():
		return false
	var first_rank := cards[0].rank
	for c in cards:
		if c == null or c.rank != first_rank:
			return false
	return can_play_card(cards[0], discard_pile)


static func get_playable_cards(player: PlayerState, discard_pile: Array[CardData]) -> Array[CardData]:
	var zone := get_active_zone(player)
	var result: Array[CardData] = []
	match zone:
		"hand":
			for c in player.hand:
				if can_play_card(c, discard_pile):
					result.append(c)
		"face_up":
			for c in player.get_face_up_cards():
				if can_play_card(c, discard_pile):
					result.append(c)
		"face_down":
			# Blind pick: any remaining face-down card can be chosen and flipped
			for c in player.get_face_down_cards():
				result.append(c)
	return result


## Checks if the top 4 cards on the discard pile share the exact same rank (4-of-a-kind burn).
static func has_four_of_a_kind_on_top(discard_pile: Array[CardData]) -> bool:
	var n := discard_pile.size()
	if n < 4:
		return false
	var target_rank := discard_pile[n - 1].rank
	for i in range(n - 4, n):
		if discard_pile[i].rank != target_rank:
			return false
	return true


## Counts how many consecutive cards of the top rank are currently on top of the discard pile (1..4+)
static func top_streak_count(discard_pile: Array[CardData]) -> int:
	if discard_pile.is_empty():
		return 0
	var top_card: CardData = discard_pile.back()
	var top_rank: int = top_card.rank
	var count := 0
	for i in range(discard_pile.size() - 1, -1, -1):
		if discard_pile[i].rank == top_rank:
			count += 1
		else:
			break
	return count


static func get_target_description(discard_pile: Array[CardData]) -> String:
	if discard_pile.is_empty():
		return "ANY CARD"
	var top: CardData = discard_pile.back()
	if top.rank == 2:
		return "ANY CARD (Reset by 2)"
	if top.rank == 14:
		return "A, 2 (Reset), or 10 (Burn)"
	return "%s or higher (or 2 / 10)" % top.get_rank_label()


static func get_idiot_proof_coach_text(
	player: PlayerState,
	discard_pile: Array[CardData],
	selected: Array[CardData],
	is_extra_turn_after_burn: bool = false
) -> String:
	var zone := get_active_zone(player)
	if zone == "won":
		return "Victory! You have cleared every card and claimed the Palace!"

	if zone == "face_down":
		if discard_pile.is_empty():
			return "Final Blind Phase! Click any of your face-down Palace cards to flip & play it."
		var top_card_fd: CardData = discard_pile.back()
		var top_lbl: String = top_card_fd.get_rank_label()
		return "Blind Phase! Pick any glowing face-down card to flip — need %s+ (or 2 / 10), else you pick up the pile!" % top_lbl

	var playable := get_playable_cards(player, discard_pile)
	if playable.is_empty():
		var pile_count := discard_pile.size()
		var top_card_np: CardData = discard_pile.back()
		return "No playable cards against %s. Click 'Pick Up Pile (%d)' to add them to your hand." % [
			top_card_np.get_display_name(), pile_count
		]

	if not selected.is_empty():
		var r_card := selected[0]
		var extra_same := 0
		var pool: Array[CardData] = player.hand if zone == "hand" else player.get_face_up_cards()
		for c in pool:
			if c.rank == r_card.rank and not selected.has(c):
				extra_same += 1
		var special_note := ""
		if r_card.is_burn_card():
			special_note = " — BURNS pile & you go again!"
		elif r_card.is_reset_card():
			special_note = " — RESETS pile to 2!"
		elif not discard_pile.is_empty() and discard_pile.back().rank == r_card.rank and (top_streak_count(discard_pile) + selected.size()) >= 4:
			special_note = " — 4-OF-A-KIND BURN!"
		if extra_same > 0:
			return "Selected %dx %s.%s Click Play (Space) or click %d more %s(s) to stack!" % [
				selected.size(), r_card.get_rank_label(), special_note, extra_same, r_card.get_rank_label()
			]
		return "Ready to play %dx %s.%s Click 'Play Selected' or press Space." % [
			selected.size(), r_card.get_rank_label(), special_note
		]

	if is_extra_turn_after_burn:
		return "Pile Burned! You get a FREE turn — play any glowing card!"

	if zone == "face_up":
		return "Face-Up Palace Phase! Click a glowing face-up card in front of you to play (%s)." % get_target_description(discard_pile)

	if discard_pile.is_empty():
		return "Your Turn! Pile is clear — play any card (tip: play your lowest card first!)."

	return "Your Turn! Play %s. Click glowing cards of the same rank, then Play (or double-click)." % get_target_description(discard_pile)
