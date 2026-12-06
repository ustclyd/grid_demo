extends SceneTree

const CASES := [
	{
		"num": 35,
		"level": "res://levels/experimental/level_35.tres",
		"scene": "res://scenes/experimental/PuzzleLevel35.tscn",
		"target": 13,
		"opt": "T:C3 STAY T:C3 M:C1 M:B1 M:C1 STAY T:C2 T:C3 M:C2 T:C3 M:B2 STAY M:C3 STAY",
		"blind": "T:C3 STAY T:C3 M:C1 M:B1 M:C1 STAY M:D2 T:C3 M:C3 M:D2 M:C1 M:D1 M:D2 M:D3 M:C3 M:B2 M:B1 STAY T:C2 M:C2 STAY",
	},
	{
		"num": 36,
		"level": "res://levels/experimental/level_36.tres",
		"scene": "res://scenes/experimental/PuzzleLevel36.tscn",
		"target": 14,
		"opt": "M:B2 M:C1 T:C3 M:C2 T:C3 T:B3 T:C3 STAY M:B2 M:A3 M:A2 M:B2 T:B3 M:B3 STAY M:C3 M:D2 M:C1 STAY",
		"blind": "M:B2 M:C1 T:C3 M:C2 T:C3 T:B3 T:C3 M:C1 M:B2 M:A3 M:A2 M:B2 STAY M:C3 M:D2 M:C2 STAY T:B3 M:B3 STAY",
	},
]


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


func _verify_mechanics_l35(lvl: PuzzleLevelData) -> bool:
	# Verify L35 optimal path core Scheme B moments:
	# - T8 T:C2 pushes E2(C2) -> C3(stun=1)
	# - T9 T:C3 pushes ALREADY-STUNNED E2(C3) -> C4(stun=1) (Scheme B native double-stun-push!)
	# - T11 T:C3 lets E4(B4, 0c) assassinate returning E2 on C3 and bounce back to B4(0c, stun=1) while E5 opens B3!
	var game := PuzzleSession.new()
	if not game.start_level(lvl):
		return false
	var steps := _parse_route(CASES[0]["opt"])
	for index in range(11):
		var step: Array = steps[index]
		var tgt: Vector2i = step[1]
		if step[0] == ActionType.STAY:
			tgt = game.get_board_snapshot().get_unit_by_id(PuzzleLevelData.PLAYER_ID).pos
		if not game.submit_turn(step[0], tgt):
			return false
		var b := game.get_board_snapshot()
		if index == 7:
			var e2 := b.get_unit_by_id(2)
			if e2 == null or not e2.alive or e2.pos != Vector2i(2, 2) or e2.stun_turns != 1:
				push_error("L35 T8 expected E2 stunned at C3")
				return false
		elif index == 8:
			var e2 := b.get_unit_by_id(2)
			if e2 == null or not e2.alive or e2.pos != Vector2i(2, 3) or e2.stun_turns != 1:
				push_error("L35 T9 expected Scheme B double-stun-push E2 to C4")
				return false
		elif index == 10:
			var e2 := b.get_unit_by_id(2)
			var e4 := b.get_unit_by_id(4)
			var e5 := b.get_unit_by_id(5)
			if e2.alive or not e4.alive or e4.pos != Vector2i(1, 3) or e4.coins != 0 or e4.stun_turns != 1 or e5.coins != 1:
				push_error("L35 T11 expected E4 assassinate E2 on C3, bounce to B4(0c,S), and E5 open B3")
				return false
	return true


func _verify_mechanics_l36(lvl: PuzzleLevelData) -> bool:
	# Verify L36 optimal path core moments:
	# - T1 M:B2 kills AimedThrower E2 via E5 while both Pursuers E4/E5 bounce back stunned at 0c
	# - T8 STAY lets returning FixedThrower E3 reload at B3 to 2c
	# - T9 M:B2 lets reloaded E3 automatically shoot C3 to bounce E4 back to B4(0c, stun=1) while player crosses col B
	var game := PuzzleSession.new()
	if not game.start_level(lvl):
		return false
	var steps := _parse_route(CASES[1]["opt"])
	for index in range(9):
		var step: Array = steps[index]
		var tgt: Vector2i = step[1]
		if step[0] == ActionType.STAY:
			tgt = game.get_board_snapshot().get_unit_by_id(PuzzleLevelData.PLAYER_ID).pos
		if not game.submit_turn(step[0], tgt):
			return false
		var b := game.get_board_snapshot()
		if index == 0:
			var e2 := b.get_unit_by_id(2)
			var e4 := b.get_unit_by_id(4)
			var e5 := b.get_unit_by_id(5)
			if e2.alive or e4.pos != Vector2i(1, 3) or e4.coins != 0 or e4.stun_turns != 1 or e5.pos != Vector2i(3, 2) or e5.coins != 0 or e5.stun_turns != 1:
				push_error("L36 T1 expected E2 dead and E4/E5 both bounced stunned with 0c")
				return false
		elif index == 7:
			var e3 := b.get_unit_by_id(3)
			if not e3.alive or e3.pos != Vector2i(1, 2) or e3.coins != 2:
				push_error("L36 T8 expected E3 reloaded at B3 with 2c")
				return false
		elif index == 8:
			var e3 := b.get_unit_by_id(3)
			var e4 := b.get_unit_by_id(4)
			if e3.coins != 1 or e4.pos != Vector2i(1, 3) or e4.coins != 0 or e4.stun_turns != 1:
				push_error("L36 T9 expected reloaded E3 to fire C3 and bounce E4 back to B4(0c,S)")
				return false
	return true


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
	var all_pass := true
	for c in CASES:
		var lvl: PuzzleLevelData = load(c["level"])
		var scn: PackedScene = load(c["scene"])
		var ok := lvl != null and scn != null and lvl.validation_error().is_empty()
		ok = ok and _verify_route(lvl, c["opt"], c["target"])
		ok = ok and _verify_route(lvl, c["blind"], c["target"])
		if c["num"] == 35:
			ok = ok and _verify_mechanics_l35(lvl)
		elif c["num"] == 36:
			ok = ok and _verify_mechanics_l36(lvl)
		ok = ok and await _test_scene(lvl, scn, c["opt"])
		if not ok:
			all_pass = false
			push_error("puzzle_levels_35_to_36_exp_smoke FAIL: level %d" % c["num"])
	if all_pass:
		print("puzzle_levels_35_to_36_exp_smoke: PASS (2 / 2 zero-CoinCollector Scheme B levels verified: data, optimal & blind routes, core mechanics, scene UI/undo/restart)")
	quit(0 if all_pass else 1)
