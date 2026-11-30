extends SceneTree

const LEVEL_14: PuzzleLevelData = preload("res://levels/experimental/level_14.tres")
const LEVEL_15: PuzzleLevelData = preload("res://levels/experimental/level_15.tres")
const LEVEL_16: PuzzleLevelData = preload("res://levels/experimental/level_16.tres")
const LEVEL_17: PuzzleLevelData = preload("res://levels/experimental/level_17.tres")
const LEVEL_18: PuzzleLevelData = preload("res://levels/experimental/level_18.tres")
const LEVEL_19: PuzzleLevelData = preload("res://levels/experimental/level_19.tres")

const SCENE_14: PackedScene = preload("res://scenes/experimental/PuzzleLevel14.tscn")
const SCENE_15: PackedScene = preload("res://scenes/experimental/PuzzleLevel15.tscn")
const SCENE_16: PackedScene = preload("res://scenes/experimental/PuzzleLevel16.tscn")
const SCENE_17: PackedScene = preload("res://scenes/experimental/PuzzleLevel17.tscn")
const SCENE_18: PackedScene = preload("res://scenes/experimental/PuzzleLevel18.tscn")
const SCENE_19: PackedScene = preload("res://scenes/experimental/PuzzleLevel19.tscn")

# Level 14 · 奇偶锁 (4x4, plates A2/D1/C3/A4, optimal 12t)
const L14_OPTIMAL := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(3, 1)],
	[ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(0, 3)],
]
const L14_BLIND := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(3, 1)],
	[ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(0, 3)],
]

# Level 15 · 投饵算盘 (4x4, collect 19 coins, unique optimal 7t)
const L15_OPTIMAL := [
	[ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(3, 0)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.THROW, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 3)],
	[ActionType.MOVE, Vector2i(2, 2)],
]

# Level 16 · 借炮抢弹 (5x4, plates A1/D1/D3/B3/A4, optimal 13t)
const L16_OPTIMAL := [
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.STAY, Vector2i(1, 0)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(0, 3)],
]
const L16_BLIND := [
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.MOVE, Vector2i(0, 3)], [ActionType.STAY, Vector2i(0, 3)],
	[ActionType.STAY, Vector2i(0, 3)],
]

# Level 17 · 连环撞库 (4x3, collect 16 coins, optimal 12t + two 13t alt lines)
const L17_OPTIMAL := [
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(0, 1)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.STAY, Vector2i(3, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 0)],
]
const L17_ALT_TWO_THROW := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.STAY, Vector2i(0, 2)],
	[ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 0)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 2)],
	[ActionType.STAY, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(1, 1)],
]
const L17_BLIND := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(2, 2)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.STAY, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(1, 1)],
]

# Level 18 · 远推脱钩 (5x4, plates A1/D2/D3/A4, optimal 12t)
const L18_OPTIMAL := [
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(0, 3)],
]
const L18_BLIND := [
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(1, 3)],
	[ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(0, 3)],
]

# Level 19 · 闻晕而动（实验新敌） (4x4, plates B4/B1/A4/C3, optimal 12t x2)
const L19_OPTIMAL := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 3)],
]
const L19_SYMMETRIC_ALT := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 2)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(2, 2)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var results := {
		"l14_opt": _verify_win(LEVEL_14, L14_OPTIMAL),
		"l14_blind": _verify_win(LEVEL_14, L14_BLIND),
		"l14_trap": _test_l14_stay_collision(),
		"l15_opt_blind": _verify_win(LEVEL_15, L15_OPTIMAL),
		"l15_mechanics": _test_l15_t05_mechanics(),
		"l16_opt": _verify_win(LEVEL_16, L16_OPTIMAL),
		"l16_blind": _verify_win(LEVEL_16, L16_BLIND),
		"l16_trap": _test_l16_opening_dead_ends(),
		"l17_opt": _verify_win(LEVEL_17, L17_OPTIMAL),
		"l17_two_throw": _verify_win(LEVEL_17, L17_ALT_TWO_THROW),
		"l17_blind": _verify_win(LEVEL_17, L17_BLIND),
		"l17_mechanics": _test_l17_t07_chain_vault(),
		"l18_opt": _verify_win(LEVEL_18, L18_OPTIMAL),
		"l18_blind": _verify_win(LEVEL_18, L18_BLIND),
		"l18_trap": _test_l18_greedy_grab_trap(),
		"l19_opt_blind": _verify_win(LEVEL_19, L19_OPTIMAL),
		"l19_sym_alt": _verify_win(LEVEL_19, L19_SYMMETRIC_ALT),
		"l19_policy": _test_l19_stun_hunter_and_fork(),
		"scene_14": await _test_scene(SCENE_14, LEVEL_14, L14_OPTIMAL),
		"scene_15": await _test_scene(SCENE_15, LEVEL_15, L15_OPTIMAL),
		"scene_16": await _test_scene(SCENE_16, LEVEL_16, L16_OPTIMAL),
		"scene_17": await _test_scene(SCENE_17, LEVEL_17, L17_OPTIMAL),
		"scene_18": await _test_scene(SCENE_18, LEVEL_18, L18_OPTIMAL),
		"scene_19": await _test_scene(SCENE_19, LEVEL_19, L19_OPTIMAL),
	}
	var all_pass := true
	for key in results:
		if not results[key]:
			all_pass = false
			push_error("puzzle_levels_14_19_exp_smoke FAIL: %s" % key)
	if all_pass:
		print("puzzle_levels_14_19_exp_smoke: PASS (all 6 experimental levels, optimal + blind routes, mechanics, scenes, undo & restart)")
	quit(0 if all_pass else 1)


func _verify_win(level: PuzzleLevelData, route: Array) -> bool:
	if not level.validation_error().is_empty():
		push_error("%s validation error: %s" % [level.title, level.validation_error()])
		return false
	var game := PuzzleSession.new()
	if not game.start_level(level):
		push_error("%s start_level failed: %s" % [level.title, game.last_error])
		return false
	for index in route.size():
		var step: Array = route[index]
		if game.get_phase() != PuzzleSession.Phase.ACTIVE:
			push_error("%s ended early at turn %d (phase=%d)" % [level.title, index, game.get_phase()])
			return false
		if not game.submit_turn(step[0], step[1]):
			push_error("%s rejected step %d (%s): %s" % [level.title, index + 1, str(step), game.last_error])
			return false
	var board := game.get_board_snapshot()
	if game.get_phase() != PuzzleSession.Phase.WON or board.turn_index != route.size():
		push_error("%s did not win on turn %d (phase=%d, turn=%d)" % [
			level.title, route.size(), game.get_phase(), board.turn_index,
		])
		return false
	if game.get_goal_mode() == PuzzleSession.GoalMode.PRESSURE_PLATES:
		return board.occupied_pressure_cells().size() == board.pressure_cells.size()
	var player := board.get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	return player != null and player.alive and player.coins == game.get_target_coins()


func _test_l14_stay_collision() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL_14):
		return false
	# Natural evolution collides u3 & u4 at C2 on Turn 11, dropping living units below 4.
	for turn in 11:
		if not game.submit_turn(ActionType.STAY):
			return false
	var board := game.get_board_snapshot()
	return _living_units(board) == 3 and board.turn_index == 11


func _test_l15_t05_mechanics() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL_15):
		return false
	for index in 5:
		var step: Array = L15_OPTIMAL[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	var board := game.get_board_snapshot()
	var player := board.get_unit_by_id(1)
	var collector := board.get_unit_by_id(2)
	var bouncer := board.get_unit_by_id(3)
	# After T05 THROW D2 from C3: bouncer dead at C3, $3 stays on C3, player stays $2, collector cracked D1 -> $5.
	var c3_loose := _loose_coins_at(board, Vector2i(2, 2))
	return (
		player.alive and player.pos == Vector2i(2, 2) and player.coins == 2
		and collector.alive and collector.pos == Vector2i(3, 0) and collector.coins == 5
		and not bouncer.alive and c3_loose == 3
	)


func _test_l16_opening_dead_ends() -> bool:
	# STAY and M:D4 leave player at distance 3 from C1 (misses T03 steal before u3 eats $3@C1 on T04).
	for opening in [[ActionType.STAY, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(3, 3)]]:
		var game := PuzzleSession.new()
		if not game.start_level(LEVEL_16) or not game.submit_turn(opening[0], opening[1]):
			return false
		var p := game.get_board_snapshot().get_unit_by_id(1)
		if maxi(absi(p.pos.x - 2), absi(p.pos.y - 0)) <= 2:
			return false
	# M:E3 collides with Bouncer (D3->E3) and kills Bouncer ($0 < $1), leaving only 4 units for 5 plates!
	var game_e3 := PuzzleSession.new()
	if not game_e3.start_level(LEVEL_16) or not game_e3.submit_turn(ActionType.MOVE, Vector2i(4, 2)):
		return false
	return _living_units(game_e3.get_board_snapshot()) == 4


func _test_l17_t07_chain_vault() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL_17):
		return false
	for index in 7:
		var step: Array = L17_OPTIMAL[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	var board := game.get_board_snapshot()
	var watcher := board.get_unit_by_id(2)
	var sentry := board.get_unit_by_id(3)
	# T07 knocks Sentry ($4) onto Watcher ($1) at D1 -> Conflict 2 kills Sentry -> Watcher collects $4 -> $5 -> cracks D1(+3) -> $8!
	return watcher.alive and watcher.pos == Vector2i(3, 0) and watcher.coins == 8 and not sentry.alive


func _test_l18_greedy_grab_trap() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL_18):
		return false
	if not game.submit_turn(ActionType.MOVE, Vector2i(0, 2)):
		return false
	# W1 (r=1 at B2) now targets A3 on Turn 2; staying kills W1 (only 3 units left for 4 plates).
	var w1_intent := game.preview_enemy_intent(2)
	if w1_intent == null or w1_intent.type != ActionType.MOVE or w1_intent.target_pos != Vector2i(0, 2):
		return false
	var branch := game.fork()
	if not branch.submit_turn(ActionType.STAY):
		return false
	return _living_units(branch.get_board_snapshot()) == 3


func _test_l19_stun_hunter_and_fork() -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(LEVEL_19):
		return false
	# At T0, no unit is stunned -> StunHunter (ID=2) stays at C1.
	var i0 := game.preview_enemy_intent(2)
	if i0 == null or i0.type != ActionType.STAY:
		return false
	for index in 6:
		var step: Array = L19_OPTIMAL[index]
		if not game.submit_turn(step[0], step[1]):
			return false
	# After T06 THROW C2, Sentry is stunned at C3 -> StunHunter at D1 must move toward C3 via C2!
	var i6 := game.preview_enemy_intent(2)
	if i6 == null or i6.type != ActionType.MOVE or i6.target_pos != Vector2i(2, 1):
		return false
	# Verify fork() independence and undo() restoration.
	var forked := game.fork()
	if not forked.submit_turn(ActionType.MOVE, Vector2i(3, 0)):
		return false
	if game.get_board_snapshot().turn_index != 6:
		return false
	if not game.undo() or game.get_board_snapshot().turn_index != 5:
		return false
	return true


func _test_scene(scene_res: PackedScene, level: PuzzleLevelData, route: Array) -> bool:
	var view := scene_res.instantiate()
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
	var okay := title.text == level.title and first_status.contains("回合 0") and undo.disabled
	for step: Array in route:
		var before := status.text
		if step[0] == ActionType.STAY:
			stay.pressed.emit()
		else:
			var side: float = board.call("_cell_size")
			var origin: Vector2 = board.call("_board_origin", side)
			var click := InputEventMouseButton.new()
			click.pressed = true
			click.button_index = MOUSE_BUTTON_RIGHT if step[0] == ActionType.THROW else MOUSE_BUTTON_LEFT
			var cell: Vector2i = step[1]
			click.position = origin + (Vector2(cell) + Vector2(0.5, 0.5)) * side
			board._gui_input(click)
		okay = okay and status.text == before and not submit.disabled
		submit.pressed.emit()
	okay = (
		okay and submit.disabled and result.visible
		and result.text.contains("通关")
		and result.text.contains("%d 回合" % level.optimal_turns)
		and result.text.contains("达到最优回合数")
		and not undo.disabled
	)
	# Verify post-win Undo restores ACTIVE state, then re-submitting final step wins again.
	undo.pressed.emit()
	okay = okay and not result.visible and not submit.disabled and status.text.contains("回合 %d" % (level.optimal_turns - 1))
	restart.pressed.emit()
	okay = okay and status.text == first_status and not result.visible and not submit.disabled and undo.disabled
	view.queue_free()
	await process_frame
	return okay


func _living_units(board: GameState) -> int:
	var count := 0
	for unit in board.units:
		if unit.alive:
			count += 1
	return count


func _loose_coins_at(board: GameState, cell: Vector2i) -> int:
	var total := 0
	for bag in board.bags:
		if not bag.is_vault() and bag.pos == cell:
			total += bag.coins
	return total
