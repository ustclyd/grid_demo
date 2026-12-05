extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_30.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel30.tscn")

# 12-turn BFS optimal (x6, 0T-2T unsolvable, Zero CoinCollector, Zero wall-stun):
# T05 T:B2 displaces FixedThrower B2->A1 -> T07 M:B2 entry-coin intercept ($2 < $3) -> T08 swap Watcher -> T11 C4 vault -> T12 double-kill win!
const OPTIMAL_12 := [
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(0, 2)],
	[ActionType.THROW, Vector2i(1, 1)], [ActionType.THROW, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(1, 2)], [ActionType.STAY, Vector2i(1, 2)],
]

# 15-turn Scheme B independent zero-tool blind first-solve (03m 45s):
# T01-T03 pull Pursuer to open D3 -> T04 T:A3 kills Pursuer ($1<$2) & pins Watcher -> T05 T:A3 renews wall-clamped Watcher to phase-align Patroller!
const BLIND_15 := [
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(0, 2)],
	[ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.STAY, Vector2i(2, 2)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.STAY, Vector2i(1, 2)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_12": _verify_route(OPTIMAL_12, 9),
		"blind_15": _verify_route(BLIND_15, 9),
		"core_mechanics_fixed_disp_and_pin": _test_core_mechanics(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_30_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_30_exp_smoke: PASS (12t x6 optimal, 15t Scheme B blind 03m45s, FixedDisp + double-kill & T04-T05 wall-pin phase sync, scene UI/undo/restart)")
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


func _test_core_mechanics() -> bool:
	# 1. Optimal route T05 pushes FixedThrower B2->A1 stunned; T07 intercepts returning FixedThrower on B2 via entry coins ($2 < $3).
	var g1 := PuzzleSession.new()
	if not g1.start_level(LEVEL):
		return false
	for idx in 5:
		if not g1.submit_turn(OPTIMAL_12[idx][0], OPTIMAL_12[idx][1]):
			return false
	var fi5 := g1.get_board_snapshot().get_unit_by_id(3)
	if not (fi5.alive and fi5.pos == Vector2i(0, 0) and fi5.stun_turns == 1):
		return false
	for idx in range(5, 7):
		if not g1.submit_turn(OPTIMAL_12[idx][0], OPTIMAL_12[idx][1]):
			return false
	if g1.get_board_snapshot().get_unit_by_id(3).alive:
		return false

	# 2. Blind route T04 T:A3 kills Pursuer ($1<$2) & pins Watcher; T05 T:A3 renews wall-clamped Watcher stun ($0, stun=1).
	var g2 := PuzzleSession.new()
	if not g2.start_level(LEVEL):
		return false
	for idx in 5:
		if not g2.submit_turn(BLIND_15[idx][0], BLIND_15[idx][1]):
			return false
	var p5 := g2.get_board_snapshot().get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	var wa5 := g2.get_board_snapshot().get_unit_by_id(2)
	var pu5 := g2.get_board_snapshot().get_unit_by_id(4)
	return (
		p5.alive and p5.coins == 2 and not pu5.alive
		and wa5.alive and wa5.pos == Vector2i(0, 2) and wa5.coins == 0 and wa5.stun_turns == 1
	)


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
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("2 / 9")
	for step: Array in OPTIMAL_12:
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
		and result.text.contains("通关") and result.text.contains("12 回合")
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 11")
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay
