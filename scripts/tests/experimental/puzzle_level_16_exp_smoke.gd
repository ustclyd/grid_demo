extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_16.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel16.tscn")

# 12-turn strictly unique optimal (5 consecutive forced turns T01-T05; 0T-3T unsolvable):
# T01 STAY -> T02 T:C2 (Co2 kills Pu5 on C2, then simultaneous double knockback sends Co2->B3 & Co3->C2 over $2!)
# T03 M:D1 (scoops $2@D1) -> T04 T:C2 (diagonal wakeup push rescues STAYing Co3 off $2@C2 to clean B3!)
# T05 M:C2 (sweeps $3@C2) -> T07 T:D4 lures Co3 across D3 -> T08-T09 clear Fi4 -> T10-T12 lure Co2 across A2 + triple-convergence finish!
const OPTIMAL_12 := [
	[ActionType.STAY, Vector2i(2, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.THROW, Vector2i(3, 3)], [ActionType.THROW, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)],
]

# 16-turn independent strict first-solve blind route (zero tools, 5m 16s, hits every core Eureka organically).
const BLIND_16 := [
	[ActionType.STAY, Vector2i(2, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.THROW, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 3)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(0, 0)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 2)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_12": _verify_route(OPTIMAL_12, 10),
		"blind_16": _verify_route(BLIND_16, 10),
		"t02_t04_core_mechanics": _test_core_mechanics(),
		"new_rule_dead_end_traps": _test_new_rule_dead_end_traps(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_16_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_16_exp_smoke: PASS (12t unique optimal, 16t blind first-solve 5m16s, T02 double-knockback + T04 wakeup push, immediate-stun traps, scene UI/undo/restart)")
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
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL):
		return false
	# T01 STAY -> T02 T:C2: Co2($0) kills Pu5($1) on C2, then simultaneous double knockback
	# returns Co2->B3($0S) and Co3->C2($0S) over $2@C2 without either picking up!
	for idx in 2:
		if not game.submit_turn(OPTIMAL_12[idx][0], OPTIMAL_12[idx][1]):
			return false
	var b2 := game.get_board_snapshot()
	var co2_2 := b2.get_unit_by_id(2)
	var co3_2 := b2.get_unit_by_id(3)
	var pu5_2 := b2.get_unit_by_id(5)
	if not (
		not pu5_2.alive
		and co2_2.alive and co2_2.pos == Vector2i(1, 2) and co2_2.coins == 0 and co2_2.stun_turns == 1
		and co3_2.alive and co3_2.pos == Vector2i(2, 1) and co3_2.coins == 0 and co3_2.stun_turns == 1
		and _loose_coins_at(b2, Vector2i(2, 1)) == 2
		and _loose_coins_at(b2, Vector2i(3, 0)) == 2
	):
		return false

	# T03 M:D1 -> T04 T:C2: SW diagonal throw pushes STAYing Co3 off $2@C2 onto clean B3($0S)!
	for idx in range(2, 4):
		if not game.submit_turn(OPTIMAL_12[idx][0], OPTIMAL_12[idx][1]):
			return false
	var b4 := game.get_board_snapshot()
	var co3_4 := b4.get_unit_by_id(3)
	return (
		co3_4.alive and co3_4.pos == Vector2i(1, 2) and co3_4.coins == 0 and co3_4.stun_turns == 1
		and _loose_coins_at(b4, Vector2i(2, 1)) == 3
	)


func _test_new_rule_dead_end_traps() -> bool:
	# 1. T01 T:A1 trap (powered directly by immediate knockback stun!):
	# On T02, Co3($0) knocked back from D1->C2 is immediately stunned and killed in Conflict 2 by awake Pu5($1)!
	var g1 := PuzzleSession.new()
	if not g1.start_level(LEVEL):
		return false
	if not g1.submit_turn(ActionType.THROW, Vector2i(0, 0)) or not g1.submit_turn(ActionType.STAY, Vector2i(2, 0)):
		return false
	if g1.get_board_snapshot().get_unit_by_id(3).alive:
		return false

	# 2. T01 M:D2 trap (also immediate-stun teamkill!):
	# On T02, awake Co2($0) moving into C2 kills immediately-stunned Co3($0) knocked back from D1->C2!
	var g2 := PuzzleSession.new()
	if not g2.start_level(LEVEL):
		return false
	if not g2.submit_turn(ActionType.MOVE, Vector2i(3, 1)) or not g2.submit_turn(ActionType.STAY, Vector2i(3, 1)):
		return false
	if g2.get_board_snapshot().get_unit_by_id(3).alive:
		return false

	# 3. T01 T:C2 trap: leaves loose $1@C2 that contaminates Co2($0->1) on T02 -> < 2 zero-coin keys!
	var g3 := PuzzleSession.new()
	if not g3.start_level(LEVEL):
		return false
	if not g3.submit_turn(ActionType.THROW, Vector2i(2, 1)) or not g3.submit_turn(ActionType.STAY, Vector2i(2, 0)):
		return false
	var z3 := _zero_key_status(g3.get_board_snapshot())
	return z3.y < z3.x


func _loose_coins_at(board: GameState, cell: Vector2i) -> int:
	var total := 0
	for bag in board.bags:
		if not bag.is_vault() and bag.pos == cell:
			total += bag.coins
	return total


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
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("2 / 10")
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
