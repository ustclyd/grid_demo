extends SceneTree

const LEVEL: PuzzleLevelData = preload("res://levels/experimental/level_17.tres")
const SCENE: PackedScene = preload("res://scenes/experimental/PuzzleLevel17.tscn")

# 18-turn optimal (x16 optimal routes under Scheme B; 0T-5T strictly unsolvable):
# T01 STAY -> T02 M:B3 (E4 suicides into throwing E2@B2, reloading E2 to $3!) -> T03 M:C3 -> T04 T:C4 (double-stun sync + buried bag)
# -> T05 M:D4 (sweeps $4@D4) -> T06 T:C4 (pushes STAYing E1 off own bag to B4 while occluding E3!) -> T07 M:C4
# -> T09-T11 E4-bait pass-through D4 -> T13-T16 displace E2 & pass-through C1 -> T17 T:B2 new-rule Stun-Dunk on B1 -> T18 M:B2 double-kill!
const OPTIMAL_18 := [
	[ActionType.STAY, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 3)], [ActionType.THROW, Vector2i(4, 3)],
	[ActionType.MOVE, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(3, 3)],
	[ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)],
]

# 22-turn legacy blind route (still valid under Scheme B).
const BLIND_22 := [
	[ActionType.STAY, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(4, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(4, 3)],
	[ActionType.MOVE, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(4, 2)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(1, 0)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.STAY, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.STAY, Vector2i(3, 2)],
]

# 32-turn Scheme B zero-tool first-solve blind route (13m 04s; exploits T04 pushing pre-stunned E1 onto D4 to occlude E3).
const BLIND_32_SCHEME_B := [
	[ActionType.STAY, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.THROW, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(3, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.THROW, Vector2i(0, 3)], [ActionType.THROW, Vector2i(1, 3)],
	[ActionType.STAY, Vector2i(2, 3)], [ActionType.THROW, Vector2i(1, 3)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(0, 3)],
	[ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(0, 0)],
	[ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)],
	[ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(3, 0)],
	[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(1, 1)],
	[ActionType.STAY, Vector2i(1, 1)], [ActionType.STAY, Vector2i(1, 1)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"valid_data": LEVEL.validation_error().is_empty(),
		"optimal_18": _verify_route(OPTIMAL_18, 9),
		"blind_22": _verify_route(BLIND_22, 9),
		"blind_32_scheme_b": _verify_route(BLIND_32_SCHEME_B, 9),
		"core_mechanics_reload_push_dunk": _test_core_mechanics(),
		"dead_end_traps": _test_dead_end_traps(),
		"scene_replay_undo_restart": await _test_scene(),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_level_17_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_level_17_exp_smoke: PASS (18t x16 optimal, 22t legacy + 32t Scheme B blind 13m04s, T02 reload + T04/T06 own-bag push + T17 stun-dunk, dead-end traps, scene UI/undo/restart)")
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

	# T01 STAY -> T02 M:B3: E4($2) suicides into throwing E2@B2($1), reloading E2 to $3!
	# Simultaneously E2's D4 bag bounces E3($0) back to D3($0, stun=1).
	for idx in 2:
		if not game.submit_turn(OPTIMAL_18[idx][0], OPTIMAL_18[idx][1]):
			return false
	var b2 := game.get_board_snapshot()
	var e2_2 := b2.get_unit_by_id(3)
	var e3_2 := b2.get_unit_by_id(4)
	var e4_2 := b2.get_unit_by_id(5)
	if not (
		not e4_2.alive
		and e2_2.alive and e2_2.pos == Vector2i(1, 1) and e2_2.coins == 3 and e2_2.stun_turns == 0
		and e3_2.alive and e3_2.pos == Vector2i(3, 2) and e3_2.coins == 0 and e3_2.stun_turns == 1
		and _loose_coins_at(b2, Vector2i(3, 3)) == 2
	):
		return false

	# T03 M:C3 -> T04 T:C4: E1@C4 re-stunned over $1@C4 while E2's 4th shot stuns E3@D3 over $4@D4.
	for idx in range(2, 4):
		if not game.submit_turn(OPTIMAL_18[idx][0], OPTIMAL_18[idx][1]):
			return false
	var b4 := game.get_board_snapshot()
	var e1_4 := b4.get_unit_by_id(2)
	var e3_4 := b4.get_unit_by_id(4)
	if not (
		e1_4.alive and e1_4.pos == Vector2i(2, 3) and e1_4.coins == 0 and e1_4.stun_turns == 1
		and e3_4.alive and e3_4.pos == Vector2i(3, 2) and e3_4.coins == 0 and e3_4.stun_turns == 1
		and _loose_coins_at(b4, Vector2i(2, 3)) == 1
		and _loose_coins_at(b4, Vector2i(3, 3)) == 4
	):
		return false

	# T05 M:D4 -> T06 T:C4: P pushes STAYing E1 off own $1@C4 west to B4($0, stun=1), while E1 occluded C4 from E3!
	for idx in range(4, 6):
		if not game.submit_turn(OPTIMAL_18[idx][0], OPTIMAL_18[idx][1]):
			return false
	var b6 := game.get_board_snapshot()
	var e1_6 := b6.get_unit_by_id(2)
	var e3_6 := b6.get_unit_by_id(4)
	if not (
		e1_6.alive and e1_6.pos == Vector2i(1, 3) and e1_6.coins == 0 and e1_6.stun_turns == 1
		and e3_6.alive and e3_6.pos == Vector2i(3, 1) and e3_6.coins == 0 and e3_6.stun_turns == 0
		and _loose_coins_at(b6, Vector2i(2, 3)) == 3
	):
		return false

	# Advance to T17 T:B2: New-rule Stun-Dunk — E2@B2($1) pushed north into B1 (immediately stunned) is killed by awake E3@B1($1->$2)!
	for idx in range(6, 17):
		if not game.submit_turn(OPTIMAL_18[idx][0], OPTIMAL_18[idx][1]):
			return false
	var b17 := game.get_board_snapshot()
	var e2_17 := b17.get_unit_by_id(3)
	var e3_17 := b17.get_unit_by_id(4)
	return (
		not e2_17.alive
		and e3_17.alive and e3_17.pos == Vector2i(1, 0) and e3_17.coins == 2
	)


func _test_dead_end_traps() -> bool:
	# 1. T01 T:C2 trap: T02 E1 and E3 collide on C2 -> E1 dies, leaving fewer $0 units than $0 vaults!
	var g1 := PuzzleSession.new()
	if not g1.start_level(LEVEL):
		return false
	if not g1.submit_turn(ActionType.THROW, Vector2i(2, 1)) or not g1.submit_turn(ActionType.STAY, Vector2i(0, 1)):
		return false
	var z1 := _zero_key_status(g1.get_board_snapshot())
	if not (not g1.get_board_snapshot().get_unit_by_id(2).alive and z1.y < z1.x):
		return false

	# 2. T01 M:B2 sneak-kill trap: kills E2 on T01 via entry-coin tiebreak ($2/$2 < $2/$3),
	#    but on T02 without E2 covering D4, E3 eats $1@D4 (leaving too few $0 units for C1+D4).
	var g2 := PuzzleSession.new()
	if not g2.start_level(LEVEL):
		return false
	if not g2.submit_turn(ActionType.MOVE, Vector2i(1, 1)) or not g2.submit_turn(ActionType.STAY, Vector2i(1, 1)):
		return false
	var b2 := g2.get_board_snapshot()
	var z2 := _zero_key_status(b2)
	return not b2.get_unit_by_id(3).alive and z2.y < z2.x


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
	var okay := title.text == LEVEL.title and first_status.contains("回合 0") and first_status.contains("2 / 9")
	for step: Array in OPTIMAL_18:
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
		and result.text.contains("通关") and result.text.contains("18 回合")
		and result.text.contains("达到最优回合数") and not undo.disabled
	)
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 17")
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay
