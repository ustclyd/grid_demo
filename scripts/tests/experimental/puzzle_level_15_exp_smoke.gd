extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_15.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel15.tscn")

# 14-turn unique BFS optimal (x1): T04/T06 double diagonal intercept at C1, T08 overshoot E1, T10 push AT into CC at E1.
const OPTIMAL_14 := [
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.STAY, Vector2i(0, 2)], [ActionType.THROW, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(4, 0)],
	[ActionType.STAY, Vector2i(2, 0)], [ActionType.THROW, Vector2i(3, 0)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)],
]

# 21-turn independent strict first-solve blind route (8m 31s, zero optimization).
const BLIND_21 := [
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.STAY, Vector2i(0, 2)], [ActionType.THROW, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(2, 0)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.THROW, Vector2i(4, 0)], [ActionType.STAY, Vector2i(3, 1)],
	[ActionType.STAY, Vector2i(3, 1)], [ActionType.THROW, Vector2i(4, 0)],
	[ActionType.MOVE, Vector2i(4, 1)], [ActionType.MOVE, Vector2i(4, 0)],
	[ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(3, 0)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(1, 0)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_14": _verify_route(OPTIMAL_14, 7),
		"blind_21": _verify_route(BLIND_21, 7),
		"t04_diagonal_intercept": _test_t04_intercept(),
		"opening_traps": _test_opening_traps(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_15_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_15_exp_smoke: PASS (14t unique optimal, 21t blind first-solve, T04 diagonal intercept, opening traps, scene UI/undo/restart)")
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


func _test_t04_intercept() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		return false
	for index in 4:
		var step: Array = OPTIMAL_14[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	var board := game.get_board_snapshot()
	var cc := board.get_unit_by_id(2)
	var player := board.get_unit_by_id(1)
	# T04 A3 THROW C1 knocks CC($0) back to C2 stunned without letting it eat the C1 coins!
	return (
		player.alive and player.pos == Vector2i(0, 2) and player.coins == 2
		and cc.alive and cc.pos == Vector2i(2, 1) and cc.coins == 0 and cc.stun_turns == 1
	)


func _test_opening_traps() -> bool:
	# 1. T01 M:D1 kills throwing AT($1) with P($0) -> P picks up $1 breaking own zero-key status (2 keys < 3 vaults)!
	var g_d1 := PuzzleSession.new()
	if not g_d1.start_level(LEVEL) or not g_d1.submit_turn(ActionType.MOVE, Vector2i(3, 0)):
		return false
	var b_d1 := g_d1.get_board_snapshot()
	if _zero_key_status(b_d1).y >= _zero_key_status(b_d1).x:
		return false
	# 2. T01 STAY uses AT knockback to push P into B1 killing Sentry, but P is stunned on T02 and killed by Pursuer!
	var g_stay := PuzzleSession.new()
	if not g_stay.start_level(LEVEL) or not g_stay.submit_turn(ActionType.STAY):
		return false
	if not g_stay.submit_turn(ActionType.STAY):
		return false
	return g_stay.get_phase() == PuzzleSession.Phase.LOST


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
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("0 / 7")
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
