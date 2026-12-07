extends SceneTree

const LEVEL_PATH := "res://levels/experimental/level_43.tres"
const SCENE_PATH := "res://scenes/experimental/PuzzleLevel43.tscn"
const TARGET_COINS := 11
const OPTIMAL_SEQ := "T:D2 M:E2 M:E3 M:D4 M:C3 M:C2 M:C3 M:C2 M:C1 M:C2 STAY T:A4 T:D2 STAY T:B3 M:D2 M:C3"
const BLIND_SEQ := "T:D2 M:E2 M:E3 M:D4 M:C3 M:C2 M:C3 M:C2 M:C1 M:D1 STAY T:D2 M:D2 STAY M:C3 M:C4 STAY STAY T:A4 M:B4 T:A4 M:A3 M:A4 M:B4 M:C3 T:B3 M:B3 T:A3 M:A3"


func _initialize() -> void:
	_run.call_deferred()


func _parse_route(seq: String) -> Array:
	var out: Array = []
	for tok in seq.split(" ", false):
		if tok == "STAY":
			out.append([ActionType.STAY, Vector2i(-1, -1)])
		else:
			var kind := ActionType.MOVE if tok.begins_with("M:") else ActionType.THROW
			var cell := tok.substr(2)
			var x := "ABCDE".find(cell.substr(0, 1))
			var y := int(cell.substr(1)) - 1
			out.append([kind, Vector2i(x, y)])
	return out


func _verify_route(lvl: PuzzleLevelData, seq: String, target_coins: int) -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(lvl) or game.get_target_coins() != target_coins:
		return false
	var steps := _parse_route(seq)
	for index in steps.size():
		var step: Array = steps[index]
		var tgt: Vector2i = step[1]
		if step[0] == ActionType.STAY:
			tgt = game.get_board_snapshot().get_unit_by_id(PuzzleLevelData.PLAYER_ID).pos
		if game.get_phase() != PuzzleSession.Phase.ACTIVE or not game.submit_turn(step[0], tgt):
			push_error("L%s step %d (%s) failed: %s" % [lvl.title, index + 1, str(step), game.last_error])
			return false
	var board := game.get_board_snapshot()
	var player := board.get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	return (
		game.get_phase() == PuzzleSession.Phase.WON
		and board.turn_index == steps.size()
		and player != null and player.alive and player.coins == target_coins
	)


func _test_scene(lvl: PuzzleLevelData, packed: PackedScene, opt_seq: String) -> bool:
	var view := packed.instantiate()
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
	var steps := _parse_route(opt_seq)
	var okay := title.text == lvl.title and first_status.contains("回合 0")
	for step: Array in steps:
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
		and result.text.contains("通关") and result.text.contains("%d 回合" % steps.size())
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay


func _run() -> void:
	var lvl: PuzzleLevelData = load(LEVEL_PATH)
	var scn: PackedScene = load(SCENE_PATH)
	var ok := lvl != null and scn != null and lvl.validation_error().is_empty()
	ok = ok and _verify_route(lvl, OPTIMAL_SEQ, TARGET_COINS)
	ok = ok and _verify_route(lvl, BLIND_SEQ, TARGET_COINS)
	ok = ok and await _test_scene(lvl, scn, OPTIMAL_SEQ)
	if ok:
		print("puzzle_level_43_exp_smoke: PASS (level 43 verified: data, 17t optimal & 29t blind routes, scene UI/undo/restart)")
	else:
		push_error("puzzle_level_43_exp_smoke: FAIL")
	quit(0 if ok else 1)
