class_name CardData
extends RefCounted

const SUITS: Array[String] = ["spades", "hearts", "diamonds", "clubs"]
const RANK_MIN := 2
const RANK_MAX := 14 # Ace

var id: int = 0
var rank: int = 2 # 2=Reset, 3..9, 10=Burn, 11=J, 12=Q, 13=K, 14=A
var suit: String = "spades"
var deck_index: int = 0


func _init(p_id: int = 0, p_rank: int = 2, p_suit: String = "spades", p_deck_index: int = 0) -> void:
	id = p_id
	rank = p_rank
	suit = p_suit
	deck_index = p_deck_index


func is_reset_card() -> bool:
	return rank == 2


func is_burn_card() -> bool:
	return rank == 10


func is_special() -> bool:
	return rank == 2 or rank == 10


func get_rank_label() -> String:
	match rank:
		11: return "J"
		12: return "Q"
		13: return "K"
		14: return "A"
		_: return str(rank)


func get_rank_word() -> String:
	match rank:
		11: return "jack"
		12: return "queen"
		13: return "king"
		14: return "ace"
		_: return str(rank)


func get_suit_symbol() -> String:
	match suit:
		"spades": return "♠"
		"hearts": return "♥"
		"diamonds": return "♦"
		"clubs": return "♣"
		_: return ""


func is_red_suit() -> bool:
	return suit == "hearts" or suit == "diamonds"


func get_display_name() -> String:
	return "%s%s" % [get_rank_label(), get_suit_symbol()]


func get_texture_path() -> String:
	return "res://assets/cards/fronts/%s_of_%s.png" % [get_rank_word(), suit]


## Strategic strength for sorting hands and smart Palace face-up selection:
## 10 (Burn) > 2 (Reset) > A > K > Q > J > 9 > 8 > 7 > 6 > 5 > 4 > 3
func get_strategic_value() -> int:
	if rank == 10:
		return 100
	if rank == 2:
		return 90
	return rank


## Sort key for player hand display: ascending normal ranks (3..A), with 2 and 10 on the right for easy access
func get_hand_sort_key() -> int:
	var suit_order := SUITS.find(suit)
	var base: int = rank
	if rank == 2:
		base = 15
	elif rank == 10:
		base = 16
	return base * 10 + suit_order


static func create_shoe(num_decks: int) -> Array[CardData]:
	var cards: Array[CardData] = []
	var next_id := 1
	for d in range(num_decks):
		for s in SUITS:
			for r in range(RANK_MIN, RANK_MAX + 1):
				cards.append(CardData.new(next_id, r, s, d))
				next_id += 1
	return cards
