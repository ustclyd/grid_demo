extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_31.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel31.tscn")

# 16-turn BFS optimal (x6, OLD RULE UNSOLVABLE 0t, 0T-5T unsolvable, 12-turn tight spine, Zero wall-stun):
# T05 M:C1 swap-ricochet instant-stun kills Pursuer -> T13 double vault opening (A3+A2) -> T15 T:B3 triple-convergence stun-dunk!
const OPTIMAL_16 := [
	[ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(0, 3)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 3)],
	[ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)],
]

# 18-turn independent zero-tool blind first-solve (12m 03s, Tier B benchmark):
# T03 M:C1 swap-ricochet instant-stun kills Pursuer -> T13 simultaneous double vault opening -> T15 T:B3 borrow-knife double-kill!
const BLIND_18 := [
	[ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(0, 3)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.STAY, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(1, 3)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_16": _verify_route(OPTIMAL_16, 9),
		"blind_18": _verify_route(BLIND_18, 9),
		"new_rule_ricochet_and_double_vault": _test_core_mechanics(),
		"opening_dead_ends": _test_opening_dead_ends(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_31_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_31_exp_smoke: PASS (16t x6 optimal, 18t blind 12m03s, new-rule ricochet kill + simultaneous double vault, opening dead ends, scene UI/undo/restart)")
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
	# 1. T03 M:C1 in BLIND_18 swaps P<->Pursuer while AimedThrower@B3 shoots B1 -> Pursuer bounces back to C1 immediately stunned and dies to awake P!
	var g := PuzzleSession.new()
	if not g.start_level(LEVEL):
		return false
	for idx in 3:
		if not g.submit_turn(BLIND_18[idx][0], BLIND_18[idx][1]):
			return false
	var b3 := g.get_board_snapshot()
	if not (b3.get_unit_by_id(1).alive and b3.get_unit_by_id(1).pos == Vector2i(2, 0) and b3.get_unit_by_id(1).coins == 3 and not b3.get_unit_by_id(5).alive):
		return false

	# 2. T13 opens BOTH remaining vaults (A3 and A2) simultaneously!
	for idx in range(3, 12):
		if not g.submit_turn(BLIND_18[idx][0], BLIND_18[idx][1]):
			return false
	if _vault_count(g.get_board_snapshot()) != 2:
		return false
	if not g.submit_turn(BLIND_18[12][0], BLIND_18[12][1]):
		return false
	var b13 := g.get_board_snapshot()
	return _vault_count(b13) == 0 and b13.get_unit_by_id(2).coins == 2 and b13.get_unit_by_id(4).coins == 1


func _test_opening_dead_ends() -> bool:
	# T01 STAY leaves no loose coins -> T02 Co1(C3->B3) walks into AimedThrower@B3 and dies, breaking zero-key conservation!
	var g := PuzzleSession.new()
	if not g.start_level(LEVEL):
		return false
	if not g.submit_turn(ActionType.STAY, Vector2i(2, 0)) or not g.submit_turn(ActionType.STAY, Vector2i(2, 0)):
		return false
	return not g.get_board_snapshot().get_unit_by_id(2).alive


func _vault_count(board: GameState) -> int:
	var n := 0
	for bag in board.bags:
		if bag.is_vault():
			n += 1
	return n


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
	for step: Array in OPTIMAL_16:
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
		and result.text.contains("通关") and result.text.contains("16 回合")
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 15")
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay
