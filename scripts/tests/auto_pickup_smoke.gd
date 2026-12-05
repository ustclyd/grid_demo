
extends SceneTree


func _init() -> void:
	var cases := {
		"moving and waiting collect every bag for any unit": _test_moving_and_waiting_collect_all,
		"first conflict uses pre-pickup coins and winner takes the drop": _test_first_conflict_before_pickup,
		"knocked-back mover collects neither origin nor target": _test_knocked_back_mover,
		"pushed stayer collects neither impact nor landing": _test_pushed_stayer,
		"stunned unit collects only after the recovery turn": _test_stun_recovery,
		"un-hit thrower collects own cell bag while hit wall stayer does not": _test_throw_and_wall_hit,
		"un-hit thrower collects conflict-one death drop immediately": _test_thrower_collects_death_drop,
		"un-hit thrower opens exact vault after collecting loose coins": _test_thrower_opens_exact_vault,
		"hit thrower recoils (interior and wall edge) without collecting coins or opening vault": _test_hit_thrower_blocked,
		"pushed pre-stunned unit collects neither landing bag nor landing vault": _test_pushed_stunned_unit_blocked_on_landing,
		"wall-clamped stayer hit on vault neither collects bag nor opens vault": _test_wall_hit_on_vault_blocked,
		"second conflict finishes before the survivor takes the loot": _test_second_conflict_before_pickup,
		"implicit wait and a rejected move can collect": _test_wait_fallbacks,
	}
	var failures := 0
	for label in cases:
		var test_case: Callable = cases[label]
		if not test_case.call():
			push_error("auto_pickup_smoke: %s" % label)
			failures += 1
	if failures == 0:
		print("auto_pickup_smoke: PASS (%d cases)" % cases.size())
		quit(0)
	else:
		print("auto_pickup_smoke: FAIL (%d of %d cases)" % [failures, cases.size()])
		quit(1)


func _test_moving_and_waiting_collect_all() -> bool:
	var stay_cell := Vector2i(1, 1)
	var move_cell := Vector2i(4, 3)
	var state := _board(
		[_unit(1, stay_cell, 2), _unit(7, Vector2i(4, 4), 3)],
		[_bag(1, stay_cell, 2), _bag(2, stay_cell, 4), _bag(3, move_cell, 5), _bag(4, Vector2i.ZERO, 1)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.STAY), _action(7, ActionType.MOVE, move_cell),
	])
	return (
		turn.state_after.get_unit_by_id(1).coins == 8 and turn.state_after.get_unit_by_id(7).coins == 8
		and _picked_ids(turn, 1) == [1, 2] and _picked_ids(turn, 7) == [3]
		and turn.state_after.bags.size() == 1 and turn.state_after.bags[0].id == 4
		and state.bags.size() == 4 and state.get_unit_by_id(1).coins == 2
		and state.get_unit_by_id(7).pos == Vector2i(4, 4)
	)


func _test_first_conflict_before_pickup() -> bool:
	var target := Vector2i(2, 2)
	var state := _board(
		[_unit(1, Vector2i(1, 2), 1), _unit(2, Vector2i(3, 2), 3)],
		[_bag(1, target, 5)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.MOVE, target), _action(2, ActionType.MOVE, target),
	])
	var winner := turn.state_after.get_unit_by_id(1)
	return (
		turn.conflict1_defeated_unit_ids == [2] and winner.alive and winner.coins == 9
		and _picked_ids(turn, 1) == [1, 2] and _picked_ids(turn, 2).is_empty()
		and turn.dropped_bag_records.size() == 1 and turn.state_after.bags.is_empty()
	)


func _test_knocked_back_mover() -> bool:
	var origin := Vector2i(1, 2)
	var target := Vector2i(2, 2)
	var state := _board(
		[_unit(2, origin, 3), _unit(3, Vector2i(2, 1), 5)],
		[_bag(1, origin, 2), _bag(2, target, 4)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(2, ActionType.MOVE, target), _action(3, ActionType.THROW, target, 2),
	])
	var mover := turn.state_after.get_unit_by_id(2)
	return (
		turn.knocked_back_unit_ids == [2] and mover.pos == origin and mover.stun_turns == 1
		and mover.coins == 3 and turn.picked_bag_records.is_empty()
		and turn.state_after.bags.size() == 3
	)


func _test_pushed_stayer() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var state := _board(
		[_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 1)],
		[_bag(1, impact, 3), _bag(2, landing, 5)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2), _action(2, ActionType.STAY),
	])
	var guard := turn.state_after.get_unit_by_id(2)
	return (
		guard.pos == landing and guard.coins == 1 and guard.stun_turns == 1
		and turn.picked_bag_records.is_empty() and turn.state_after.bags.size() == 3
	)


func _test_stun_recovery() -> bool:
	var origin := Vector2i(2, 2)
	var state := _board([_unit(2, origin, 1)], [_bag(1, origin, 4)])
	state.get_unit_by_id(2).stun_turns = 1
	var resolver := TurnResolver.new()
	var first := resolver.resolve_turn(state, [_action(2, ActionType.STAY)])
	var recovering := first.state_after.get_unit_by_id(2)
	if recovering.stun_turns != 0 or recovering.coins != 1 or not first.picked_bag_records.is_empty():
		return false
	if first.state_after.get_bag_by_id(1) == null:
		return false
	var second := resolver.resolve_turn(first.state_after, [_action(2, ActionType.STAY)])
	return _picked_ids(second, 2) == [1] and second.state_after.get_unit_by_id(2).coins == 5


func _test_throw_and_wall_hit() -> bool:
	var source := Vector2i(5, 2)
	var edge := Vector2i(6, 2)
	var state := _board([_unit(1, source, 5), _unit(2, edge, 1)], [_bag(1, source, 4)])
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, edge, 2), _action(2, ActionType.STAY),
	])
	var thrower := turn.state_after.get_unit_by_id(1)
	var guard := turn.state_after.get_unit_by_id(2)
	# Thrower (un-hit) deducts 2 (5->3) and collects $4 at source (->7).
	# Wall-edge stayer is hit & stunned, so it does NOT swallow the thrown $2 bag at edge.
	return (
		thrower.coins == 7 and _picked_ids(turn, 1) == [1]
		and guard.pos == edge and guard.coins == 1 and guard.stun_turns == 1
		and _picked_ids(turn, 2).is_empty()
		and turn.state_after.bags.size() == 1
		and turn.state_after.bags[0].pos == edge and turn.state_after.bags[0].coins == 2
	)


func _test_thrower_collects_death_drop() -> bool:
	var origin := Vector2i(1, 2)
	var state := _board([_unit(1, origin, 2), _unit(2, Vector2i(2, 2), 2)], [])
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, Vector2i(0, 2), 1),
		_action(2, ActionType.MOVE, origin),
	])
	var thrower := turn.state_after.get_unit_by_id(1)
	var attacker := turn.state_after.get_unit_by_id(2)
	# Thrower trims 2->1, beats attacker($2) on origin, and immediately collects attacker's $2 drop (->3).
	return (
		thrower.alive and not attacker.alive
		and thrower.coins == 3 and _picked_ids(turn, 1).size() == 1
		and turn.state_after.bags.size() == 1 and turn.state_after.bags[0].pos == Vector2i(0, 2)
	)


func _test_thrower_opens_exact_vault() -> bool:
	var origin := Vector2i(1, 2)
	var loose := _bag(1, origin, 1)
	var vault := _vault(2, origin, 3, 4)
	var state := _board([_unit(1, origin, 4)], [vault, loose])
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, Vector2i(2, 2), 2),
	])
	var thrower := turn.state_after.get_unit_by_id(1)
	# Throw deducts 4->2, Step 8 collects loose $1 (->3), then opens exact vault (库3->+4 -> 7).
	return (
		thrower.coins == 7 and _picked_ids(turn, 1) == [1, 2]
		and turn.state_after.bags.size() == 1 and turn.state_after.bags[0].pos == Vector2i(2, 2)
	)


func _test_hit_thrower_blocked() -> bool:
	var resolver := TurnResolver.new()
	# 1. Interior mutual throw: u1 pushed (1,2)->(0,2), u2 pushed (2,2)->(3,2); neither collects impact or landing bags/vaults.
	var a := Vector2i(1, 2)
	var b := Vector2i(2, 2)
	var state := _board(
		[_unit(1, a, 4), _unit(2, b, 4)],
		[_bag(1, a, 3), _vault(2, Vector2i(0, 2), 2, 5), _bag(3, Vector2i(3, 2), 1)],
	)
	var turn := resolver.resolve_turn(state, [
		_action(1, ActionType.THROW, b, 2),
		_action(2, ActionType.THROW, a, 2),
	])
	var u1 := turn.state_after.get_unit_by_id(1)
	var u2 := turn.state_after.get_unit_by_id(2)
	if not (
		u1.pos == Vector2i(0, 2) and u1.coins == 2 and u1.stun_turns == 1
		and u2.pos == Vector2i(3, 2) and u2.coins == 2 and u2.stun_turns == 1
		and turn.picked_bag_records.is_empty()
		and turn.state_after.bags.size() == 5
	):
		return false

	# 2. Wall-edge hit thrower stays on (0,2) over loose $1 + exact vault 库3->+5, yet still collects neither.
	var edge := Vector2i(0, 2)
	var edge_state := _board(
		[_unit(1, edge, 4), _unit(2, Vector2i(1, 2), 4)],
		[_bag(1, edge, 1), _vault(2, edge, 3, 5)],
	)
	var edge_turn := resolver.resolve_turn(edge_state, [
		_action(1, ActionType.THROW, Vector2i(0, 1), 2),
		_action(2, ActionType.THROW, edge, 2),
	])
	var e1 := edge_turn.state_after.get_unit_by_id(1)
	return (
		e1.pos == edge and e1.coins == 2 and e1.stun_turns == 1
		and edge_turn.picked_bag_records.is_empty()
		and edge_turn.state_after.bags.size() == 4
	)


func _test_pushed_stunned_unit_blocked_on_landing() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var stunned := _unit(2, impact, 1)
	stunned.stun_turns = 1
	var state := _board(
		[_unit(1, Vector2i(0, 2), 4), stunned],
		[_bag(1, landing, 1), _vault(2, landing, 1, 4)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2),
		_action(2, ActionType.STAY),
	])
	var u2 := turn.state_after.get_unit_by_id(2)
	return (
		u2.pos == landing and u2.coins == 1 and u2.stun_turns == 1
		and turn.picked_bag_records.is_empty()
		and turn.state_after.bags.size() == 3
	)


func _test_wall_hit_on_vault_blocked() -> bool:
	var edge := Vector2i(6, 2)
	var vault := _vault(1, edge, 3, 5)
	var state := _board([_unit(1, Vector2i(5, 2), 4), _unit(2, edge, 1)], [vault])
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, edge, 2),
		_action(2, ActionType.STAY),
	])
	var guard := turn.state_after.get_unit_by_id(2)
	# Even though 1 + thrown 2 == 3 == vault.required_coins, hit guard collects nothing and leaves vault closed.
	return (
		guard.pos == edge and guard.coins == 1 and guard.stun_turns == 1
		and turn.picked_bag_records.is_empty()
		and turn.state_after.bags.size() == 2
	)


func _test_second_conflict_before_pickup() -> bool:
	var impact := Vector2i(1, 2)
	var landing := Vector2i(2, 2)
	var state := _board(
		[_unit(1, Vector2i(0, 2), 5), _unit(2, impact, 4), _unit(3, landing, 1)],
		[_bag(1, landing, 5)],
	)
	var turn := TurnResolver.new().resolve_turn(state, [
		_action(1, ActionType.THROW, impact, 2), _action(2, ActionType.STAY), _action(3, ActionType.STAY),
	])
	var winner := turn.state_after.get_unit_by_id(3)
	return (
		turn.conflict2_defeated_unit_ids == [2] and winner.alive and winner.coins == 10
		and _picked_ids(turn, 2).is_empty() and _picked_ids(turn, 3) == [1, 3]
		and turn.state_after.bags.size() == 1 and turn.state_after.bags[0].pos == impact
	)


func _test_wait_fallbacks() -> bool:
	var origin := Vector2i.ZERO
	var state := _board([_unit(1, origin, 1), _unit(2, Vector2i(3, 3), 2)], [
		_bag(1, origin, 3), _bag(2, Vector2i(3, 3), 4),
	])
	var turn := TurnResolver.new().resolve_turn(state, [_action(1, ActionType.MOVE, Vector2i(-1, 0))])
	return (
		turn.moved_unit_ids.is_empty() and _picked_ids(turn, 1) == [1] and _picked_ids(turn, 2) == [2]
		and turn.state_after.get_unit_by_id(1).coins == 4 and turn.state_after.get_unit_by_id(2).coins == 6
	)


func _board(units: Array[UnitState], bags: Array[BagState]) -> GameState:
	var state := GameState.new()
	state.units.assign(units)
	state.bags.assign(bags)
	return state


func _unit(id: int, pos: Vector2i, coins: int) -> UnitState:
	var unit := UnitState.new()
	unit.id = id
	unit.pos = pos
	unit.coins = coins
	unit.entry_coins = coins
	return unit


func _bag(id: int, pos: Vector2i, coins: int) -> BagState:
	var bag := BagState.new()
	bag.id = id
	bag.pos = pos
	bag.coins = coins
	return bag


func _vault(id: int, pos: Vector2i, required_coins: int, coins: int) -> BagState:
	var bag := _bag(id, pos, coins)
	bag.required_coins = required_coins
	return bag


func _action(id: int, type: String, target := Vector2i.ZERO, amount := 0) -> ActionIntent:
	var intent := ActionIntent.new()
	intent.actor_id = id
	intent.type = type
	intent.target_pos = target
	intent.throw_amount = amount
	return intent


func _picked_ids(result: TurnResult, unit_id: int) -> Array[int]:
	var ids: Array[int] = []
	for record in result.picked_bag_records:
		if record["unit_id"] == unit_id:
			ids.append(record["bag_id"])
	return ids
