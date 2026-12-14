extends SceneTree

const Audit = preload("res://scripts/tests/puzzle_state_audit.gd")
const BASE_SCENE: PackedScene = preload("res://scenes/PuzzleLevel.tscn")


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var sync_cases := {
		"exhaustive step-8 eligibility truth table (3 actions x stun x hit)": _test_step8_truth_table,
		"conflict-2 immediate knockback stun matrix (awake STAY/MOVE/THROW vs stunned)": _test_conflict2_immediate_stun_matrix,
		"global coin conservation and safety invariants across 240 fuzz turns": _test_coin_conservation_fuzz,
		"unit-array and intent-array order invariance": _test_order_invariance,
		"deep immutability and TurnResult snapshot isolation": _test_immutability_and_isolation,
		"multi-bag loose+drop before vault ordering across all action types": _test_multi_bag_ordering,
		"boundary and degenerate input hardening": _test_boundary_and_degenerate_inputs,
		"multi-turn stun lifecycle and stun renewal block pickup": _test_stun_lifecycle_and_renewal,
		"enemy policy encapsulation and boundary contracts": _test_enemy_policy_contracts,
		"session fork and step-by-step undo state-key equivalence": _test_session_fork_and_undo_equivalence,
	}
	var failures := 0
	for label in sync_cases:
		var test_case: Callable = sync_cases[label]
		if not test_case.call():
			push_error("turn_resolver_robustness_smoke: " + label)
			failures += 1

	if not await _test_kept_and_archived_scenes_integrity():
		push_error("turn_resolver_robustness_smoke: kept/archived scenes or main_scene integrity failed")
		failures += 1
	if not await _test_overlapping_stunned_unit_and_bag_ui():
		push_error("turn_resolver_robustness_smoke: overlapping stunned unit + bag UI draw/input failed")
		failures += 1

	var total := sync_cases.size() + 2
	if failures == 0:
		print("turn_resolver_robustness_smoke: PASS (%d cases, 240 fuzz turns, Step-8 & Conflict-2 matrices, scene & UI integrity)" % total)
	else:
		print("turn_resolver_robustness_smoke: FAIL (%d of %d cases)" % [failures, total])
	quit(0 if failures == 0 else 1)


func _test_step8_truth_table() -> bool:
	var resolver := TurnResolver.new()
	# Exhaustively test all 12 combinations: (MOVE, STAY, THROW) x (start_stunned) x (hit_in_step5),
	# checking BOTH wall-clamped same-tile hits and interior push hits (bags on impact + landing cells).
	for action_type: String in [ActionType.MOVE, ActionType.STAY, ActionType.THROW]:
		for start_stunned: bool in [false, true]:
			for hit_in_step5: bool in [false, true]:
				var placements: Array = [true, false] if hit_in_step5 and (start_stunned or action_type != ActionType.MOVE) else [false]
				for clamp_to_edge in placements:
					var board := GameState.new()
					board.board_size = Vector2i(5, 3)

					var start_pos := Vector2i(4, 1) if clamp_to_edge else Vector2i(1, 1)
					var post_move_pos := Vector2i(2, 1) if (action_type == ActionType.MOVE and not start_stunned) else start_pos
					var subject := _unit(1, start_pos, 4)
					subject.stun_turns = 1 if start_stunned else 0

					var units: Array[UnitState] = [subject]
					var intents: Array[ActionIntent] = []
					match action_type:
						ActionType.MOVE:
							intents.append(_action(1, ActionType.MOVE, Vector2i(2, 1)))
						ActionType.STAY:
							intents.append(_action(1, ActionType.STAY))
						ActionType.THROW:
							intents.append(_action(1, ActionType.THROW, Vector2i(start_pos.x, 0), 2))

					if hit_in_step5:
						var shooter_pos := Vector2i(post_move_pos.x - 1, post_move_pos.y)
						if shooter_pos == start_pos:
							shooter_pos = Vector2i(post_move_pos.x, post_move_pos.y + 1)
						units.append(_unit(2, shooter_pos, 5))
						intents.append(_action(2, ActionType.THROW, post_move_pos, 2))

					var coins_before_pickup := 2 if (action_type == ActionType.THROW and not start_stunned) else 4
					var bags: Array[BagState] = [
						_vault(11, post_move_pos, coins_before_pickup + 1, 5),
						_bag(10, post_move_pos, 1),
					]
					var expected_landing := post_move_pos
					if hit_in_step5:
						if action_type == ActionType.MOVE and not start_stunned:
							expected_landing = start_pos
						elif not clamp_to_edge:
							expected_landing = Vector2i(post_move_pos.x + 1, post_move_pos.y)
							bags.append(_bag(12, expected_landing, 1))
							bags.append(_vault(13, expected_landing, coins_before_pickup, 4))
					board.units.assign(units)
					board.bags.assign(bags)

					var res := resolver.resolve_turn(board, intents)
					var after := res.state_after.get_unit_by_id(1)
					var expected_collect: bool = (not start_stunned) and (not hit_in_step5)
					var subject_picks := _picked_ids(res, 1)
					if after.pos != expected_landing:
						return false
					if expected_collect:
						if subject_picks != [10, 11] or after.coins != coins_before_pickup + 6:
							return false
						if _has_bag_id(res.state_after, 10) or _has_bag_id(res.state_after, 11):
							return false
					else:
						if not subject_picks.is_empty() or after.coins != coins_before_pickup:
							return false
						if not _has_bag_id(res.state_after, 10) or not _has_bag_id(res.state_after, 11):
							return false
						if expected_landing != post_move_pos and expected_landing != start_pos:
							if not _has_bag_id(res.state_after, 12) or not _has_bag_id(res.state_after, 13):
								return false
	return true


func _test_conflict2_immediate_stun_matrix() -> bool:
	var resolver := TurnResolver.new()
	# 1. Knocked-back $0 unit landing on an un-hit awake $5 occupant (STAY, MOVE, or THROW)
	# MUST lose Conflict 2 because knockback stuns immediately in Step 5!
	for occ_action: String in [ActionType.STAY, ActionType.MOVE, ActionType.THROW]:
		var board := GameState.new()
		board.board_size = Vector2i(5, 3)
		var shooter := _unit(1, Vector2i(0, 1), 4)
		var knocked := _unit(2, Vector2i(1, 1), 0)
		var occ_start := Vector2i(3, 1) if occ_action == ActionType.MOVE else Vector2i(2, 1)
		var occupant := _unit(3, occ_start, 5)
		board.units.assign([shooter, knocked, occupant])
		var occ_intent: ActionIntent
		match occ_action:
			ActionType.STAY:
				occ_intent = _action(3, ActionType.STAY)
			ActionType.MOVE:
				occ_intent = _action(3, ActionType.MOVE, Vector2i(2, 1))
			ActionType.THROW:
				occ_intent = _action(3, ActionType.THROW, Vector2i(2, 0), 2)
		var res := resolver.resolve_turn(board, [
			_action(1, ActionType.THROW, Vector2i(1, 1), 2),
			_action(2, ActionType.STAY),
			occ_intent,
		])
		var occ_after := res.state_after.get_unit_by_id(3)
		var kb_after := res.state_after.get_unit_by_id(2)
		if (
			res.conflict2_survivor_unit_ids != [3]
			or res.conflict2_defeated_unit_ids != [2]
			or not occ_after.alive or kb_after.alive
			or kb_after.stun_turns != 0 or not res.stun_next_turn_unit_ids.is_empty()
		):
			return false

	# 2. Two knocked-back units ($0 vs $2) colliding on an empty cell: both are immediately stunned,
	# so $0 wins on coins, stays stunned (stun_turns=1), and does NOT pick up the $2 death drop.
	var clash := GameState.new()
	clash.board_size = Vector2i(5, 3)
	clash.units.assign([
		_unit(1, Vector2i(0, 1), 4), _unit(2, Vector2i(1, 1), 0),
		_unit(3, Vector2i(4, 1), 4), _unit(4, Vector2i(3, 1), 2),
	])
	var clash_res := resolver.resolve_turn(clash, [
		_action(1, ActionType.THROW, Vector2i(1, 1), 2), _action(2, ActionType.STAY),
		_action(3, ActionType.THROW, Vector2i(3, 1), 2), _action(4, ActionType.STAY),
	])
	var u2 := clash_res.state_after.get_unit_by_id(2)
	var u4 := clash_res.state_after.get_unit_by_id(4)
	return (
		clash_res.conflict2_survivor_unit_ids == [2]
		and clash_res.conflict2_defeated_unit_ids == [4]
		and u2.alive and u2.pos == Vector2i(2, 1) and u2.coins == 0 and u2.stun_turns == 1
		and not u4.alive and u4.stun_turns == 0
		and clash_res.stun_next_turn_unit_ids == [2]
		and clash_res.picked_bag_records.is_empty()
	)


func _test_coin_conservation_fuzz() -> bool:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261202
	var resolver := TurnResolver.new()
	var total_turns_checked := 0

	for trial in 30:
		var board := GameState.new()
		var w := rng.randi_range(3, 5)
		var h := rng.randi_range(3, 4)
		board.board_size = Vector2i(w, h)

		var used_cells := {}
		var unit_count := rng.randi_range(2, 5)
		var units: Array[UnitState] = []
		for i in unit_count:
			var pos := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
			while used_cells.has(pos):
				pos = Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
			used_cells[pos] = true
			var u := _unit(i + 1, pos, rng.randi_range(0, 6))
			u.stun_turns = 1 if rng.randf() < 0.2 else 0
			units.append(u)
		board.units.assign(units)

		var bags: Array[BagState] = []
		var next_bag_id := 1
		var bag_count := rng.randi_range(1, 5)
		for b in bag_count:
			var pos := Vector2i(rng.randi_range(0, w - 1), rng.randi_range(0, h - 1))
			if rng.randf() < 0.45:
				bags.append(_vault(next_bag_id, pos, rng.randi_range(0, 4), rng.randi_range(1, 3)))
			else:
				bags.append(_bag(next_bag_id, pos, rng.randi_range(1, 3)))
			next_bag_id += 1
		board.bags.assign(bags)

		var initial_total := _total_coins(board)
		var current := board
		for _step in 8:
			var intents: Array[ActionIntent] = []
			for u in current.units:
				if not u.alive:
					continue
				var options := PuzzleActions.list_intents(current, u.id)
				if options.is_empty():
					return false
				intents.append(options[rng.randi_range(0, options.size() - 1)])

			var res := resolver.resolve_turn(current, intents)
			var after := res.state_after
			total_turns_checked += 1

			# 1. Strict global coin conservation.
			if _total_coins(after) != initial_total:
				return false
			# 2. No negative coins, no out-of-bounds living units, no duplicate cells among alive units, dead units reset stun & coins.
			var occupied := {}
			for u in after.units:
				if u.coins < 0 or u.stun_turns < 0:
					return false
				if not u.alive:
					if u.coins != 0 or u.stun_turns != 0:
						return false
					continue
				if not Rect2i(Vector2i.ZERO, after.board_size).has_point(u.pos):
					return false
				if occupied.has(u.pos):
					return false
				occupied[u.pos] = u.id
			# 3. Knockback destination & stun invariants.
			var dirs_by_target: Dictionary[Vector2i, Vector2i] = {}
			for tr in res.thrown_bag_records:
				var t_pos: Vector2i = tr["to"]
				var delta: Vector2i = t_pos - tr["from"]
				var dir := Vector2i(signi(delta.x), signi(delta.y))
				if dirs_by_target.get(t_pos, dir) != dir:
					dirs_by_target[t_pos] = Vector2i.ZERO
				else:
					dirs_by_target[t_pos] = dir
			for kb in res.knocked_back_records:
				var uid: int = kb["unit_id"]
				var kb_from: Vector2i = kb["from"]
				var kb_to: Vector2i = kb["to"]
				var before_u := current.get_unit_by_id(uid)
				var after_u := after.get_unit_by_id(uid)
				var expected_to: Vector2i
				if res.moved_unit_ids.has(uid):
					expected_to = before_u.pos
				else:
					var d: Vector2i = dirs_by_target.get(kb_from, Vector2i.ZERO)
					var candidate := kb_from + d
					expected_to = candidate if (d != Vector2i.ZERO and Rect2i(Vector2i.ZERO, after.board_size).has_point(candidate)) else kb_from
				if kb_to != expected_to:
					return false
				if after_u.alive:
					if after_u.pos != expected_to or after_u.stun_turns != 1 or not res.stun_next_turn_unit_ids.has(uid):
						return false
				elif res.stun_next_turn_unit_ids.has(uid):
					return false
			# 4. No zero-coin bags and no dead/stunned-start/knocked-back collector records.
			for bag in after.bags:
				if bag.coins <= 0:
					return false
			for rec in res.picked_bag_records:
				var collector_id: int = rec["unit_id"]
				var before_unit := current.get_unit_by_id(collector_id)
				var after_unit := after.get_unit_by_id(collector_id)
				if before_unit == null or before_unit.stun_turns > 0:
					return false
				if after_unit == null or not after_unit.alive:
					return false
				if res.knocked_back_unit_ids.has(collector_id):
					return false
			# 5. Periodic permutation invariance check under live random states.
			if total_turns_checked % 10 == 0:
				var rev_board := current.duplicate_state()
				rev_board.units.reverse()
				var rev_intents: Array[ActionIntent] = []
				for idx in range(intents.size() - 1, -1, -1):
					rev_intents.append(intents[idx].duplicate_state())
				var rev_res := resolver.resolve_turn(rev_board, rev_intents)
				if _canonical_key(rev_res.state_after) != _canonical_key(after):
					return false
			current = after

	return total_turns_checked == 240


func _test_order_invariance() -> bool:
	var resolver := TurnResolver.new()
	# Scenario combines: throw-trim Conflict 1, simultaneous knockback Conflict 2, death drop, and Step-8 pickup.
	var base_units := [
		_unit(1, Vector2i(0, 1), 4),  # THROW -> (1,1) hits u2, also stands on loose $2 at (0,1)
		_unit(2, Vector2i(1, 1), 1),  # STAY at (1,1), pushed right to (2,1) into u3
		_unit(3, Vector2i(2, 1), 2),  # STAY at (2,1), loses C2 to u2($1 < $2)
		_unit(4, Vector2i(3, 1), 3),  # MOVE -> (4,1) onto vault (库3->+2)
	]
	var base_bags := [
		_bag(1, Vector2i(0, 1), 2),
		_vault(2, Vector2i(4, 1), 3, 2),
	]
	var base_intents := [
		_action(1, ActionType.THROW, Vector2i(1, 1), 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.STAY),
		_action(4, ActionType.MOVE, Vector2i(4, 1)),
	]

	var baseline_key := ""
	var unit_orders := [
		[0, 1, 2, 3],
		[3, 2, 1, 0],
		[2, 0, 3, 1],
		[1, 3, 0, 2],
	]
	for order: Array in unit_orders:
		for reverse_intents in [false, true]:
			var state := GameState.new()
			state.board_size = Vector2i(5, 3)
			var u_list: Array[UnitState] = []
			for idx: int in order:
				u_list.append(base_units[idx].duplicate_state())
			state.units.assign(u_list)
			var b_list: Array[BagState] = []
			for bag in base_bags:
				b_list.append(bag.duplicate_state())
			state.bags.assign(b_list)

			var i_list: Array[ActionIntent] = []
			for intent: ActionIntent in base_intents:
				i_list.append(_action(intent.actor_id, intent.type, intent.target_pos, intent.throw_amount))
			if reverse_intents:
				i_list.reverse()

			var res := resolver.resolve_turn(state, i_list)
			var key := _canonical_key(res.state_after)
			if baseline_key.is_empty():
				baseline_key = key
			elif key != baseline_key:
				return false
	# Scenario 2: Mutual throw recoil + pre-stunned unit pushed into Conflict 2 + swap.
	var pre_stun := _unit(2, Vector2i(1, 1), 1)
	pre_stun.stun_turns = 1
	var s2_units := [
		_unit(1, Vector2i(0, 1), 4),  # THROW -> (1,1) hits pre-stunned u2, also hit by u3
		pre_stun,                     # STUN at (1,1), pushed east -> (2,1) into u3's vacated cell
		_unit(3, Vector2i(2, 1), 4),  # THROW -> (0,1) hits u1, also hit by u4 -> pushed west to (1,1)
		_unit(4, Vector2i(3, 1), 4),  # THROW -> (2,1) hits u3
	]
	var s2_intents := [
		_action(1, ActionType.THROW, Vector2i(1, 1), 2),
		_action(2, ActionType.STAY),
		_action(3, ActionType.THROW, Vector2i(0, 1), 2),
		_action(4, ActionType.THROW, Vector2i(2, 1), 2),
	]
	var s2_baseline := ""
	for order: Array in unit_orders:
		for reverse_intents in [false, true]:
			var state := GameState.new()
			state.board_size = Vector2i(5, 3)
			var u_list: Array[UnitState] = []
			for idx: int in order:
				u_list.append(s2_units[idx].duplicate_state())
			state.units.assign(u_list)
			var i_list: Array[ActionIntent] = []
			for intent: ActionIntent in s2_intents:
				i_list.append(_action(intent.actor_id, intent.type, intent.target_pos, intent.throw_amount))
			if reverse_intents:
				i_list.reverse()
			var res := resolver.resolve_turn(state, i_list)
			var key := _canonical_key(res.state_after)
			if s2_baseline.is_empty():
				s2_baseline = key
			elif key != s2_baseline:
				return false
	return not baseline_key.is_empty() and not s2_baseline.is_empty()


func _test_immutability_and_isolation() -> bool:
	var resolver := TurnResolver.new()
	var state := _board([_unit(1, Vector2i(1, 1), 4), _unit(2, Vector2i(2, 1), 1)], [_bag(1, Vector2i(1, 1), 3)])
	var intent1 := _action(1, ActionType.THROW, Vector2i(2, 1), 2)
	var intent2 := _action(2, ActionType.STAY)
	var before_key := _canonical_key(state)

	var res := resolver.resolve_turn(state, [intent1, intent2])
	if _canonical_key(state) != before_key:
		return false

	# Mutate inputs and returned TurnResult snapshot; original state and a fresh re-resolve must match cleanly.
	var snapshot := res.duplicate_snapshot()
	snapshot.state_after.get_unit_by_id(1).coins = 999
	snapshot.picked_bag_records.clear()
	snapshot.knocked_back_unit_ids.clear()
	if res.state_after.get_unit_by_id(1).coins != 5:
		return false
	if res.picked_bag_records.size() != 1 or res.knocked_back_unit_ids != [2]:
		return false
	return true


func _test_multi_bag_ordering() -> bool:
	var resolver := TurnResolver.new()
	# Loose bag #1 ($1) + loose bag #2 ($1) + Conflict-1 death drop ($2) + exact vault (库5->+4) on the same cell.
	# Test across MOVE, STAY, and un-hit THROW.
	for action_type: String in [ActionType.MOVE, ActionType.STAY, ActionType.THROW]:
		var target := Vector2i(2, 1)
		var hero_start := Vector2i(1, 1) if action_type == ActionType.MOVE else target
		var hero_coins := 2 if action_type == ActionType.THROW else 1
		var hero := _unit(1, hero_start, hero_coins)
		var foe := _unit(2, Vector2i(2, 0), 2)
		var board := _board(
			[hero, foe],
			[_vault(1, target, 5, 4), _bag(2, target, 1), _bag(3, target, 1)],
		)
		var hero_intent: ActionIntent
		match action_type:
			ActionType.MOVE:
				hero_intent = _action(1, ActionType.MOVE, target)
			ActionType.STAY:
				hero_intent = _action(1, ActionType.STAY)
			ActionType.THROW:
				hero_intent = _action(1, ActionType.THROW, Vector2i(0, 1), 1)
		var res := resolver.resolve_turn(board, [hero_intent, _action(2, ActionType.MOVE, target)])
		var after_hero := res.state_after.get_unit_by_id(1)
		# Hero has $1 after Step 2 -> beats foe($2) -> collects $1 + $1 + $2 = $5 -> opens 库5->+4 -> $9!
		if not after_hero.alive or after_hero.coins != 9:
			return false
		if _has_bag_id(res.state_after, 1) or _has_bag_id(res.state_after, 2) or _has_bag_id(res.state_after, 3):
			return false
	return true


func _test_boundary_and_degenerate_inputs() -> bool:
	var resolver := TurnResolver.new()

	# 1. 1x1 board: out-of-bounds move/throw ignored safely, still collects own cell bag.
	var tiny := GameState.new()
	tiny.board_size = Vector2i(1, 1)
	tiny.units.assign([_unit(1, Vector2i.ZERO, 2)])
	tiny.bags.assign([_bag(1, Vector2i.ZERO, 3)])
	var r_tiny := resolver.resolve_turn(tiny, [_action(1, ActionType.MOVE, Vector2i(1, 0))])
	if r_tiny.state_after.get_unit_by_id(1).coins != 5 or not r_tiny.state_after.bags.is_empty():
		return false

	# 2. Invalid throw (coins <= 1, or throw to self, or throw >= coins) must not drop phantom bags,
	#    and degrades cleanly to STAY_PRIORITY in Conflict 1 (symmetric with blocked MOVE).
	var bad_throw := _board([_unit(1, Vector2i(1, 1), 1), _unit(2, Vector2i(2, 1), 0)], [])
	var r_bad := resolver.resolve_turn(bad_throw, [
		_action(1, ActionType.THROW, Vector2i(2, 1), 1),
		_action(2, ActionType.MOVE, Vector2i(1, 1)),
		null,
	])
	if (
		not r_bad.thrown_bag_records.is_empty()
		or not r_bad.state_after.bags.is_empty()
		or r_bad.conflict1_survivor_unit_ids != [1]
		or r_bad.conflict1_defeated_unit_ids != [2]
	):
		return false

	# Keep the null slot without sharing the array or its non-null intents.
	var snapshot := r_bad.duplicate_snapshot()
	if snapshot == null or snapshot.intents.size() != 3 or snapshot.intents[2] != null:
		return false
	snapshot.intents[0].throw_amount = 99
	snapshot.intents.clear()
	if r_bad.intents.size() != 3 or r_bad.intents[0].throw_amount != 1:
		return false

	# 3. Dead unit in intent list is ignored; zero-coin unit dying drops NO bag.
	var dead_u := _unit(3, Vector2i(0, 0), 0)
	dead_u.alive = false
	var zero_board := _board([_unit(1, Vector2i(1, 1), 0), _unit(2, Vector2i(2, 1), 0), dead_u], [])
	var r_zero := resolver.resolve_turn(zero_board, [
		_action(1, ActionType.MOVE, Vector2i(2, 1)),
		_action(2, ActionType.STAY),
		_action(3, ActionType.MOVE, Vector2i(1, 0)),
	])
	# Player (ID=1, $0) moves into Sentry (ID=2, $0, STAY) -> Player dies with $0, zero bags created.
	return (
		not r_zero.state_after.get_unit_by_id(1).alive
		and r_zero.state_after.get_unit_by_id(2).alive
		and r_zero.dropped_bag_records.is_empty()
		and r_zero.state_after.bags.is_empty()
	)


func _test_stun_lifecycle_and_renewal() -> bool:
	var resolver := TurnResolver.new()
	var edge := Vector2i(4, 1)
	var board := GameState.new()
	board.board_size = Vector2i(5, 3)
	board.units.assign([_unit(1, Vector2i(3, 1), 8), _unit(2, edge, 2)])
	board.bags.assign([_vault(1, edge, 6, 3)])

	# T1: Player throws $4 at edge (8->4). Wall-edge u2($2) gets hit -> stun=1, does NOT pick $4, vault stays closed.
	var t1 := resolver.resolve_turn(board, [_action(1, ActionType.THROW, edge, 4), _action(2, ActionType.STAY)])
	if t1.state_after.get_unit_by_id(2).coins != 2 or t1.state_after.get_unit_by_id(2).stun_turns != 1:
		return false
	if not _has_bag_id(t1.state_after, 1):
		return false

	# T2: Player throws $2 again during u2's recovery -> stun renews to 1, still NO pickup!
	var t2 := resolver.resolve_turn(t1.state_after, [_action(1, ActionType.THROW, edge, 2), _action(2, ActionType.STAY)])
	if t2.state_after.get_unit_by_id(2).coins != 2 or t2.state_after.get_unit_by_id(2).stun_turns != 1:
		return false

	# T3: Clear recovery turn -> stun drops 1->0, started stunned so still NO pickup!
	var t3 := resolver.resolve_turn(t2.state_after, [_action(1, ActionType.STAY), _action(2, ActionType.STAY)])
	if t3.state_after.get_unit_by_id(2).coins != 2 or t3.state_after.get_unit_by_id(2).stun_turns != 0:
		return false

	# T4: u2 is now recovered and un-hit -> picks up $4 + $2 (= $8 total; vault 库6 stays closed because 8 != 6).
	var t4 := resolver.resolve_turn(t3.state_after, [_action(1, ActionType.STAY), _action(2, ActionType.STAY)])
	var u2_t4 := t4.state_after.get_unit_by_id(2)
	return u2_t4.coins == 8 and _has_bag_id(t4.state_after, 1) and t4.state_after.bags.size() == 1


func _test_enemy_policy_contracts() -> bool:
	# 1. StraightMover steps forward and falls back to STAY at board edge.
	var mover := PuzzleStraightMoverPolicy.new()
	mover.direction = Vector2i(0, 1)
	var b_move := _board([_unit(1, Vector2i(0, 0), 1), _unit(2, Vector2i(2, 1), 1)], [])
	var m_step := mover.choose_intent(b_move, 2, 1)
	if m_step == null or m_step.type != ActionType.MOVE or m_step.target_pos != Vector2i(2, 2):
		return false
	b_move.get_unit_by_id(2).pos = Vector2i(2, 4)
	var m_edge := mover.choose_intent(b_move, 2, 1)
	if m_edge == null or m_edge.type != ActionType.STAY:
		return false

	# 2. Bouncer spawn validation and endpoint alternation.
	var bouncer := PuzzleBouncerPolicy.new()
	bouncer.endpoint_a = Vector2i(1, 2)
	bouncer.endpoint_b = Vector2i(1, 1)
	if (
		not bouncer.accepts_spawn(Vector2i(1, 2), Vector2i(3, 3))
		or bouncer.accepts_spawn(Vector2i(0, 0), Vector2i(3, 3))
		or bouncer.accepts_spawn(Vector2i(1, 1), Vector2i(3, 2))
	):
		return false

	# 3. AimedThrower range & coin threshold.
	var aimer := PuzzleAimedThrowerPolicy.new()
	var b_aim := _board([_unit(1, Vector2i(0, 1), 1), _unit(2, Vector2i(2, 1), 2)], [])
	var armed := aimer.choose_intent(b_aim, 2, 1)
	if armed == null or armed.type != ActionType.THROW or armed.target_pos != Vector2i(0, 1) or armed.throw_amount != 1:
		return false
	b_aim.get_unit_by_id(2).coins = 1
	var unarmed := aimer.choose_intent(b_aim, 2, 1)
	if unarmed == null or unarmed.type != ActionType.STAY:
		return false

	# 4. CoinCollector ignores vaults and ignores loose bags occupied by a stunned unit,
	#    then targets the bag immediately once the tile is vacated.
	var cc := PuzzleCoinCollectorPolicy.new()
	cc.route = [Vector2i(0, 0), Vector2i(0, 1)]
	var stunned_guard := _unit(3, Vector2i(2, 0), 1)
	stunned_guard.stun_turns = 1
	var b_cc := _board(
		[_unit(1, Vector2i(4, 3), 2), _unit(2, Vector2i(0, 0), 0), stunned_guard],
		[_bag(1, Vector2i(2, 0), 2), _vault(2, Vector2i(1, 0), 0, 1)],
	)
	var occluded := cc.choose_intent(b_cc, 2, 1)
	# Bag at (2,0) is occupied by stunned_guard and (1,0) is a vault -> CC follows patrol to (0,1).
	if occluded == null or occluded.type != ActionType.MOVE or occluded.target_pos != Vector2i(0, 1):
		return false
	stunned_guard.alive = false
	var visible := cc.choose_intent(b_cc, 2, 1)
	# Now (2,0) is vacated -> CC heads right to (1,0) toward bag at (2,0).
	return visible != null and visible.type == ActionType.MOVE and visible.target_pos == Vector2i(1, 0)


func _test_session_fork_and_undo_equivalence() -> bool:
	var level_paths := [
		"res://levels/level_05.tres",
		"res://levels/level_09.tres",
		"res://levels/level_14.tres",
		"res://levels/level_15.tres",
		"res://levels/level_16.tres",
	]
	for path in level_paths:
		var lvl: PuzzleLevelData = load(path)
		if lvl == null:
			return false
		var session := PuzzleSession.new()
		if not session.start_level(lvl):
			return false
		var keys: Array[String] = [Audit._key(session.get_board_snapshot())]
		for _step in 4:
			if session.get_phase() != PuzzleSession.Phase.ACTIVE:
				break
			var actions := PuzzleActions.list_intents(session.get_board_snapshot(), PuzzleLevelData.PLAYER_ID)
			var chosen := actions[actions.size() - 1]
			var forked := session.fork()
			if not forked.submit_turn(chosen.type, chosen.target_pos):
				return false
			if not session.submit_turn(chosen.type, chosen.target_pos):
				return false
			if Audit._key(forked.get_board_snapshot()) != Audit._key(session.get_board_snapshot()):
				return false
			keys.append(Audit._key(session.get_board_snapshot()))
		# Step-by-step undo must match every recorded key back to turn 0.
		for idx in range(keys.size() - 2, -1, -1):
			if not session.undo():
				return false
			if Audit._key(session.get_board_snapshot()) != keys[idx]:
				return false
		if session.can_undo():
			return false
	return true


func _test_kept_and_archived_scenes_integrity() -> bool:
	var main_scene_path: String = ProjectSettings.get_setting("application/run/main_scene", "")
	if main_scene_path != "res://scenes/PuzzleLevel05.tscn":
		return false

	# Base template scene must instantiate gracefully even with no level assigned.
	var base_view := BASE_SCENE.instantiate()
	root.add_child(base_view)
	await process_frame
	var base_submit: Button = base_view.get_node("%Submit")
	var base_ok := base_submit.disabled
	base_view.queue_free()
	await process_frame
	if not base_ok:
		return false

	var scene_paths := [
		"res://scenes/PuzzleLevel05.tscn",
		"res://scenes/PuzzleLevel09.tscn",
		"res://scenes/PuzzleLevel10.tscn",
		"res://scenes/PuzzleLevel11.tscn",
		"res://scenes/PuzzleLevel12.tscn",
		"res://scenes/PuzzleLevel14.tscn",
		"res://scenes/PuzzleLevel15.tscn",
		"res://scenes/PuzzleLevel16.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel01.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel02.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel03.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel04.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel07.tscn",
		"res://archive/early_prototypes/scenes/PuzzleLevel08.tscn",
		"res://archive/legacy_conflict2_rule/scenes/PuzzleLevel16.tscn",
		"res://archive/legacy_conflict2_rule/scenes/PuzzleLevel17.tscn",
	]
	for path in scene_paths:
		var packed: PackedScene = load(path)
		if packed == null:
			push_error("Failed to load scene: " + path)
			return false
		var view := packed.instantiate()
		var lvl: PuzzleLevelData = view.get("level")
		if lvl == null or not lvl.validation_error().is_empty():
			push_error("Invalid level data in scene: " + path)
			view.queue_free()
			return false
		root.add_child(view)
		await process_frame
		var title: Label = view.get_node("%Title")
		var submit: Button = view.get_node("%Submit")
		var ok := title.text == lvl.title and not submit.disabled
		view.queue_free()
		await process_frame
		if not ok:
			push_error("Scene UI check failed: " + path)
			return false
	return true


func _test_overlapping_stunned_unit_and_bag_ui() -> bool:
	# Verify PuzzleLevelView + PuzzleBoardView render cleanly when a stunned wall-edge sentry
	# shares a cell with both an unpicked thrown bag and a vault.
	var data := PuzzleLevelData.new()
	data.title = "UI · 叠格渲染检查"
	data.board_size = Vector2i(3, 1)
	data.player_cell = Vector2i(1, 0)
	data.player_coins = 4
	var sentry := PuzzleEnemySpawn.new()
	sentry.cell = Vector2i(2, 0)
	sentry.coins = 1
	sentry.policy = PuzzleSentryPolicy.new()
	data.enemies.append(sentry)
	var vault := PuzzleBagSpawn.new()
	vault.cell = Vector2i(2, 0)
	vault.coins = 2
	vault.required_coins = 3
	data.bags.append(vault)

	var view := BASE_SCENE.instantiate()
	view.level = data
	root.add_child(view)
	await process_frame
	var board_view: PuzzleBoardView = view.get_node("%Board")
	var submit: Button = view.get_node("%Submit")
	var status: Label = view.get_node("%Status")

	# Throw right at wall-edge sentry on (2,0) -> sentry stunned with $2 bag + vault on same tile.
	var side: float = board_view.call("_cell_size")
	var origin: Vector2 = board_view.call("_board_origin", side)
	var click := InputEventMouseButton.new()
	click.pressed = true
	click.button_index = MOUSE_BUTTON_RIGHT
	click.position = origin + (Vector2(2, 0) + Vector2(0.5, 0.5)) * side
	board_view._gui_input(click)
	submit.pressed.emit()
	await process_frame

	var snap: GameState = board_view.get("_board")
	var guard := snap.get_unit_by_id(2)
	var ok := (
		status.text.contains("回合 1")
		and guard != null and guard.alive and guard.stun_turns == 1 and guard.coins == 1
		and snap.bags.size() == 2
	)
	view.queue_free()
	await process_frame
	return ok


func _board(units: Array[UnitState], bags: Array[BagState]) -> GameState:
	var state := GameState.new()
	state.board_size = Vector2i(7, 5)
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


func _has_bag_id(state: GameState, bag_id: int) -> bool:
	return state.get_bag_by_id(bag_id) != null


func _total_coins(state: GameState) -> int:
	var total := 0
	for u in state.units:
		if u.alive:
			total += u.coins
	for b in state.bags:
		total += b.coins
	return total


func _canonical_key(state: GameState) -> String:
	var by_id := {}
	var ids: Array[int] = []
	for u in state.units:
		by_id[u.id] = u
		ids.append(u.id)
	ids.sort()
	var unit_parts := PackedStringArray()
	for id in ids:
		var u: UnitState = by_id[id]
		unit_parts.append("%d:%s/%d/%d" % [id, u.pos, u.coins, u.stun_turns] if u.alive else "%d:dead" % id)
	var bag_parts := PackedStringArray()
	for b in state.bags:
		bag_parts.append("%s/%d/%d" % [b.pos, b.required_coins, b.coins])
	bag_parts.sort()
	return "|".join(unit_parts) + "#" + "|".join(bag_parts)
