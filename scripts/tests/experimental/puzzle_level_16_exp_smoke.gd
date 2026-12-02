extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_16.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel16.tscn")

# 19-turn unique optimal (proven via admissible A*):
# Act I: T01 STAY 3-phase sync -> T03 diagonal human cannonball (A3->B2->C1) -> T04 C6 opens C3 -> T05 P opens D1 -> T06 free C1 interception.
# Act II: T09 edge-rail Conflict-2 bash (S7 A2->A3 kills T2) -> T11 exact wakeup rescue (A3->A4) -> T12 cross-board domino (A2->C2 into D2) -> T19 win.
const OPTIMAL_19 := [
	[ActionType.STAY, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.STAY, Vector2i(1, 1)], [ActionType.STAY, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)],
	[ActionType.THROW, Vector2i(0, 2)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.THROW, Vector2i(0, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(3, 1)],
]

# 21-turn independent strict first-solve blind route (zero tools, 4m 21s, hits all 3 acts organically).
const BLIND_21 := [
	[ActionType.STAY, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.STAY, Vector2i(1, 1)], [ActionType.STAY, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)],
	[ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.STAY, Vector2i(0, 2)], [ActionType.THROW, Vector2i(0, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(3, 1)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_19": _verify_route(OPTIMAL_19, 11),
		"blind_21": _verify_route(BLIND_21, 11),
		"act1_cannonball_and_interception": _test_act1_mechanics(),
		"act2_rail_bash_and_domino": _test_act2_mechanics(),
		"dead_end_traps": _test_dead_end_traps(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_16_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_16_exp_smoke: PASS (19t unique optimal, 21t blind first-solve, cannonball breach, rail bash & wakeup rescue, phase traps, scene UI/undo/restart)")
	quit(0 if all_pass else 1)


func _verify_route(route: Array, target_coins: int) -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL) or game.get_target_coins() != target_coins:
		return false
	for index in route.size():
		var step: Array = route[index]
		if game.get_phase() != PuzzleSession.Phase.ACTIVE or not game.submit_turn(step[0], step[1]):
			push_error("step %d (%s) failed: %s" % [index + 1, str(step), game.last_error])
			return false
	var board := game.get_board_snapshot()
	var player := board.get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	return (
		game.get_phase() == PuzzleSession.Phase.WON
		and board.turn_index == route.size()
		and player != null and player.alive and player.coins == target_coins
	)


func _test_act1_mechanics() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		return false
	for idx in 3:
		if not game.submit_turn(OPTIMAL_19[idx][0], OPTIMAL_19[idx][1]):
			return false
	var b3 := game.get_board_snapshot()
	var p3 := b3.get_unit_by_id(1)
	var s3 := b3.get_unit_by_id(3)
	var cc3 := b3.get_unit_by_id(6)
	# T03 diagonal human cannonball: P lands at C1 ($0, stun=1), S3 dead, $1@B2 & $1@C1 left unpicked, CC synced at D4.
	if not (p3.alive and p3.pos == Vector2i(2, 0) and p3.coins == 0 and p3.stun_turns == 1 and not s3.alive and cc3.pos == Vector2i(3, 3)):
		return false
	for idx in range(3, 6):
		if not game.submit_turn(OPTIMAL_19[idx][0], OPTIMAL_19[idx][1]):
			return false
	var b6 := game.get_board_snapshot()
	var p6 := b6.get_unit_by_id(1)
	var cc6 := b6.get_unit_by_id(6)
	# T06: D1 and C3 opened, CC($3) intercepted at C1 by P($1) -> P holds $5, only A4 vault remains.
	return p6.alive and p6.pos == Vector2i(2, 0) and p6.coins == 5 and not cc6.alive and _zero_key_status(b6) == Vector2i(1, 1)


func _test_act2_mechanics() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		return false
	for idx in 9:
		if not game.submit_turn(OPTIMAL_19[idx][0], OPTIMAL_19[idx][1]):
			return false
	var b9 := game.get_board_snapshot()
	var t2 := b9.get_unit_by_id(2)
	var s7 := b9.get_unit_by_id(7)
	# T09: S7($0) pushed A2->A3 kills T2($1) in Conflict 2, stays $0S on A3 without picking up $1 drop!
	if not (not t2.alive and s7.alive and s7.pos == Vector2i(0, 2) and s7.coins == 0 and s7.stun_turns == 1):
		return false
	for idx in range(9, 12):
		if not game.submit_turn(OPTIMAL_19[idx][0], OPTIMAL_19[idx][1]):
			return false
	var b12 := game.get_board_snapshot()
	var s4 := b12.get_unit_by_id(4)
	var s5 := b12.get_unit_by_id(5)
	var s7_12 := b12.get_unit_by_id(7)
	# T11 rescued S7 onto A4 ($0); T12 long-range A2->C2 domino killed S4($2) into S5($1->3).
	return (
		not s4.alive and s5.alive and s5.pos == Vector2i(3, 1) and s5.coins == 3
		and s7_12.alive and s7_12.pos == Vector2i(0, 3) and s7_12.coins == 0 and s7_12.stun_turns == 0
	)


func _test_dead_end_traps() -> bool:
	# 1. Rushing T01 M:B2 (0 waits): CC at C4 misses C3 and eats $1@B2 on T04 -> zero keys < vaults!
	var g_rush := PuzzleSession.new()
	if not g_rush.start_level(LEVEL):
		return false
	for step: Array in [
		[ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(1, 1)],
		[ActionType.STAY, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)],
	]:
		if not g_rush.submit_turn(step[0], step[1]):
			return false
	var st_rush := _zero_key_status(g_rush.get_board_snapshot())
	if st_rush.y >= st_rush.x:
		return false

	# 2. Waiting 2 turns (T01 STAY, T02 STAY): CC at D3 slams into C2($2) and dies -> zero keys < vaults!
	var g_wait2 := PuzzleSession.new()
	if not g_wait2.start_level(LEVEL):
		return false
	for step: Array in [
		[ActionType.STAY, Vector2i(1, 0)], [ActionType.STAY, Vector2i(1, 0)],
		[ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(1, 1)],
		[ActionType.STAY, Vector2i(2, 0)],
	]:
		if not g_wait2.submit_turn(step[0], step[1]):
			return false
	var st_wait2 := _zero_key_status(g_wait2.get_board_snapshot())
	if st_wait2.y >= st_wait2.x:
		return false

	# 3. T01 M:A1 wastes AimedThrower's only shot on T02 -> cannon disarmed ($1).
	var g_a1 := PuzzleSession.new()
	if not g_a1.start_level(LEVEL):
		return false
	if not g_a1.submit_turn(ActionType.MOVE, Vector2i(0, 0)) or not g_a1.submit_turn(ActionType.MOVE, Vector2i(1, 0)):
		return false
	return g_a1.get_board_snapshot().get_unit_by_id(2).coins == 1


func _zero_key_status(board: GameState) -> Vector2i:
	var vaults := 0
	var keys := 0
	for bag in board.bags:
		if bag.is_vault() and bag.required_coins == 0:
			vaults += 1
	for unit in board.units:
		if unit.alive and unit.coins == 0:
			keys += 1
	return Vector2i(vaults, keys)


func _test_scene() -> bool:
	var view := SCENE.instantiate()
	root.add_child(view)
	await process_frame
	var title: Label = view.get_node("%Title")
	var board: PuzzleBoardView = view.get_node("%Board")
	var status: Label = view.get_node("%Status")
	var stay: Button = view.get_node("%Stay")
	var submit: Button = view.get_node("%Submit")
	var undo: Button = view.get_node("%Undo")
	var restart: Button = view.get_node("%Restart")
	var result: Label = view.get_node("%Result")
	var first_status := status.text
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("0 / 11")
	for step: Array in OPTIMAL_19:
		var before := status.text
		if step[0] == ActionType.STAY:
			stay.pressed.emit()
		else:
			var side: float = board.call("_cell_size")
			var origin: Vector2 = board.call("_board_origin", side)
			var click := InputEventMouseButton.new()
			click.pressed = true
			click.button_index = MOUSE_BUTTON_RIGHT if step[0] == ActionType.THROW else MOUSE_BUTTON_LEFT
			click.position = origin + (Vector2(step[1]) + Vector2(0.5, 0.5)) * side
			board._gui_input(click)
		okay = okay and status.text == before and not submit.disabled
		submit.pressed.emit()
	okay = (
		okay and submit.disabled and result.visible
		and result.text.contains("通关") and result.text.contains("19 回合")
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 18")
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay
