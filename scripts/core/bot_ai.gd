class_name BotAI
extends RefCounted

enum Difficulty { CASUAL, ROYAL_GUARD, GRANDMASTER }

const BOT_ROSTER: Array[Dictionary] = [
	{"name": "Lady Evelyn", "title": "Duchess of Spades", "color": Color(0.86, 0.30, 0.36)},
	{"name": "Sir Cedric", "title": "Royal Knight", "color": Color(0.28, 0.58, 0.90)},
	{"name": "Baroness Isolde", "title": "Keeper of Keys", "color": Color(0.76, 0.42, 0.88)},
	{"name": "Archduke Rowan", "title": "Master of Coin", "color": Color(0.92, 0.62, 0.22)},
	{"name": "Countess Maren", "title": "Silver Sovereign", "color": Color(0.26, 0.78, 0.68)},
]


## Picks 3 cards from the 6-card opening hand to place face-up on the Palace.
static func choose_setup_face_up(hand: Array[CardData], difficulty: int = Difficulty.ROYAL_GUARD) -> Array[CardData]:
	var sorted := hand.duplicate()
	sorted.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.get_strategic_value() > b.get_strategic_value()
	)
	if difficulty == Difficulty.CASUAL and sorted.size() >= 4 and randf() < 0.35:
		# Casual bot occasionally swaps the 3rd and 4th best card
		var pick: Array[CardData] = [sorted[0], sorted[1], sorted[3]]
		return pick
	var chosen: Array[CardData] = []
	for i in range(mini(3, sorted.size())):
		chosen.append(sorted[i])
	return chosen


## Recommends the best move for either a Bot OR the Human "Hint" button!
## Returns Dictionary:
##   { "action": "play"|"pickup"|"flip_blind", "cards": Array[CardData], "reason": String }
static func choose_turn_action(
	player: PlayerState,
	discard_pile: Array[CardData],
	difficulty: int = Difficulty.ROYAL_GUARD,
	draw_pile_count: int = 0
) -> Dictionary:
	var zone := PalaceRules.get_active_zone(player)

	if zone == "face_down":
		var remaining := player.get_face_down_cards()
		if remaining.is_empty():
			return {"action": "pickup", "cards": [], "reason": "No cards left."}
		# Honest blind pick (never peeks at hidden rank!)
		var chosen: CardData = remaining[randi() % remaining.size()]
		return {
			"action": "flip_blind",
			"cards": [chosen],
			"reason": "Flipping a mystery face-down Palace card!"
		}

	var playable := PalaceRules.get_playable_cards(player, discard_pile)
	if playable.is_empty():
		return {
			"action": "pickup",
			"cards": [],
			"reason": "No legal card beats %s — must pick up the discard pile." % discard_pile.back().get_display_name()
		}

	# Group playable cards by rank
	var by_rank: Dictionary = {}
	for c in playable:
		if not by_rank.has(c.rank):
			by_rank[c.rank] = []
		by_rank[c.rank].append(c)

	# 1. Check for instant 4-of-a-kind burn opportunity! (Grandmaster & Royal Guard)
	if difficulty != Difficulty.CASUAL and not discard_pile.is_empty():
		var top_card: CardData = discard_pile.back()
		var top_rank: int = top_card.rank
		var streak := PalaceRules.top_streak_count(discard_pile)
		if top_rank != 10 and by_rank.has(top_rank):
			var group: Array = by_rank[top_rank]
			if streak + group.size() >= 4:
				var typed_cards: Array[CardData] = []
				for item in group:
					typed_cards.append(item)
				return {
					"action": "play",
					"cards": typed_cards,
					"reason": "Completes 4-of-a-kind (%s) to burn the pile!" % typed_cards[0].get_rank_label()
				}

	# 2. Check if playing a 10 is strategically awesome (huge dangerous pile >= 6 cards, or only option)
	if difficulty == Difficulty.GRANDMASTER and by_rank.has(10) and discard_pile.size() >= 6:
		var tens: Array = by_rank[10]
		# Play just ONE 10 to save any extra 10 for later!
		var single_ten: Array[CardData] = [tens[0]]
		return {
			"action": "play",
			"cards": single_ten,
			"reason": "Burns the large %d-card pile with a 10 and grants another turn!" % discard_pile.size()
		}

	# 3. Prefer lowest non-special card first!
	var normal_ranks: Array[int] = []
	for r in by_rank.keys():
		if r != 2 and r != 10:
			normal_ranks.append(r)
	normal_ranks.sort()

	if not normal_ranks.is_empty():
		var chosen_rank: int = normal_ranks[0]
		if difficulty == Difficulty.CASUAL and normal_ranks.size() > 1 and randf() < 0.25:
			chosen_rank = normal_ranks[1]

		var group: Array = by_rank[chosen_rank]
		var to_play: Array[CardData] = []

		# Decide how many copies to play together:
		# - Always play all copies if rank <= 9, or if draw pile is empty (racing to empty hand!), or if 4-of-a-kind
		# - For high cards (Q, K, A) while draw pile still has cards, Grandmaster plays 1 at a time to keep high ammo
		if zone == "face_up":
			# In face-up phase, play one or all matching low/mid cards (play 1 if high to conserve, or all if <= 10)
			if chosen_rank >= 12 and group.size() > 1 and difficulty == Difficulty.GRANDMASTER:
				to_play.append(group[0])
			else:
				for item in group:
					to_play.append(item)
		else:
			if chosen_rank >= 12 and draw_pile_count > 6 and group.size() > 1 and difficulty == Difficulty.GRANDMASTER:
				to_play.append(group[0])
			else:
				for item in group:
					to_play.append(item)

		var reason := "Play lowest legal rank (%s)" % to_play[0].get_rank_label()
		if to_play.size() > 1:
			reason = "Play %dx %s together to shed cards faster" % [to_play.size(), to_play[0].get_rank_label()]
		return {"action": "play", "cards": to_play, "reason": reason}

	# 4. Only special cards (2 or 10) are playable
	# Prefer 2 (Reset) over 10 (Burn) when discard pile is small; prefer 10 when pile is big (or when 2 not available)
	if by_rank.has(10) and (not by_rank.has(2) or discard_pile.size() >= 4):
		var ten_card: CardData = by_rank[10][0]
		return {
			"action": "play",
			"cards": [ten_card],
			"reason": "Play 10 to burn the pile and take a free follow-up turn!"
		}

	if by_rank.has(2):
		var two_card: CardData = by_rank[2][0]
		return {
			"action": "play",
			"cards": [two_card],
			"reason": "Play 2 to reset the pile down to 2!"
		}

	var fallback: CardData = playable[0]
	return {"action": "play", "cards": [fallback], "reason": "Play %s." % fallback.get_display_name()}
