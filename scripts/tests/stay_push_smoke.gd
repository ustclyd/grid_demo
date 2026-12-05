
extends SceneTree


func _init() -> void:
	var cases := {
		"push after conflict one, with bag left at impact": _test_push_after_conflict_one,
		"two-cell diagonal throw pushes one cell": _test_diagonal_push,
		"board edge keeps the stayer in place without swallowing the bag": _test_board_edge,
		"all stationary actions push while movers bounce back to origin": _test_stationary_actions_all_push,
		"two throws from the same direction push once": _test_same_direction,
		"mixed directions cancel stationary pushes while movers still bounce back": _test_mixed_directions,
		"occupied landing: awake occupant beats immediately stunned knocked-back unit": _test_occupied_landing,
		"simultaneous hits use the same board in either order": _test_simultaneous_hits,
		"simultaneous stationary knockback swap resolves cleanly in either order": _test_simultaneous_stationary_knockback_swap,
		"simultaneous landings on one tile are resolved together": _test_shared_landing,
		"stun changes conflict one on the following turn": _test_stun_priority_in_conflict_one,
		"conflict two: knocked-back unit beats pre-stunned occupant on coins, loses to awake occupant": _test_stun_priority_in_conflict_two,
		"stun blocks movement, pick, and throw": _test_stun_blocks_actions,
		"another hit pushes and renews stun, and a clear turn ends it": _test_stun_renewal_and_recovery,
		"consecutive two-turn L-shaped pinball push renews stun and blocks pickup": _test_consecutive_l_shaped_pinball_push,
		"pushed thrower still lands its own bag on target": _test_thrower_pushed_while_own_bag_hits,
		"mutual throw recoil pushes both throwers apart (interior and wall edge)": _test_mutual_throw_recoil,
		"conflict one survivor knockback coupling (mover-kills-stunned and thrower-kills-mover)": _test_conflict1_survivor_knockback_coupling,
		"wall-clamped corner hit vs pushed unit resolves in conflict two": _test_wall_clamped_vs_pushed_into_corner_conflict2,
		"pushed pre-stunned and thrower units resolve conflict two as stunned": _test_pushed_stunned_and_thrower_conflict2_outcomes,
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


func _test_stationary_actions_all_push() -> bool:
	var impact := Vector2i(2, 2)
	var landing := Vector2i(3, 2)
	var origin := Vector2i(2, 3)
	var mover_board := _board([_unit(1, Vector2i(1, 2), 5), _unit(2, origin, 1)])
	var moved := TurnResolver.new().resolve_turn(mover_board, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.MOVE, impact),
	])
	if not _has_knockback(moved, 2, impact, origin) or moved.state_after.get_unit_by_id(2).pos != origin:
		return false

	# Scheme B: pre-stunned STAY, THROW, omitted intent, and blocked MOVE all have pos == prev_pos -> push 1 cell!
	for mode: String in ["pre_stun", ActionType.THROW, "implicit_stay", "blocked_move"]:
		var guard_pos := Vector2i(2, 0) if mode == "blocked_move" else impact
		var shooter_pos := Vector2i(1, 0) if mode == "blocked_move" else Vector2i(1, 2)
		var expected_landing := Vector2i(3, 0) if mode == "blocked_move" else landing
		var guard := _unit(2, guard_pos, 5)
		var state := _board([_unit(1, shooter_pos, 5), guard])
		var intents: Array[ActionIntent] = [_action(1, ActionType.THROW, guard_pos, 2)]
		match mode:
			"pre_stun":
				guard.stun_turns = 1
				intents.append(_action(2, ActionType.STAY))
			ActionType.THROW:
				intents.append(_action(2, ActionType.THROW, Vector2i(2, 1), 2))
			"blocked_move":
				intents.append(_action(2, ActionType.MOVE, Vector2i(2, -1)))
		var result := TurnResolver.new().resolve_turn(state, intents)
		var after_guard := result.state_after.get_unit_by_id(2)
		if (
			not _has_knockback(result, 2, guard_pos, expected_landing)
			or after_guard.pos != expected_landing
			or after_guard.stun_turns != 1
			or result.stun_next_turn_unit_ids != [2]
		):
			return false
		if mode == ActionType.THROW and result.thrown_bag_records.size() != 2:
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
	# 1. Stationary units (STAY, pre-STUN, THROW) hit from mixed directions stay on impact, stunned.
	for mode: String in [ActionType.STAY, "pre_stun", ActionType.THROW]:
		for second_thrower in [Vector2i(3, 2), Vector2i(2, 1)]:
			var target_unit := _unit(4, impact, 4)
			if mode == "pre_stun":
				target_unit.stun_turns = 1
			var state := _board([
				_unit(1, Vector2i(0, 2), 5), _unit(2, second_thrower, 5),
				_unit(3, Vector2i(1, 2), 5), target_unit,
			])
			var target_intent: ActionIntent = (
				_action(4, ActionType.THROW, Vector2i(2, 3), 2) if mode == ActionType.THROW
				else _action(4, ActionType.STAY)
			)
			var result := TurnResolver.new().resolve_turn(state, [
				_action(1, ActionType.THROW, impact, 2),
				_action(2, ActionType.THROW, impact, 2),
				_action(3, ActionType.THROW, impact, 2),
				target_intent,
			])
			var guard := result.state_after.get_unit_by_id(4)
			var expected_bags := 4 if mode == ActionType.THROW else 3
			var expected_coins := 2 if mode == ActionType.THROW else 4
			if result.thrown_bag_records.size() != expected_bags or result.knocked_back_unit_ids != [4]:
				return false
			if (
				not _has_knockback(result, 4, impact, impact) or guard.pos != impact
				or guard.stun_turns != 1 or guard.coins != expected_coins
				or not result.picked_bag_records.is_empty()
				or result.state_after.bags.size() != expected_bags
			):
				return false

	# 2. Moving unit hit by opposing bags still bounces back to prev_pos (direction does not cancel mover bounce).
	var origin := Vector2i(2, 3)
	var mover_state := _board([
		_unit(1, Vector2i(1, 2), 5), _unit(2, Vector2i(3, 2), 5), _unit(3, origin, 2),
	])
	var mover_res := TurnResolver.new().resolve_turn(mover_state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.THROW, impact, 2),
		_action(3, ActionType.MOVE, impact),
	])
	var mover_after := mover_res.state_after.get_unit_by_id(3)
	return (
		_has_knockback(mover_res, 3, impact, origin)
		and mover_after.pos == origin and mover_after.stun_turns == 1
	)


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


func _test_simultaneous_stationary_knockback_swap() -> bool:
	var left := Vector2i(2, 2)
	var right := Vector2i(3, 2)
	var u2 := _unit(2, left, 4)
	u2.stun_turns = 1
	var u4 := _unit(4, right, 4)
	var units: Array[UnitState] = [
		_unit(1, Vector2i(1, 2), 5), u2,
		_unit(3, Vector2i(4, 2), 5), u4,
	]
	var intents: Array[ActionIntent] = [
		_action(1, ActionType.THROW, left, 2), _action(2, ActionType.STAY),
		_action(3, ActionType.THROW, right, 2), _action(4, ActionType.THROW, Vector2i(3, 1), 2),
	]
	for _order in range(2):
		var res := TurnResolver.new().resolve_turn(_board(units), intents)
		var after2 := res.state_after.get_unit_by_id(2)
		var after4 := res.state_after.get_unit_by_id(4)
		if (
			not res.conflict2_defeated_unit_ids.is_empty()
			or not _has_knockback(res, 2, left, right)
			or not _has_knockback(res, 4, right, left)
			or not after2.alive or after2.pos != right or after2.stun_turns != 1
			or not after4.alive or after4.pos != left or after4.stun_turns != 1
		):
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
	var pushed := Vector2i(2, 2)
	var next_step := Vector2i(3, 2)
	var guard := _unit(2, impact, 1)
	guard.stun_turns = 1
	var state := _board([_unit(1, Vector2i(0, 2), 5), guard])
	var resolver := TurnResolver.new()

	# 1. Interior pre-stunned unit hit from west -> pushed east to (2,2) AND stun renewed to 1.
	var hit := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
	])
	var hit_guard := hit.state_after.get_unit_by_id(2)
	if not _has_knockback(hit, 2, impact, pushed):
		return false
	if hit_guard.pos != pushed or hit_guard.stun_turns != 1 or hit.stun_next_turn_unit_ids != [2]:
		return false

	# 2. Clear recovery turn -> cannot move yet, stun drops 1 -> 0.
	var move := _action(2, ActionType.MOVE, next_step)
	var clear_turn := resolver.resolve_turn(hit.state_after, [move])
	var recovering_guard := clear_turn.state_after.get_unit_by_id(2)
	if recovering_guard.pos != pushed or recovering_guard.stun_turns != 0:
		return false

	# 3. Recovered turn -> moves normally from (2,2) to (3,2).
	var recovered := resolver.resolve_turn(clear_turn.state_after, [move])
	if recovered.moved_unit_ids != [2] or recovered.state_after.get_unit_by_id(2).pos != next_step:
		return false

	# 4. Wall-edge pre-stunned unit stays clamped on wall and renews stun.
	var edge := Vector2i(6, 2)
	var edge_guard := _unit(2, edge, 1)
	edge_guard.stun_turns = 1
	var edge_hit := resolver.resolve_turn(_board([_unit(1, Vector2i(5, 2), 5), edge_guard]), [
		_action(1, ActionType.THROW, edge, 2), _action(2, ActionType.STAY),
	])
	var after_edge := edge_hit.state_after.get_unit_by_id(2)
	return (
		_has_knockback(edge_hit, 2, edge, edge)
		and after_edge.pos == edge and after_edge.stun_turns == 1
		and edge_hit.stun_next_turn_unit_ids == [2]
	)


func _test_consecutive_l_shaped_pinball_push() -> bool:
	var resolver := TurnResolver.new()
	var state := _board([
		_unit(1, Vector2i(0, 2), 5),
		_unit(2, Vector2i(1, 2), 1),
		_unit(3, Vector2i(2, 1), 5),
	])
	var bag_mid := BagState.new()
	bag_mid.id = 10
	bag_mid.pos = Vector2i(2, 2)
	bag_mid.coins = 2
	var bag_end := BagState.new()
	bag_end.id = 11
	bag_end.pos = Vector2i(2, 3)
	bag_end.coins = 3
	state.bags.assign([bag_mid, bag_end])

	# T1: u1 pushes u2 east (1,2) -> (2,2) stunned; u2 must NOT pick up bag_mid.
	var t1 := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, Vector2i(1, 2), 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
	])
	var u2_1 := t1.state_after.get_unit_by_id(2)
	if u2_1.pos != Vector2i(2, 2) or u2_1.stun_turns != 1 or u2_1.coins != 1:
		return false

	# T2: u3 pushes already-stunned u2 south (2,2) -> (2,3) with renewed stun; u2 must NOT pick up bag_end.
	var t2 := resolver.resolve_turn(t1.state_after, [
		_action(1, ActionType.STAY),
		_action(2, ActionType.STAY),
		_action(3, ActionType.THROW, Vector2i(2, 2), 2),
	])
	var u2_2 := t2.state_after.get_unit_by_id(2)
	if (
		not _has_knockback(t2, 2, Vector2i(2, 2), Vector2i(2, 3))
		or u2_2.pos != Vector2i(2, 3) or u2_2.stun_turns != 1 or u2_2.coins != 1
		or not t2.picked_bag_records.is_empty()
	):
		return false

	# T3: Clear recovery turn -> stun 1 -> 0, still no pickup.
	var t3 := resolver.resolve_turn(t2.state_after, [
		_action(1, ActionType.STAY), _action(2, ActionType.STAY), _action(3, ActionType.STAY),
	])
	var u2_3 := t3.state_after.get_unit_by_id(2)
	if u2_3.stun_turns != 0 or u2_3.coins != 1:
		return false

	# T4: Awake turn -> u2 finally picks up bag_end ($3 -> total $4).
	var t4 := resolver.resolve_turn(t3.state_after, [
		_action(1, ActionType.STAY), _action(2, ActionType.STAY), _action(3, ActionType.STAY),
	])
	var u2_4 := t4.state_after.get_unit_by_id(2)
	return u2_4.coins == 4 and t4.state_after.get_bag_by_id(11) == null and t4.state_after.get_bag_by_id(10) != null


func _test_thrower_pushed_while_own_bag_hits() -> bool:
	var state := _board([
		_unit(1, Vector2i(0, 1), 5),
		_unit(2, Vector2i(1, 1), 5),
		_unit(3, Vector2i(1, 3), 1),
	])
	var res := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, Vector2i(1, 1), 2),
		_action(2, ActionType.THROW, Vector2i(1, 3), 2),
		_action(3, ActionType.STAY),
	])
	var u2 := res.state_after.get_unit_by_id(2)
	var u3 := res.state_after.get_unit_by_id(3)
	return (
		res.thrown_bag_records.size() == 2
		and _has_knockback(res, 2, Vector2i(1, 1), Vector2i(2, 1))
		and _has_knockback(res, 3, Vector2i(1, 3), Vector2i(1, 4))
		and u2.alive and u2.pos == Vector2i(2, 1) and u2.coins == 3 and u2.stun_turns == 1
		and u3.alive and u3.pos == Vector2i(1, 4) and u3.coins == 1 and u3.stun_turns == 1
	)


func _test_mutual_throw_recoil() -> bool:
	var resolver := TurnResolver.new()
	# 1. Interior face-to-face throws push both throwers apart.
	var interior := _board([_unit(1, Vector2i(2, 2), 4), _unit(2, Vector2i(3, 2), 4)])
	var r1 := resolver.resolve_turn(interior, [
		_action(1, ActionType.THROW, Vector2i(3, 2), 2),
		_action(2, ActionType.THROW, Vector2i(2, 2), 2),
	])
	var a1 := r1.state_after.get_unit_by_id(1)
	var b1 := r1.state_after.get_unit_by_id(2)
	if not (
		_has_knockback(r1, 1, Vector2i(2, 2), Vector2i(1, 2))
		and _has_knockback(r1, 2, Vector2i(3, 2), Vector2i(4, 2))
		and a1.pos == Vector2i(1, 2) and a1.coins == 2 and a1.stun_turns == 1
		and b1.pos == Vector2i(4, 2) and b1.coins == 2 and b1.stun_turns == 1
		and r1.state_after.bags.size() == 2
	):
		return false

	# 2. Wall-edge mutual throw: edge unit clamps on (0,2), interior unit recoils to (2,2).
	var edge_board := _board([_unit(1, Vector2i(0, 2), 4), _unit(2, Vector2i(1, 2), 4)])
	var r2 := resolver.resolve_turn(edge_board, [
		_action(1, ActionType.THROW, Vector2i(1, 2), 2),
		_action(2, ActionType.THROW, Vector2i(0, 2), 2),
	])
	var a2 := r2.state_after.get_unit_by_id(1)
	var b2 := r2.state_after.get_unit_by_id(2)
	return (
		_has_knockback(r2, 1, Vector2i(0, 2), Vector2i(0, 2))
		and _has_knockback(r2, 2, Vector2i(1, 2), Vector2i(2, 2))
		and a2.pos == Vector2i(0, 2) and a2.coins == 2 and a2.stun_turns == 1
		and b2.pos == Vector2i(2, 2) and b2.coins == 2 and b2.stun_turns == 1
		and r2.picked_bag_records.is_empty()
	)


func _test_conflict1_survivor_knockback_coupling() -> bool:
	var resolver := TurnResolver.new()
	var impact := Vector2i(2, 2)

	# Case A: Mover u2 ($2, (2,3)->(2,2)) kills pre-stunned u3 ($1S at (2,2)) in Conflict 1,
	# then bag from (1,2) hits (2,2) -> surviving mover bounces back to (2,3), NOT pushed east to (3,2);
	# u3's $1 drop stays at (2,2).
	var stunned_foe := _unit(3, impact, 1)
	stunned_foe.stun_turns = 1
	var state_a := _board([_unit(1, Vector2i(1, 2), 5), _unit(2, Vector2i(2, 3), 2), stunned_foe])
	var res_a := resolver.resolve_turn(state_a, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.MOVE, impact),
		_action(3, ActionType.STAY),
	])
	var mover_a := res_a.state_after.get_unit_by_id(2)
	if not (
		res_a.conflict1_defeated_unit_ids == [3]
		and _has_knockback(res_a, 2, impact, Vector2i(2, 3))
		and mover_a.alive and mover_a.pos == Vector2i(2, 3) and mover_a.stun_turns == 1 and mover_a.coins == 2
		and res_a.dropped_bag_records.size() == 1 and res_a.dropped_bag_records[0]["pos"] == impact
		and res_a.picked_bag_records.is_empty()
	):
		return false

	# Case B: Thrower u2 ($4->2 at (2,2) throwing to (2,0)) beats mover u3 ($3, (2,3)->(2,2)) in Conflict 1,
	# then bag from (1,2) hits (2,2) -> surviving thrower pushes east to (3,2) stunned;
	# u3's $3 drop stays at (2,2) and u2's own $2 bag lands at (2,0).
	var state_b := _board([_unit(1, Vector2i(1, 2), 5), _unit(2, impact, 4), _unit(3, Vector2i(2, 3), 3)])
	var res_b := resolver.resolve_turn(state_b, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.THROW, Vector2i(2, 0), 2),
		_action(3, ActionType.MOVE, impact),
	])
	var thrower_b := res_b.state_after.get_unit_by_id(2)
	return (
		res_b.conflict1_defeated_unit_ids == [3]
		and _has_knockback(res_b, 2, impact, Vector2i(3, 2))
		and thrower_b.alive and thrower_b.pos == Vector2i(3, 2) and thrower_b.stun_turns == 1 and thrower_b.coins == 2
		and res_b.thrown_bag_records.size() == 2
		and res_b.dropped_bag_records.size() == 1 and res_b.dropped_bag_records[0]["pos"] == impact
		and res_b.picked_bag_records.is_empty()
	)


func _test_wall_clamped_vs_pushed_into_corner_conflict2() -> bool:
	var corner := Vector2i(6, 6)
	var pre_stun := _unit(3, Vector2i(6, 5), 3)
	pre_stun.stun_turns = 1
	var state := _board([
		_unit(1, Vector2i(5, 6), 5),
		_unit(2, corner, 1),
		pre_stun,
		_unit(4, Vector2i(6, 4), 5),
	])
	var res := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, corner, 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
		_action(4, ActionType.THROW, Vector2i(6, 5), 2),
	])
	var u2 := res.state_after.get_unit_by_id(2)
	var u3 := res.state_after.get_unit_by_id(3)
	return (
		_has_knockback(res, 2, corner, corner)
		and _has_knockback(res, 3, Vector2i(6, 5), corner)
		and res.conflict2_survivor_unit_ids == [2]
		and res.conflict2_defeated_unit_ids == [3]
		and u2.alive and u2.pos == corner and u2.coins == 1 and u2.stun_turns == 1
		and not u3.alive and u3.stun_turns == 0
		and res.picked_bag_records.is_empty()
	)


func _test_pushed_stunned_and_thrower_conflict2_outcomes() -> bool:
	var resolver := TurnResolver.new()
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)

	# 1. Pushed pre-stunned ($0S) vs awake STAY occupant ($5) -> awake occupant wins and picks up nothing (drop is $0).
	var p1 := _unit(2, impact, 0)
	p1.stun_turns = 1
	var r1 := resolver.resolve_turn(_board([_unit(1, Vector2i(0, 2), 4), p1, _unit(3, landing, 5)]), [
		_action(1, ActionType.THROW, impact, 2), _action(2, ActionType.STAY), _action(3, ActionType.STAY),
	])
	if r1.conflict2_survivor_unit_ids != [3] or r1.conflict2_defeated_unit_ids != [2]:
		return false

	# 2. Pushed thrower ($4->2) vs pre-stunned occupant ($5S) -> poorer thrower wins, stays stunned, does not pick $5 drop.
	var s2 := _unit(3, landing, 5)
	s2.stun_turns = 1
	var r2 := resolver.resolve_turn(_board([_unit(1, Vector2i(0, 2), 4), _unit(2, impact, 4), s2]), [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.THROW, Vector2i(1, 1), 2),
		_action(3, ActionType.STAY),
	])
	var u2_2 := r2.state_after.get_unit_by_id(2)
	if not (
		r2.conflict2_survivor_unit_ids == [2] and r2.conflict2_defeated_unit_ids == [3]
		and u2_2.alive and u2_2.pos == landing and u2_2.coins == 2 and u2_2.stun_turns == 1
		and r2.stun_next_turn_unit_ids == [2] and r2.picked_bag_records.is_empty()
	):
		return false

	# 3. Pushed pre-stunned ($5S) vs poorer pre-stunned occupant ($1S) -> occupant wins and recovers stun (1->0), no pickup.
	var p3 := _unit(2, impact, 5)
	p3.stun_turns = 1
	var s3 := _unit(3, landing, 1)
	s3.stun_turns = 1
	var r3 := resolver.resolve_turn(_board([_unit(1, Vector2i(0, 2), 4), p3, s3]), [
		_action(1, ActionType.THROW, impact, 2), _action(2, ActionType.STAY), _action(3, ActionType.STAY),
	])
	var u3_3 := r3.state_after.get_unit_by_id(3)
	return (
		r3.conflict2_survivor_unit_ids == [3] and r3.conflict2_defeated_unit_ids == [2]
		and u3_3.alive and u3_3.pos == landing and u3_3.coins == 1 and u3_3.stun_turns == 0
		and r3.stun_next_turn_unit_ids.is_empty() and r3.picked_bag_records.is_empty()
	)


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
