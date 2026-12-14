class_name TurnResult
extends RefCounted

var state_before: GameState
var state_after: GameState

var intents: Array[ActionIntent] = []

var moved_unit_ids: Array[int] = []
var conflict1_survivor_unit_ids: Array[int] = []
var conflict1_defeated_unit_ids: Array[int] = []
var conflict2_survivor_unit_ids: Array[int] = []
var conflict2_defeated_unit_ids: Array[int] = []
var knocked_back_unit_ids: Array[int] = []
var knocked_back_records: Array[Dictionary] = []
var dead_unit_ids: Array[int] = []

var picked_bag_records: Array[Dictionary] = []
var thrown_bag_records: Array[Dictionary] = []
var dropped_bag_records: Array[Dictionary] = []
var dropped_bag_ids: Array[int] = []

var stun_next_turn_unit_ids: Array[int] = []


func duplicate_snapshot() -> TurnResult:
	var copy := TurnResult.new()
	copy.state_before = state_before.duplicate_state() if state_before != null else null
	copy.state_after = state_after.duplicate_state() if state_after != null else null
	for intent in intents:
		copy.intents.append(intent.duplicate_state() if intent != null else null)
	copy.moved_unit_ids = moved_unit_ids.duplicate()
	copy.conflict1_survivor_unit_ids = conflict1_survivor_unit_ids.duplicate()
	copy.conflict1_defeated_unit_ids = conflict1_defeated_unit_ids.duplicate()
	copy.conflict2_survivor_unit_ids = conflict2_survivor_unit_ids.duplicate()
	copy.conflict2_defeated_unit_ids = conflict2_defeated_unit_ids.duplicate()
	copy.knocked_back_unit_ids = knocked_back_unit_ids.duplicate()
	copy.knocked_back_records = knocked_back_records.duplicate(true)
	copy.dead_unit_ids = dead_unit_ids.duplicate()
	copy.picked_bag_records = picked_bag_records.duplicate(true)
	copy.thrown_bag_records = thrown_bag_records.duplicate(true)
	copy.dropped_bag_records = dropped_bag_records.duplicate(true)
	copy.dropped_bag_ids = dropped_bag_ids.duplicate()
	copy.stun_next_turn_unit_ids = stun_next_turn_unit_ids.duplicate()
	return copy
