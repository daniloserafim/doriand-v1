extends RefCounted
class_name DeckState

var draw_pile: Array[String] = []
var discard_pile: Array[String] = []
var hand_card_ids: Array[String] = []
var grimoire_card_ids: Array[String] = []
var active_card_ids: Array[String] = []

func to_dictionary() -> Dictionary:
	return {
		"draw_pile": draw_pile.duplicate(),
		"discard_pile": discard_pile.duplicate(),
		"hand_card_ids": hand_card_ids.duplicate(),
		"grimoire_card_ids": grimoire_card_ids.duplicate(),
		"active_card_ids": active_card_ids.duplicate(),
	}
