extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_14.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel14.tscn")

# 14-turn BFS optimal under unified Step-8: T03 throw-trim kill + immediate drop pickup, T06 dual-CC mid-air split, T10 E4 overshoot, T14 E2 double kill.
const OPTIMAL_14 := [
	[ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(0, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(4, 3)],
	[ActionType.STAY, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 1)], [ActionType.MOVE, Vector2i(4, 1)],
]

# 27-turn independent strict first-solve blind route (20m 00s, zero optimization, no wall-stun ambiguity).
const BLIND_27 := [
	[ActionType.THROW, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.THROW, Vector2i(0, 3)], [ActionType.STAY, Vector2i(1, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.THROW, Vector2i(2, 3)], [ActionType.THROW, Vector2i(0, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.THROW, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 3)], [ActionType.THROW, Vector2i(3, 2)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(4, 0)], [ActionType.THROW, Vector2i(4, 2)],
	[ActionType.THROW, Vector2i(4, 1)], [ActionType.MOVE, Vector2i(4, 1)],
	[ActionType.STAY, Vector2i(4, 1)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_14": _verify_route(OPTIMAL_14, 7),
		"blind_27": _verify_route(BLIND_27, 7),
		"t03_throw_kill_and_t06_split": _test_t03_and_t06_key_mechanics(),
		"opening_dead_ends": _test_opening_dead_ends(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_14_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_14_exp_smoke: PASS (14t optimal, 27t blind first-solve, throw-kill pickup & mid-air split, opening dead ends, scene UI/undo/restart)")
	quit(0 if all_pass else 1)


func _verify_route(route: Array, target_coins: int) -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		push_error("start_level failed: %s" % game.last_error)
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


func _test_t03_and_t06_key_mechanics() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		return false
	for index in 3:
		var step: Array = OPTIMAL_14[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	var board_t3 := game.get_board_snapshot()
	var player_t3 := board_t3.get_unit_by_id(1)
	var pursuer_t3 := board_t3.get_unit_by_id(4)
	# T03 B3 THROW A4 trims 2->1 to beat Pursuer($2) on B3 and immediately collects Pursuer's $2 drop (-> $3).
	if not (player_t3.alive and player_t3.pos == Vector2i(1, 2) and player_t3.coins == 3 and not pursuer_t3.alive):
		return false

	for index in range(3, 6):
		var step: Array = OPTIMAL_14[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	var board_t6 := game.get_board_snapshot()
	var cc_east := board_t6.get_unit_by_id(2)
	var cc_west := board_t6.get_unit_by_id(3)
	# T06 A4 THROW C4 intercepts CC1 mid-air (pushed back to B3, stunned $0) while CC2 opens B4 (库0->+1).
	return (
		cc_east.alive and cc_east.pos == Vector2i(1, 2) and cc_east.coins == 0 and cc_east.stun_turns == 1
		and cc_west.alive and cc_west.pos == Vector2i(1, 3) and cc_west.coins == 1
	)


func _test_opening_dead_ends() -> bool:
	# 1. STAY on T01 leaves no loose bag -> T02 CC1 walks D1->E2 and dies to Sentry, breaking zero-key conservation!
	var g_stay := PuzzleSession.new()
	if not g_stay.start_level(LEVEL):
		return false
	if not g_stay.submit_turn(ActionType.STAY) or not g_stay.submit_turn(ActionType.STAY):
		return false
	if _zero_key_status(g_stay.get_board_snapshot()).y >= _zero_key_status(g_stay.get_board_snapshot()).x:
		return false
	# 2. T01 THROW C4 causes CC1(D1->C2) and CC2(B1->C2) to collide on T02, killing CC1 -> key conservation broken!
	var g_c4 := PuzzleSession.new()
	if not g_c4.start_level(LEVEL):
		return false
	if not g_c4.submit_turn(ActionType.THROW, Vector2i(2, 3)) or not g_c4.submit_turn(ActionType.STAY):
		return false
	var st_c4 := _zero_key_status(g_c4.get_board_snapshot())
	return st_c4.y < st_c4.x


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
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("2 / 7")
	for step: Array in OPTIMAL_14:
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
		and result.text.contains("通关") and result.text.contains("14 回合")
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 13")
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay
