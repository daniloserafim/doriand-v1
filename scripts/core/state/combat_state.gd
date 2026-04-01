extends RefCounted
class_name CombatState

var active: bool = false
var phase: String = ""
var mode: String = ""
var current_prompt_player_id: String = ""
var initiator_player_id: String = ""
var attacker_player_ids: Array[String] = []
var defender_player_ids: Array[String] = []
var target_player_id: String = ""
var target_kind: String = ""
var target_id: String = ""
var target_vertex_id: String = ""
var source_vertex_id: String = ""
var route_vertex_ids: Array[String] = []
var route_edge_ids: Array[String] = []
var pending_permission_request: Dictionary = {}
var pending_context: Dictionary = {}
var return_to_turn_phase: String = ""
var participation: Dictionary = {}
var participants_by_side: Dictionary = {
	"attackers": [],
	"defenders": [],
}
var participant_states: Dictionary = {}
var turn_order: Array[String] = []
var active_participant_id: String = ""
var active_side: String = ""
var combat_round: int = 0
var attack_dice_results: Array[int] = []
var treasure_dice_results: Array[int] = []
var betting_round: int = 0
var betting_turn_player_ids: Array[String] = []
var betting_turn_index: int = 0
var bets_by_player: Dictionary = {}
var bet_audit_log: Array[String] = []
var tie_break_state: Dictionary = {}
var pending_spoils: Dictionary = {}
var used_virtues_by_player: Dictionary = {}
var log_lines: Array[String] = []

func clear_for_new_combat() -> void:
	active = false
	phase = ""
	mode = ""
	current_prompt_player_id = ""
	initiator_player_id = ""
	attacker_player_ids.clear()
	defender_player_ids.clear()
	target_player_id = ""
	target_kind = ""
	target_id = ""
	target_vertex_id = ""
	source_vertex_id = ""
	route_vertex_ids.clear()
	route_edge_ids.clear()
	pending_permission_request.clear()
	pending_context.clear()
	return_to_turn_phase = ""
	participation.clear()
	participants_by_side = {
		"attackers": [],
		"defenders": [],
	}
	participant_states.clear()
	turn_order.clear()
	active_participant_id = ""
	active_side = ""
	combat_round = 0
	attack_dice_results.clear()
	treasure_dice_results.clear()
	betting_round = 0
	betting_turn_player_ids.clear()
	betting_turn_index = 0
	bets_by_player.clear()
	bet_audit_log.clear()
	tie_break_state.clear()
	pending_spoils.clear()
	used_virtues_by_player.clear()
	log_lines.clear()

func to_dictionary() -> Dictionary:
	return {
		"active": active,
		"phase": phase,
		"mode": mode,
		"current_prompt_player_id": current_prompt_player_id,
		"initiator_player_id": initiator_player_id,
		"attacker_player_ids": attacker_player_ids.duplicate(),
		"defender_player_ids": defender_player_ids.duplicate(),
		"target_player_id": target_player_id,
		"target_kind": target_kind,
		"target_id": target_id,
		"target_vertex_id": target_vertex_id,
		"source_vertex_id": source_vertex_id,
		"route_vertex_ids": route_vertex_ids.duplicate(),
		"route_edge_ids": route_edge_ids.duplicate(),
		"pending_permission_request": pending_permission_request.duplicate(true),
		"pending_context": pending_context.duplicate(true),
		"return_to_turn_phase": return_to_turn_phase,
		"participation": participation.duplicate(true),
		"participants_by_side": participants_by_side.duplicate(true),
		"participant_states": participant_states.duplicate(true),
		"turn_order": turn_order.duplicate(),
		"active_participant_id": active_participant_id,
		"active_side": active_side,
		"combat_round": combat_round,
		"attack_dice_results": attack_dice_results.duplicate(),
		"treasure_dice_results": treasure_dice_results.duplicate(),
		"betting_round": betting_round,
		"betting_turn_player_ids": betting_turn_player_ids.duplicate(),
		"betting_turn_index": betting_turn_index,
		"bets_by_player": bets_by_player.duplicate(true),
		"bet_audit_log": bet_audit_log.duplicate(),
		"tie_break_state": tie_break_state.duplicate(true),
		"pending_spoils": pending_spoils.duplicate(true),
		"used_virtues_by_player": used_virtues_by_player.duplicate(true),
		"log_lines": log_lines.duplicate(),
	}
