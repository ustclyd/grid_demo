
extends SceneTree

const LEVEL_SCENE: PackedScene = preload("res://scenes/PuzzleLevel.tscn")


static func _fixture_level() -> PuzzleLevelData:
	var data := PuzzleLevelData.new()
	data.title = "Fixture · 边缘守卫"
	data.board_size = Vector2i(2, 1)
	data.player_cell = Vector2i(0, 0)
	data.player_coins = 5
	data.optimal_turns = 2
	var sentry := PuzzleEnemySpawn.new()
	sentry.cell = Vector2i(1, 0)
	sentry.coins = 1
	sentry.policy = PuzzleSentryPolicy.new()
	data.enemies.append(sentry)
	return data


class ProbePolicy extends PuzzleEnemyPolicy:
	@export var mutate_snapshot := false
	@export var invalid_actor := false

	func is_available() -> bool:
		return true

	func choose_intent(board: GameState, unit_id: int, player_id: int) -> ActionIntent:
		var player := board.get_unit_by_id(player_id)
		if player.coins != 5:
			return null
		if mutate_snapshot:
			player.coins = 1000
		return PuzzleActions.create_intent(board, player_id if invalid_actor else unit_id, ActionType.STAY)


class CountingPolicy extends PuzzleEnemyPolicy:
	@export var calls := 0

	func is_available() -> bool:
		return true

	func choose_intent(board: GameState, unit_id: int, _player_id: int) -> ActionIntent:
		calls += 1
		return PuzzleActions.create_intent(board, unit_id, ActionType.STAY)


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var cases := {
		"level one is winnable in exactly two minimum turns": _test_optimal_first_level,
		"terminal outcome emits once and restart restores coins": _test_outcomes_and_restart,
		"longer solutions score lower": _test_slower_solution,
		"invalid input and stun leave the turn unspent": _test_intent_validation,
		"level recipes reject bad boards and unavailable enemy kinds": _test_bad_level_data,
		"enemy policies read isolated snapshots": _test_policy_snapshot,
		"invalid enemy intent is rejected without changing game state": _test_invalid_enemy_intent,
		"zero-coin enemies can survive a win": _test_zero_coin_enemy,
		"turn resolver leaves no temporary metadata on units": _test_no_temp_unit_metadata,
		"fork isolates stateful enemy policies": _test_fork_policy_isolation,
		"session exposes unified goal mode and progress": _test_goal_mode_and_progress,
		"enemy policy subclasses initialize their own kind by default": _test_policy_default_kinds,
		"displaced bouncer, patroller, and fixed thrower return to post": _test_displaced_enemies_return_home,
		"undo restores board, phase, and stateful policies while fork skips history": _test_undo_and_fork_history,
		"turn_resolved emits isolated TurnResult with bag metadata before outcomes": _test_turn_resolved_signal_and_isolation,
	}
	var failures := 0
	for label in cases:
		var test_case: Callable = cases[label]
		if not test_case.call():
			push_error("puzzle_level_smoke: " + label)
			failures += 1
	if not await _test_notification_boundary():
		push_error("puzzle_level_smoke: inconsistent notifications or reentrant session changes")
		failures += 1
	if not await _test_scene():
		push_error("puzzle_level_smoke: scene input, score display, or restart did not match")
		failures += 1

	var count := cases.size() + 2
	if failures == 0:
		print("puzzle_level_smoke: PASS (%d cases, verified minimum 2 turns)" % count)
	else:
		print("puzzle_level_smoke: FAIL (%d of %d cases)" % [failures, count])
	quit(0 if failures == 0 else 1)


func _test_optimal_first_level() -> bool:
	var level := _fixture_level()
	var session := PuzzleSession.new()
	if not session.start_level(level):
		return false
	var starting_intents := PuzzleActions.list_intents(session.get_board_snapshot(), PuzzleLevelData.PLAYER_ID)
	var types: Array[String] = []
	for intent in starting_intents:
		types.append(intent.type)
		if not session.start_level(level) or not session.submit_turn(intent.type, intent.target_pos):
			return false
		if session.get_phase() == PuzzleSession.Phase.WON:
			return false
	if types != [ActionType.STAY, ActionType.MOVE, ActionType.THROW] or starting_intents[2].throw_amount != 2:
		return false

	var scores: Array = []
	session.level_won.connect(func(coins: int, turns: int, score: float) -> void:
		scores.append([coins, turns, score])
	)
	if not session.start_level(level) or not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
		return false
	var after_throw := session.get_board_snapshot()
	if (
		after_throw.get_unit_by_id(2).stun_turns != 1
		or after_throw.get_unit_by_id(2).coins != 1
		or after_throw.bags.size() != 1
		or session.get_phase() != PuzzleSession.Phase.ACTIVE
	):
		return false
	if not session.submit_turn(ActionType.MOVE, Vector2i.RIGHT):
		return false
	var after_win := session.get_board_snapshot()
	return (
		session.get_phase() == PuzzleSession.Phase.WON and level.optimal_turns == 2
		and after_win.turn_index == 2 and after_win.get_unit_by_id(1).coins == 6
		and scores == [[1, 2, 0.5]]
	)


func _test_outcomes_and_restart() -> bool:
	var level := _fixture_level()
	var session := PuzzleSession.new()
	var losses: Array[int] = []
	var scores: Array[float] = []
	session.level_lost.connect(func(turns: int) -> void: losses.append(turns))
	session.level_won.connect(func(_coins: int, _turns: int, score: float) -> void: scores.append(score))

	if not session.start_level(level) or not session.submit_turn(ActionType.MOVE, Vector2i.RIGHT):
		return false
	if session.get_phase() != PuzzleSession.Phase.LOST or losses != [1] or session.submit_turn(ActionType.STAY):
		return false
	if not session.start_level(level) or not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
		return false
	if not session.submit_turn(ActionType.MOVE, Vector2i.RIGHT) or session.submit_turn(ActionType.STAY):
		return false
	if scores != [0.5] or session.get_board_snapshot().turn_index != 2 or not session.start_level(level):
		return false
	var snapshot := session.get_board_snapshot()
	snapshot.get_unit_by_id(1).coins = 100
	var restarted := session.get_board_snapshot()
	return (
		session.get_phase() == PuzzleSession.Phase.ACTIVE and restarted.turn_index == 0
		and restarted.get_unit_by_id(1).coins == 5 and restarted.get_unit_by_id(2).coins == 1
		and restarted.get_unit_by_id(2).stun_turns == 0 and session.get_target_coins() == 6
	)


func _test_slower_solution() -> bool:
	var level := _fixture_level()
	var session := PuzzleSession.new()
	var scores: Array = []
	session.level_won.connect(func(coins: int, turns: int, score: float) -> void:
		scores.append([coins, turns, score])
	)
	return (
		session.start_level(level) and session.submit_turn(ActionType.STAY)
		and session.submit_turn(ActionType.THROW, Vector2i.RIGHT) and session.submit_turn(ActionType.MOVE, Vector2i.RIGHT)
		and scores.size() == 1 and scores[0][0] == 1 and scores[0][1] == 3
		and is_equal_approx(scores[0][2], 1.0 / 3.0)
	)


func _test_intent_validation() -> bool:
	var session := PuzzleSession.new()
	if not session.start_level(_fixture_level()):
		return false
	if session.submit_turn(ActionType.THROW, Vector2i.ZERO) or session.submit_turn(ActionType.MOVE, Vector2i(2, 0)):
		return false
	if session.submit_turn("unknown", Vector2i.RIGHT) or session.get_board_snapshot().turn_index != 0:
		return false
	var board := session.get_board_snapshot()
	var player := board.get_unit_by_id(1)
	player.stun_turns = 1
	var options := PuzzleActions.list_intents(board, 1)
	if options.size() != 1 or options[0].type != ActionType.STAY:
		return false
	player.stun_turns = 0
	player.coins = 1
	return PuzzleActions.create_intent(board, 1, ActionType.THROW, Vector2i.RIGHT) == null


func _test_bad_level_data() -> bool:
	var session := PuzzleSession.new()
	if not session.start_level(_fixture_level()) or session.start_level(null):
		return false
	var data := PuzzleLevelData.new()
	if session.start_level(data):
		return false
	data.board_size = Vector2i(0, 1)
	if session.start_level(data):
		return false
	data.board_size = Vector2i(2, 1)
	var enemy := _spawn(Vector2i.ZERO, 1, PuzzleSentryPolicy.new())
	data.enemies.append(enemy)
	if session.start_level(data):
		return false
	enemy.cell = Vector2i.RIGHT
	enemy.coins = -1
	if session.start_level(data):
		return false
	enemy.coins = 1
	enemy.policy = PuzzleEnemyPolicy.new()
	enemy.policy.kind = PuzzleEnemyPolicy.Kind.PURSUER
	if session.start_level(data):
		return false
	enemy.policy = PuzzleSentryPolicy.new()
	var bad_bag := PuzzleBagSpawn.new()
	bad_bag.cell = Vector2i(4, 0)
	data.bags.append(bad_bag)
	return not session.start_level(data) and session.get_board_snapshot().turn_index == 0


func _test_policy_snapshot() -> bool:
	var session := PuzzleSession.new()
	var mutator := ProbePolicy.new()
	mutator.mutate_snapshot = true
	var data := PuzzleLevelData.new()
	data.board_size = Vector2i(3, 1)
	data.player_coins = 5
	data.enemies.assign([_spawn(Vector2i(1, 0), 1, mutator), _spawn(Vector2i(2, 0), 1, ProbePolicy.new())])
	if not session.start_level(data) or not session.submit_turn(ActionType.STAY):
		return false
	return session.get_board_snapshot().get_unit_by_id(1).coins == 5 and session.get_board_snapshot().turn_index == 1


func _test_invalid_enemy_intent() -> bool:
	var session := PuzzleSession.new()
	var invalid := ProbePolicy.new()
	invalid.invalid_actor = true
	var data := PuzzleLevelData.new()
	data.player_coins = 5
	data.enemies.append(_spawn(Vector2i.RIGHT, 1, invalid))
	if not session.start_level(data) or session.submit_turn(ActionType.STAY):
		return false
	return session.get_board_snapshot().turn_index == 0 and session.get_phase() == PuzzleSession.Phase.ACTIVE


func _test_zero_coin_enemy() -> bool:
	var session := PuzzleSession.new()
	var data := PuzzleLevelData.new()
	data.player_coins = 5
	data.enemies.append(_spawn(Vector2i.RIGHT, 0, PuzzleSentryPolicy.new()))
	var bag := PuzzleBagSpawn.new()
	bag.coins = 2
	data.bags.append(bag)
	if not session.start_level(data) or not session.submit_turn(ActionType.STAY):
		return false
	var board := session.get_board_snapshot()
	return session.get_phase() == PuzzleSession.Phase.WON and board.get_unit_by_id(2).alive


func _test_no_temp_unit_metadata() -> bool:
	var session := PuzzleSession.new()
	if not session.start_level(_fixture_level()) or not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
		return false
	for unit in session.get_board_snapshot().units:
		if unit.has_meta("conflict1_role"):
			return false
	return true


func _test_fork_policy_isolation() -> bool:
	var session := PuzzleSession.new()
	var data := PuzzleLevelData.new()
	data.player_coins = 5
	data.enemies.append(_spawn(Vector2i.RIGHT, 1, CountingPolicy.new()))
	if not session.start_level(data):
		return false
	var branch_a := session.fork()
	var branch_b := session.fork()
	if not branch_a.submit_turn(ActionType.STAY):
		return false
	var enemy_id := UnitState.enemy_id_for_index(0)
	var parent_policy := session._enemy_policies[enemy_id] as CountingPolicy
	var policy_a := branch_a._enemy_policies[enemy_id] as CountingPolicy
	var policy_b := branch_b._enemy_policies[enemy_id] as CountingPolicy
	return parent_policy.calls == 0 and policy_a.calls == 1 and policy_b.calls == 0


func _test_goal_mode_and_progress() -> bool:
	var coin_session := PuzzleSession.new()
	if not coin_session.start_level(_fixture_level()):
		return false
	if (
		coin_session.get_goal_mode() != PuzzleSession.GoalMode.COLLECT_COINS
		or coin_session.get_goal_progress() != Vector2i(5, 6)
	):
		return false

	var plate_level := PuzzleLevelData.new()
	plate_level.board_size = Vector2i(3, 1)
	plate_level.player_cell = Vector2i(0, 0)
	plate_level.player_coins = 0
	plate_level.pressure_cells = [Vector2i(1, 0), Vector2i(2, 0)]
	plate_level.enemies.append(_spawn(Vector2i(2, 0), 0, PuzzleSentryPolicy.new()))
	var plate_session := PuzzleSession.new()
	if not plate_session.start_level(plate_level):
		return false
	if (
		plate_session.get_goal_mode() != PuzzleSession.GoalMode.PRESSURE_PLATES
		or plate_session.get_goal_progress() != Vector2i(1, 2)
	):
		return false
	return (
		plate_session.submit_turn(ActionType.MOVE, Vector2i(1, 0))
		and plate_session.get_goal_progress() == Vector2i(2, 2)
		and plate_session.get_phase() == PuzzleSession.Phase.WON
	)


func _test_policy_default_kinds() -> bool:
	var patroller := PuzzlePatrollerPolicy.new()
	patroller.route = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]
	var collector := PuzzleCoinCollectorPolicy.new()
	collector.route = [Vector2i(0, 0), Vector2i(1, 0), Vector2i(1, 1)]
	var policies: Array[PuzzleEnemyPolicy] = [
		PuzzleSentryPolicy.new(),
		PuzzleStraightMoverPolicy.new(),
		PuzzleBouncerPolicy.new(),
		patroller,
		PuzzlePursuerPolicy.new(),
		PuzzleWatcherPolicy.new(),
		collector,
		PuzzleAimedThrowerPolicy.new(),
		PuzzleFixedThrowerPolicy.new(),
	]
	for policy in policies:
		if not policy.is_available():
			return false
	return true


func _test_displaced_enemies_return_home() -> bool:
	var board := GameState.new()
	board.board_size = Vector2i(5, 4)
	var player := UnitState.new()
	player.id = UnitState.PLAYER_ID
	player.pos = Vector2i(0, 0)
	player.coins = 2
	var displaced := UnitState.new()
	displaced.id = 2
	displaced.pos = Vector2i(0, 2)
	displaced.coins = 0
	board.units.assign([player, displaced])

	var bouncer := PuzzleBouncerPolicy.new()
	bouncer.endpoint_a = Vector2i(2, 0)
	bouncer.endpoint_b = Vector2i(3, 0)
	var bouncer_intent := bouncer.choose_intent(board, 2, UnitState.PLAYER_ID)
	if bouncer_intent == null or bouncer_intent.type != ActionType.MOVE or bouncer_intent.target_pos != Vector2i(1, 1):
		return false

	var patroller := PuzzlePatrollerPolicy.new()
	patroller.route = [Vector2i(2, 0), Vector2i(3, 0), Vector2i(3, 1)]
	var patroller_intent := patroller.choose_intent(board, 2, UnitState.PLAYER_ID)
	if patroller_intent == null or patroller_intent.type != ActionType.MOVE or patroller_intent.target_pos != Vector2i(1, 1):
		return false

	# End-to-end fixed thrower push-off and return-to-post verification via PuzzleSession.
	var data := PuzzleLevelData.new()
	data.board_size = Vector2i(5, 3)
	data.player_cell = Vector2i(0, 1)
	data.player_coins = 4
	var thrower := PuzzleFixedThrowerPolicy.new()
	thrower.target_cell = Vector2i(1, 0)
	data.enemies.append(_spawn(Vector2i(1, 1), 1, thrower))
	var session := PuzzleSession.new()
	if not session.start_level(data):
		return false
	# Turn 1: thrower stays (1 coin); player throws at (1,1), pushing it to (2,1) & stunning it, leaving $2 at (1,1).
	if not session.submit_turn(ActionType.THROW, Vector2i(1, 1)):
		return false
	var after_push := session.get_board_snapshot().get_unit_by_id(2)
	if after_push.pos != Vector2i(2, 1) or after_push.stun_turns != 1:
		return false
	# Turn 2: thrower recovers from stun at (2,1).
	if not session.submit_turn(ActionType.STAY):
		return false
	# Turn 3: preview should step back to home_cell (1,1); stepping there picks up the $2 bag (now 3 coins).
	var return_intent := session.preview_enemy_intent(2)
	if return_intent == null or return_intent.type != ActionType.MOVE or return_intent.target_pos != Vector2i(1, 1):
		return false
	if not session.submit_turn(ActionType.STAY):
		return false
	var back_home := session.get_board_snapshot().get_unit_by_id(2)
	if back_home.pos != Vector2i(1, 1) or back_home.coins != 3:
		return false
	# Turn 4: back on home_cell with 3 coins -> resumes fixed throw toward target_cell (1,0)!
	var resume_intent := session.preview_enemy_intent(2)
	return (
		resume_intent != null
		and resume_intent.type == ActionType.THROW
		and resume_intent.target_pos == Vector2i(1, 0)
	)


func _test_undo_and_fork_history() -> bool:
	var session := PuzzleSession.new()
	if not session.start_level(_fixture_level()):
		return false
	if session.can_undo() or session.undo():
		return false

	# Undo from ACTIVE.
	if not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
		return false
	if not session.can_undo() or session.get_board_snapshot().turn_index != 1:
		return false
	if not session.undo() or session.can_undo():
		return false
	if session.get_board_snapshot().turn_index != 0 or session.get_board_snapshot().get_unit_by_id(1).coins != 5:
		return false
	if session.get_last_turn_result() != null:
		return false

	# Undo from LOST (walking directly into sentry).
	if not session.submit_turn(ActionType.MOVE, Vector2i.RIGHT) or session.get_phase() != PuzzleSession.Phase.LOST:
		return false
	if not session.undo() or session.get_phase() != PuzzleSession.Phase.ACTIVE:
		return false
	if not session.get_board_snapshot().get_unit_by_id(1).alive:
		return false

	# Undo from WON.
	if not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
		return false
	if not session.submit_turn(ActionType.MOVE, Vector2i.RIGHT) or session.get_phase() != PuzzleSession.Phase.WON:
		return false
	if not session.undo() or session.get_phase() != PuzzleSession.Phase.ACTIVE:
		return false
	if session.get_board_snapshot().turn_index != 1 or not session.can_undo():
		return false

	# Undo restores stateful enemy policy, and fork() skips history recording.
	var counting_level := PuzzleLevelData.new()
	counting_level.player_coins = 5
	counting_level.enemies.append(_spawn(Vector2i.RIGHT, 1, CountingPolicy.new()))
	var stateful := PuzzleSession.new()
	if not stateful.start_level(counting_level):
		return false
	var forked := stateful.fork()
	if not forked.submit_turn(ActionType.STAY) or forked.can_undo():
		return false
	if not stateful.submit_turn(ActionType.STAY):
		return false
	var enemy_id := UnitState.enemy_id_for_index(0)
	if (stateful._enemy_policies[enemy_id] as CountingPolicy).calls != 1:
		return false
	if not stateful.undo():
		return false
	return (stateful._enemy_policies[enemy_id] as CountingPolicy).calls == 0


func _test_turn_resolved_signal_and_isolation() -> bool:
	var data := PuzzleLevelData.new()
	data.board_size = Vector2i(3, 1)
	data.player_cell = Vector2i(0, 0)
	data.player_coins = 2
	var loose := PuzzleBagSpawn.new()
	loose.cell = Vector2i(1, 0)
	loose.coins = 1
	var vault := PuzzleBagSpawn.new()
	vault.cell = Vector2i(1, 0)
	vault.coins = 2
	vault.required_coins = 3
	data.bags.assign([loose, vault])

	var session := PuzzleSession.new()
	if not session.start_level(data):
		return false

	var order: Array[String] = []
	var received: Array[TurnResult] = []
	session.turn_resolved.connect(func(result: TurnResult) -> void:
		order.append("turn_resolved")
		received.append(result)
		# Mutating the emitted snapshot must not affect session state or undo history.
		result.state_after.get_unit_by_id(UnitState.PLAYER_ID).coins = 999
		result.state_before.get_unit_by_id(UnitState.PLAYER_ID).coins = 888
	)
	session.level_won.connect(func(_coins: int, _turns: int, _score: float) -> void:
		order.append("level_won")
	)

	if not session.submit_turn(ActionType.MOVE, Vector2i(1, 0)):
		return false
	if order != ["turn_resolved", "level_won"] or received.size() != 1:
		return false
	if session.get_board_snapshot().get_unit_by_id(UnitState.PLAYER_ID).coins != 5:
		return false

	var last_result := session.get_last_turn_result()
	if last_result == null or last_result.picked_bag_records.size() != 2:
		return false
	var saw_loose := false
	var saw_vault := false
	for rec in last_result.picked_bag_records:
		if rec.get("pos") != Vector2i(1, 0):
			return false
		if rec.get("is_vault") == true:
			saw_vault = true
		elif rec.get("is_vault") == false:
			saw_loose = true
	if not saw_loose or not saw_vault:
		return false
	if not session.undo():
		return false
	return session.get_board_snapshot().get_unit_by_id(UnitState.PLAYER_ID).coins == 2


func _writes_rejected(session: PuzzleSession) -> bool:
	if session.submit_turn(ActionType.STAY) or session.last_error.is_empty():
		return false
	if session.undo() or session.last_error.is_empty():
		return false
	return not session.start_level(_fixture_level()) and not session.last_error.is_empty()


func _test_notification_boundary() -> bool:
	for phase in [PuzzleSession.Phase.ACTIVE, PuzzleSession.Phase.WON, PuzzleSession.Phase.LOST]:
		var session := PuzzleSession.new()
		if not session.start_level(_fixture_level()):
			return false
		if phase == PuzzleSession.Phase.WON and not session.submit_turn(ActionType.THROW, Vector2i.RIGHT):
			return false
		var turn := 2 if phase == PuzzleSession.Phase.WON else 1
		var events := []
		session.turn_resolved.connect(func(result: TurnResult) -> void:
			events.append([session.get_phase(), result.state_after.turn_index, _writes_rejected(session)])
		, CONNECT_ONE_SHOT)
		if phase != PuzzleSession.Phase.ACTIVE:
			var outcome := session.level_won if phase == PuzzleSession.Phase.WON else session.level_lost
			# A controller wants to restart. A later listener must still see the finished level.
			outcome.connect(func(_a, _b = null, _c = null) -> void:
				events.append(_writes_rejected(session))
				session.start_level.call_deferred(_fixture_level())
			, CONNECT_ONE_SHOT)
			outcome.connect(func(_a, _b = null, _c = null) -> void:
				events.append([session.get_phase(), session.get_board_snapshot().turn_index])
			, CONNECT_ONE_SHOT)
		var action := ActionType.THROW if phase == PuzzleSession.Phase.ACTIVE else ActionType.MOVE
		if not session.submit_turn(action, Vector2i.RIGHT) or not session.last_error.is_empty():
			return false
		if phase == PuzzleSession.Phase.ACTIVE:
			if events != [[phase, turn, true]] or not session.undo():
				return false
		else:
			if events != [[phase, turn, true], true, [phase, turn]]:
				return false
			await process_frame
		if session.get_phase() != PuzzleSession.Phase.ACTIVE or session.get_board_snapshot().turn_index != 0:
			return false
	return true


func _test_scene() -> bool:
	var scene := LEVEL_SCENE.instantiate()
	scene.level = _fixture_level()
	root.add_child(scene)
	await process_frame
	var board_view := scene.get_node("%Board") as PuzzleBoardView
	var result := scene.get_node("%Result") as Label
	var status := scene.get_node("%Status") as Label
	var intent := scene.get_node("%Intent") as Label
	var submit := scene.get_node("%Submit") as Button
	var undo := scene.get_node("%Undo") as Button
	var restart := scene.get_node("%Restart") as Button
	var okay := status.text.contains("0") and status.text.contains("5 / 6") and not submit.disabled and undo.disabled
	_click(board_view, Vector2i.RIGHT, MOUSE_BUTTON_RIGHT)
	okay = okay and intent.text.contains("2")
	submit.pressed.emit()
	okay = okay and status.text.contains("3 / 6") and not result.visible and not undo.disabled

	undo.pressed.emit()
	okay = okay and status.text.begins_with("回合 0") and status.text.contains("5 / 6") and undo.disabled

	_click(board_view, Vector2i.RIGHT, MOUSE_BUTTON_RIGHT)
	submit.pressed.emit()
	_click(board_view, Vector2i.RIGHT, MOUSE_BUTTON_LEFT)
	submit.pressed.emit()
	okay = okay and result.visible and result.text.contains("0.50") and result.text.contains("达到最优")
	okay = okay and submit.disabled and not undo.disabled and status.text.contains("6 / 6")
	submit.pressed.emit()
	okay = okay and status.text.begins_with("回合 2")
	restart.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and undo.disabled and status.text.begins_with("回合 0")
	_click(board_view, Vector2i.RIGHT, MOUSE_BUTTON_LEFT)
	submit.pressed.emit()
	okay = okay and result.visible and result.text.contains("被击败") and submit.disabled and not undo.disabled
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and undo.disabled and status.text.begins_with("回合 0")
	scene.queue_free()
	return okay


func _click(board_view: PuzzleBoardView, cell: Vector2i, button: MouseButton) -> void:
	var side := board_view._cell_size()
	var mouse := InputEventMouseButton.new()
	mouse.button_index = button
	mouse.pressed = true
	mouse.position = board_view._board_origin(side) + (Vector2(cell) + Vector2(0.5, 0.5)) * side
	board_view._gui_input(mouse)


func _spawn(cell: Vector2i, coins: int, policy: PuzzleEnemyPolicy) -> PuzzleEnemySpawn:
	var result := PuzzleEnemySpawn.new()
	result.cell = cell
	result.coins = coins
	result.policy = policy
	return result
