
extends SceneTree


func _init() -> void:
	var cases := {
		"push after conflict one, with bag left at impact": _test_push_after_conflict_one,
		"two-cell diagonal throw pushes one cell": _test_diagonal_push,
		"board edge keeps the stayer in place without swallowing the bag": _test_board_edge,
		"legacy landing for actions other than active stay": _test_only_active_stay_pushes,
		"two throws from the same direction push once": _test_same_direction,
		"mixed directions cancel and block pickup": _test_mixed_directions,
		"occupied landing: awake occupant beats immediately stunned knocked-back unit": _test_occupied_landing,
		"simultaneous hits use the same board in either order": _test_simultaneous_hits,
		"simultaneous landings on one tile are resolved together": _test_shared_landing,
		"stun changes conflict one on the following turn": _test_stun_priority_in_conflict_one,
		"conflict two: knocked-back unit beats pre-stunned occupant on coins, loses to awake occupant": _test_stun_priority_in_conflict_two,
		"stun blocks movement, pick, and throw": _test_stun_blocks_actions,
		"another hit renews stun and a clear turn ends it": _test_stun_renewal_and_recovery,
		"smaller id always loses exact ties in both conflicts": _test_smaller_id_always_loses_ties,
		"wall-edge hit followed by attacker kill collects bag and drop": _test_wall_edge_follow_up_kill,
	}
	var failures := 0
	for label in cases:
		var test_case: Callable = cases[label]
		if not test_case.call():
			push_error("stay_push_smoke: %s" % label)
			failures += 1

	if failures == 0:
		print("stay_push_smoke: PASS (%d cases)" % cases.size())
		quit(0)
	else:
		print("stay_push_smoke: FAIL (%d of %d cases)" % [failures, cases.size()])
		quit(1)


func _test_push_after_conflict_one() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var state := _board([_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 3), _unit(3, Vector2i(1, 3), 1)])
	var result := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.MOVE, impact),
	])
	var final_guard := result.state_after.get_unit_by_id(2)
	var throw_record := result.thrown_bag_records[0] if result.thrown_bag_records.size() == 1 else {}
	var thrown_bag := result.state_after.get_bag_by_id(throw_record.get("bag_id", -1))
	return (
		result.conflict1_defeated_unit_ids == [3]
		and _has_knockback(result, 2, impact, landing)
		and final_guard.alive and final_guard.pos == landing and final_guard.stun_turns == 1
		and thrown_bag != null and thrown_bag.pos == impact and thrown_bag.coins == 2
		and state.get_unit_by_id(2).pos == impact and state.bags.is_empty()
	)


func _test_diagonal_push() -> bool:
	var impact := Vector2i(2, 2)
	var landing := Vector2i(3, 3)
	var state := _board([_unit(1, Vector2i.ZERO, 5), _unit(2, impact, 1)])
	var result := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
	])
	return _has_knockback(result, 2, impact, landing) and result.state_after.get_unit_by_id(2).pos == landing


func _test_board_edge() -> bool:
	var impact := Vector2i(6, 2)
	var resolver := TurnResolver.new()
	var state := _board([_unit(1, Vector2i(5, 2), 5), _unit(2, impact, 1)])
	var hit := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
	])
	var guard := hit.state_after.get_unit_by_id(2)
	if not (
		_has_knockback(hit, 2, impact, impact)
		and guard.alive and guard.pos == impact and guard.stun_turns == 1
		and guard.coins == 1 and hit.picked_bag_records.is_empty()
		and hit.state_after.bags.size() == 1 and hit.state_after.bags[0].pos == impact
		and hit.state_after.bags[0].coins == 2
	):
		return false
	# Recovery turn: still stunned at turn start -> cannot pick up yet.
	var recovery := resolver.resolve_turn(hit.state_after, [
		_action(1, ActionType.STAY), _action(2, ActionType.STAY),
	])
	var rec_guard := recovery.state_after.get_unit_by_id(2)
	if rec_guard.stun_turns != 0 or rec_guard.coins != 1 or recovery.state_after.bags.size() != 1:
		return false
	# Post-recovery clear turn: un-hit & un-stunned -> finally picks up the $2 bag.
	var collect := resolver.resolve_turn(recovery.state_after, [
		_action(1, ActionType.STAY), _action(2, ActionType.STAY),
	])
	var final_guard := collect.state_after.get_unit_by_id(2)
	return (
		final_guard.coins == 3 and collect.state_after.bags.is_empty()
		and collect.picked_bag_records.size() == 1 and collect.picked_bag_records[0]["unit_id"] == 2
	)


func _test_only_active_stay_pushes() -> bool:
	var impact := Vector2i(2, 2)
	var origin := Vector2i(2, 3)
	var mover_board := _board([_unit(1, Vector2i(1, 2), 5), _unit(2, origin, 1)])
	var moved := TurnResolver.new().resolve_turn(mover_board, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.MOVE, impact),
	])
	if not _has_knockback(moved, 2, impact, origin) or moved.state_after.get_unit_by_id(2).pos != origin:
		return false

	for action_type in [ActionType.STAY, ActionType.THROW, ""]:
		var guard := _unit(2, impact, 5)
		var state := _board([_unit(1, Vector2i(1, 2), 5), guard])
		var intents: Array[ActionIntent] = [_action(1, ActionType.THROW, impact, 2)]
		match action_type:
			ActionType.STAY:
				guard.stun_turns = 1
				intents.append(_action(2, ActionType.STAY))
			ActionType.THROW:
				intents.append(_action(2, ActionType.THROW, Vector2i(2, 1), 2))
		var result := TurnResolver.new().resolve_turn(state, intents)
		if not _has_knockback(result, 2, impact, impact) or result.state_after.get_unit_by_id(2).pos != impact:
			return false
		if action_type == ActionType.THROW and result.thrown_bag_records.size() != 2:
			return false
	return true


func _test_same_direction() -> bool:
	var impact := Vector2i(2, 2)
	var landing := Vector2i(3, 2)
	var state := _board([
		_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 1), _unit(3, Vector2i(1, 2), 5),
	])
	var result := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.THROW, impact, 2),
	])
	return (
		result.thrown_bag_records.size() == 2 and result.knocked_back_unit_ids == [2]
		and _has_knockback(result, 2, impact, landing) and result.state_after.get_unit_by_id(2).pos == landing
	)


func _test_mixed_directions() -> bool:
	var impact := Vector2i(2, 2)
	for second_thrower in [Vector2i(3, 2), Vector2i(2, 1)]:
		var state := _board([
			_unit(1, Vector2i(0, 2), 5), _unit(2, second_thrower, 5),
			_unit(3, Vector2i(1, 2), 5), _unit(4, impact, 1),
		])
		var result := TurnResolver.new().resolve_turn(state, [
			_action(1, ActionType.THROW, impact, 2),
			_action(2, ActionType.THROW, impact, 2),
			_action(3, ActionType.THROW, impact, 2),
			_action(4, ActionType.STAY),
		])
		var guard := result.state_after.get_unit_by_id(4)
		if result.thrown_bag_records.size() != 3 or result.knocked_back_unit_ids != [4]:
			return false
		if (
			not _has_knockback(result, 4, impact, impact) or guard.pos != impact
			or guard.stun_turns != 1 or guard.coins != 1 or not result.picked_bag_records.is_empty()
			or result.state_after.bags.size() != 3
		):
			return false
	return true


func _test_occupied_landing() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var state := _board([_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 1), _unit(3, landing, 5)])
	var result := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
	])
	var occupant := result.state_after.get_unit_by_id(3)
	var knocked := result.state_after.get_unit_by_id(2)
	# Unit 2 ($1) is stunned immediately upon knockback, so awake occupant 3 ($5) wins Conflict 2
	# and automatically collects unit 2's $1 drop in Step 8 (5 -> 6).
	return (
		result.conflict1_defeated_unit_ids.is_empty()
		and result.conflict2_survivor_unit_ids == [3]
		and result.conflict2_defeated_unit_ids == [2]
		and _has_knockback(result, 2, impact, landing)
		and not knocked.alive and knocked.stun_turns == 0
		and occupant.alive and occupant.pos == landing and occupant.coins == 6
		and result.stun_next_turn_unit_ids.is_empty()
		and result.dropped_bag_records.size() == 1
		and result.dropped_bag_records[0]["pos"] == landing
		and result.dropped_bag_records[0]["coins"] == 1
	)


func _test_simultaneous_hits() -> bool:
	var first := Vector2i(1, 2)
	var second := Vector2i(2, 2)
	var last := Vector2i(2, 3)
	var units: Array[UnitState] = [
		_unit(1, Vector2i(0, 2), 5), _unit(2, first, 1),
		_unit(3, Vector2i(2, 1), 5), _unit(4, second, 1),
	]
	var intents: Array[ActionIntent] = [
		_action(1, ActionType.THROW, first, 2), _action(2, ActionType.STAY),
		_action(3, ActionType.THROW, second, 2), _action(4, ActionType.STAY),
	]
	for order in range(2):
		var result := TurnResolver.new().resolve_turn(_board(units), intents)
		if result.knocked_back_unit_ids.size() != 2 or not result.conflict2_defeated_unit_ids.is_empty():
			return false
		if not _has_knockback(result, 2, first, second) or not _has_knockback(result, 4, second, last):
			return false
		if result.state_after.get_unit_by_id(2).pos != second or result.state_after.get_unit_by_id(4).pos != last:
			return false
		units.reverse()
		intents.reverse()
	return true


func _test_shared_landing() -> bool:
	var left := Vector2i(1, 2)
	var right := Vector2i(3, 2)
	var landing := Vector2i(2, 2)
	var state := _board([
		_unit(1, Vector2i(0, 2), 5), _unit(2, left, 1),
		_unit(3, Vector2i(4, 2), 5), _unit(4, right, 2),
	])
	var result := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, left, 2), _action(2, ActionType.STAY),
		_action(3, ActionType.THROW, right, 2), _action(4, ActionType.STAY),
	])
	return (
		_has_knockback(result, 2, left, landing) and _has_knockback(result, 4, right, landing)
		and result.conflict2_survivor_unit_ids == [2] and result.conflict2_defeated_unit_ids == [4]
		and result.stun_next_turn_unit_ids == [2]
	)


func _test_stun_priority_in_conflict_one() -> bool:
	var player_pos := Vector2i(5, 2)
	var edge := Vector2i(6, 2)
	var state := _board([_unit(1, player_pos, 5), _unit(2, edge, 1)])
	var resolver := TurnResolver.new()
	var move := _action(1, ActionType.MOVE, edge)
	var stay := _action(2, ActionType.STAY)
	var before_hit := resolver.resolve_turn(state, [move, stay])
	if before_hit.conflict1_defeated_unit_ids != [1]:
		return false

	var hit := resolver.resolve_turn(state, [_action(1, ActionType.THROW, edge, 2), stay])
	var hit_guard := hit.state_after.get_unit_by_id(2)
	if not hit_guard.alive or hit_guard.pos != edge or hit_guard.stun_turns != 1:
		return false

	var follow_up := resolver.resolve_turn(hit.state_after, [move, stay])
	var winner := follow_up.state_after.get_unit_by_id(1)
	return (
		follow_up.conflict1_defeated_unit_ids == [2]
		and winner.alive and winner.pos == edge and winner.coins == 6
		and follow_up.stun_next_turn_unit_ids.is_empty()
	)


func _test_stun_priority_in_conflict_two() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var resolver := TurnResolver.new()

	# Case A: Knocked-back unit ($1, immediately stunned) vs pre-stunned occupant ($5, stun=1):
	# Both are stunned in Conflict 2 -> poorer unit 2 ($1) beats richer unit 3 ($5), stays stunned,
	# and does not pick up the $5 death drop.
	var stunned_rich := _unit(3, landing, 5)
	stunned_rich.stun_turns = 1
	var state_a := _board([_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 1), stunned_rich])
	var res_a := resolver.resolve_turn(state_a, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
	])
	var winner_a := res_a.state_after.get_unit_by_id(2)
	if not (
		res_a.conflict1_defeated_unit_ids.is_empty()
		and res_a.conflict2_survivor_unit_ids == [2]
		and res_a.conflict2_defeated_unit_ids == [3]
		and winner_a.alive and winner_a.pos == landing and winner_a.stun_turns == 1 and winner_a.coins == 1
		and res_a.stun_next_turn_unit_ids == [2]
	):
		return false

	# Case B: Knocked-back unit ($5, immediately stunned) vs pre-stunned poorer occupant ($1, stun=1):
	# Both are stunned in Conflict 2 -> poorer pre-stunned occupant 3 ($1) beats unit 2 ($5) and recovers stun (1->0)
	# without picking up unit 2's $5 drop on this recovery turn.
	var stunned_poor := _unit(3, landing, 1)
	stunned_poor.stun_turns = 1
	var state_b := _board([_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 5), stunned_poor])
	var res_b := resolver.resolve_turn(state_b, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
	])
	var winner_b := res_b.state_after.get_unit_by_id(3)
	return (
		res_b.conflict1_defeated_unit_ids.is_empty()
		and res_b.conflict2_survivor_unit_ids == [3]
		and res_b.conflict2_defeated_unit_ids == [2]
		and winner_b.alive and winner_b.pos == landing and winner_b.stun_turns == 0 and winner_b.coins == 1
		and res_b.stun_next_turn_unit_ids.is_empty()
	)


func _test_stun_blocks_actions() -> bool:
	var origin := Vector2i(1, 2)
	var target := Vector2i(2, 2)
	var unit := _unit(1, origin, 5)
	unit.stun_turns = 1
	var state := _board([unit])
	var bag := BagState.new()
	bag.id = 10
	bag.pos = origin
	bag.coins = 2
	state.bags.append(bag)

	var attempts: Array[ActionIntent] = [
		_action(1, ActionType.MOVE, target), _action(1, ActionType.STAY), _action(1, ActionType.THROW, target, 2),
	]
	for intent in attempts:
		var result := TurnResolver.new().resolve_turn(state, [intent])
		var after := result.state_after.get_unit_by_id(1)
		if after.pos != origin or after.coins != 5 or after.stun_turns != 0:
			return false
		if not result.moved_unit_ids.is_empty() or not result.picked_bag_records.is_empty():
			return false
		if not result.thrown_bag_records.is_empty() or result.state_after.bags.size() != 1:
			return false
	return unit.stun_turns == 1 and state.get_bag_by_id(bag.id) != null


func _test_stun_renewal_and_recovery() -> bool:
	var impact := Vector2i(1, 2)
	var destination := Vector2i(2, 2)
	var guard := _unit(2, impact, 1)
	guard.stun_turns = 1
	var state := _board([_unit(1, Vector2i(0, 2), 5), guard])
	var resolver := TurnResolver.new()

	var hit := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
	])
	var hit_guard := hit.state_after.get_unit_by_id(2)
	if not _has_knockback(hit, 2, impact, impact):
		return false
	if hit_guard.pos != impact or hit_guard.stun_turns != 1 or hit.stun_next_turn_unit_ids != [2]:
		return false

	var move := _action(2, ActionType.MOVE, destination)
	var clear_turn := resolver.resolve_turn(hit.state_after, [move])
	var recovering_guard := clear_turn.state_after.get_unit_by_id(2)
	if recovering_guard.pos != impact or recovering_guard.stun_turns != 0:
		return false

	var recovered := resolver.resolve_turn(clear_turn.state_after, [move])
	return recovered.moved_unit_ids == [2] and recovered.state_after.get_unit_by_id(2).pos == destination


func _test_smaller_id_always_loses_ties() -> bool:
	var resolver := TurnResolver.new()
	var target := Vector2i(2, 2)

	# Conflict 1: equal coins & entry_coins -> smaller ID loses regardless of unit array order.
	for reverse_order in [false, true]:
		var u1 := _unit(1, Vector2i(1, 2), 3)
		var u2 := _unit(2, Vector2i(3, 2), 3)
		var units: Array[UnitState] = [u1, u2]
		if reverse_order:
			units.reverse()
		var result := resolver.resolve_turn(_board(units), [
			_action(1, ActionType.MOVE, target),
			_action(2, ActionType.MOVE, target),
		])
		if result.conflict1_survivor_unit_ids != [2] or result.conflict1_defeated_unit_ids != [1]:
			return false

	# Entry coins still take precedence over ID when current coins match.
	var lower_entry := _unit(1, Vector2i(1, 2), 3)
	lower_entry.entry_coins = 2
	var higher_entry := _unit(2, Vector2i(3, 2), 3)
	higher_entry.entry_coins = 3
	var entry_result := resolver.resolve_turn(_board([lower_entry, higher_entry]), [
		_action(1, ActionType.MOVE, target),
		_action(2, ActionType.MOVE, target),
	])
	if entry_result.conflict1_survivor_unit_ids != [1] or entry_result.conflict1_defeated_unit_ids != [2]:
		return false

	# Conflict 2: simultaneous knockback landing tie -> larger ID wins, smaller ID loses.
	var left := Vector2i(1, 2)
	var right := Vector2i(3, 2)
	var c2_state := _board([
		_unit(1, Vector2i(0, 2), 5), _unit(2, left, 2),
		_unit(3, Vector2i(4, 2), 5), _unit(4, right, 2),
	])
	var c2_result := resolver.resolve_turn(c2_state, [
		_action(1, ActionType.THROW, left, 2), _action(2, ActionType.STAY),
		_action(3, ActionType.THROW, right, 2), _action(4, ActionType.STAY),
	])
	return (
		c2_result.conflict2_survivor_unit_ids == [4]
		and c2_result.conflict2_defeated_unit_ids == [2]
		and c2_result.stun_next_turn_unit_ids == [4]
	)


func _test_wall_edge_follow_up_kill() -> bool:
	var attacker_pos := Vector2i(5, 2)
	var edge := Vector2i(6, 2)
	var resolver := TurnResolver.new()
	var state := _board([_unit(1, attacker_pos, 4), _unit(2, edge, 1)])
	var hit := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, edge, 2), _action(2, ActionType.STAY),
	])
	if hit.state_after.get_unit_by_id(2).coins != 1 or hit.state_after.bags.size() != 1:
		return false
	var kill := resolver.resolve_turn(hit.state_after, [
		_action(1, ActionType.MOVE, edge), _action(2, ActionType.STAY),
	])
	var attacker := kill.state_after.get_unit_by_id(1)
	var guard := kill.state_after.get_unit_by_id(2)
	# Attacker ($2) kills stunned guard ($1S) and collects both the $2 thrown bag and the $1 death drop (-> $5).
	return (
		attacker.alive and not guard.alive and attacker.pos == edge
		and attacker.coins == 5 and kill.state_after.bags.is_empty()
		and kill.picked_bag_records.size() == 2
	)


func _board(units: Array[UnitState]) -> GameState:
	var state := GameState.new()
	state.units.assign(units)
	return state


func _unit(id: int, pos: Vector2i, coins: int) -> UnitState:
	var unit := UnitState.new()
	unit.id = id
	unit.pos = pos
	unit.coins = coins
	unit.entry_coins = coins
	return unit


func _action(id: int, type: String, target := Vector2i.ZERO, amount := 0) -> ActionIntent:
	var intent := ActionIntent.new()
	intent.actor_id = id
	intent.type = type
	intent.target_pos = target
	intent.throw_amount = amount
	return intent


func _has_knockback(result: TurnResult, id: int, from: Vector2i, to: Vector2i) -> bool:
	for record in result.knocked_back_records:
		if record["unit_id"] == id and record["from"] == from and record["to"] == to:
			return true
	return false
