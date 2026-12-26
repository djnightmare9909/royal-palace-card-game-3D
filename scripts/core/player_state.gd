class_name PlayerState
extends RefCounted

var index: int = 0
var display_name: String = "Player"
var title_role: String = "Challenger"
var is_human: bool = false
var accent_color: Color = Color(0.85, 0.70, 0.28)

var hand: Array[CardData] = []
## Fixed 3-slot arrays so cards visually remain on their exact table pedestals.
## Empty slots store null.
var face_up: Array = [null, null, null]
var face_down: Array = [null, null, null]

var total_burns: int = 0
var total_pickups: int = 0
var largest_pickup: int = 0


func _init(p_index: int = 0, p_name: String = "Player", p_is_human: bool = false, p_title: String = "Challenger", p_color: Color = Color(0.85, 0.70, 0.28)) -> void:
	index = p_index
	display_name = p_name
	is_human = p_is_human
	title_role = p_title
	accent_color = p_color


func sort_hand() -> void:
	hand.sort_custom(func(a: CardData, b: CardData) -> bool:
		return a.get_hand_sort_key() < b.get_hand_sort_key()
	)


func get_face_up_cards() -> Array[CardData]:
	var result: Array[CardData] = []
	for slot in face_up:
		if slot is CardData:
			result.append(slot)
	return result


func get_face_down_cards() -> Array[CardData]:
	var result: Array[CardData] = []
	for slot in face_down:
		if slot is CardData:
			result.append(slot)
	return result


func get_face_up_count() -> int:
	var c := 0
	for slot in face_up:
		if slot != null:
			c += 1
	return c


func get_face_down_count() -> int:
	var c := 0
	for slot in face_down:
		if slot != null:
			c += 1
	return c


func total_remaining_cards() -> int:
	return hand.size() + get_face_up_count() + get_face_down_count()


func find_face_up_slot(card: CardData) -> int:
	for i in range(3):
		if face_up[i] == card:
			return i
	return -1


func find_face_down_slot(card: CardData) -> int:
	for i in range(3):
		if face_down[i] == card:
			return i
	return -1


func remove_card(card: CardData) -> String:
	var idx := hand.find(card)
	if idx >= 0:
		hand.remove_at(idx)
		return "hand"
	var up_slot := find_face_up_slot(card)
	if up_slot >= 0:
		face_up[up_slot] = null
		return "face_up"
	var down_slot := find_face_down_slot(card)
	if down_slot >= 0:
		face_down[down_slot] = null
		return "face_down"
	return ""
