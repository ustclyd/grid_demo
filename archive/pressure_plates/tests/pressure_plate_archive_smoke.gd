extends SceneTree

const LEVEL_14: PuzzleLevelData = preload("res://archive/pressure_plates/levels/level_14.tres")
const LEVEL_16: PuzzleLevelData = preload("res://archive/pressure_plates/levels/level_16.tres")
const LEVEL_18: PuzzleLevelData = preload("res://archive/pressure_plates/levels/level_18.tres")
const LEVEL_19: PuzzleLevelData = preload("res://archive/pressure_plates/levels/level_19.tres")

const SCENE_14: PackedScene = preload("res://archive/pressure_plates/scenes/PuzzleLevel14.tscn")
const SCENE_16: PackedScene = preload("res://archive/pressure_plates/scenes/PuzzleLevel16.tscn")
const SCENE_18: PackedScene = preload("res://archive/pressure_plates/scenes/PuzzleLevel18.tscn")
const SCENE_19: PackedScene = preload("res://archive/pressure_plates/scenes/PuzzleLevel19.tscn")

const L14_OPTIMAL := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)],
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(3, 1)],
	[ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(3, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(0, 3)],
]
const L16_OPTIMAL := [
	[ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)],
	[ActionType.STAY, Vector2i(1, 0)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(3, 2)],
	[ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(0, 3)],
]
const L18_OPTIMAL := [
	[ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)],
	[ActionType.MOVE, Vector2i(3, 3)], [ActionType.THROW, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)],
	[ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(0, 3)],
]
const L19_OPTIMAL := [
	[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 0)],
	[ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 1)],
	[ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(3, 0)], [ActionType.THROW, Vector2i(2, 1)],
	[ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(1, 2)],
	[ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 3)],
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var checks := {
		"l14_scene": await _test_scene(SCENE_14, LEVEL_14, L14_OPTIMAL),
		"l16_scene": await _test_scene(SCENE_16, LEVEL_16, L16_OPTIMAL),
		"l18_scene": await _test_scene(SCENE_18, LEVEL_18, L18_OPTIMAL),
		"l19_scene": await _test_scene(SCENE_19, LEVEL_19, L19_OPTIMAL),
	}
	var all_pass := true
	for key in checks:
		if not checks[key]:
			all_pass = false
			push_error("pressure_plate_archive_smoke FAIL: %s" % key)
	if all_pass:
		print("pressure_plate_archive_smoke: PASS (archived pressure-plate levels 14/16/18/19 intact)")
	quit(0 if all_pass else 1)


func _test_scene(scene_res: PackedScene, level: PuzzleLevelData, route: Array) -> bool:
	var view := scene_res.instantiate()
	root.add_child(view)
	await process_frame
	var title: Label = view.get_node("%Title")
	var board: PuzzleBoardView = view.get_node("%Board")
	var status: Label = view.get_node("%Status")
	var stay: Button = view.get_node("%Stay")
	var submit: Button = view.get_node("%Submit")
	var result: Label = view.get_node("%Result")
	var okay := title.text == level.title and status.text.contains("回合 0")
	for step: Array in route:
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
		submit.pressed.emit()
	okay = okay and submit.disabled and result.visible and result.text.contains("压板全开")
	view.queue_free()
	await process_frame
	return okay
