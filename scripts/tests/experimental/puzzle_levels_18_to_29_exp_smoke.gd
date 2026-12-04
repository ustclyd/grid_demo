extends SceneTree

# Batch smoke test for all 12 iterative playtest levels (18-29) from the Level 17 campaign.
# Verifies for every level: validation_error(), optimal route win, blind route win (when recorded),
# and live scene instantiation + first-turn UI submit / undo / restart.

const CASES := [
	{
		"num": 18,
		"level_path": "res://levels/experimental/level_18.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel18.tscn",
		"target_coins": 10,
		"optimal_route": [[ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(3, 1)], [ActionType.THROW, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(1, 3)]],
		"blind_route": [],
	},
	{
		"num": 19,
		"level_path": "res://levels/experimental/level_19.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel19.tscn",
		"target_coins": 9,
		"optimal_route": [[ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 1)]],
		"blind_route": [],
	},
	{
		"num": 20,
		"level_path": "res://levels/experimental/level_20.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel20.tscn",
		"target_coins": 8,
		"optimal_route": [[ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 3)], [ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)]],
		"blind_route": [[ActionType.MOVE, Vector2i(3, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 0)]],
	},
	{
		"num": 21,
		"level_path": "res://levels/experimental/level_21.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel21.tscn",
		"target_coins": 11,
		"optimal_route": [[ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 1)]],
		"blind_route": [[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(3, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(0, 0)]],
	},
	{
		"num": 22,
		"level_path": "res://levels/experimental/level_22.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel22.tscn",
		"target_coins": 9,
		"optimal_route": [[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.THROW, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 2)]],
		"blind_route": [[ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(0, 2)]],
	},
	{
		"num": 23,
		"level_path": "res://levels/experimental/level_23.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel23.tscn",
		"target_coins": 8,
		"optimal_route": [[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(2, 3)]],
		"blind_route": [[ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(2, 3)]],
	},
	{
		"num": 24,
		"level_path": "res://levels/experimental/level_24.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel24.tscn",
		"target_coins": 8,
		"optimal_route": [[ActionType.THROW, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(0, 2)], [ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(0, 1)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)]],
		"blind_route": [[ActionType.THROW, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.THROW, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.STAY, Vector2i(-1, -1)]],
	},
	{
		"num": 25,
		"level_path": "res://levels/experimental/level_25.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel25.tscn",
		"target_coins": 8,
		"optimal_route": [[ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.THROW, Vector2i(4, 0)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.STAY, Vector2i(-1, -1)]],
		"blind_route": [[ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.THROW, Vector2i(4, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.STAY, Vector2i(-1, -1)]],
	},
	{
		"num": 26,
		"level_path": "res://levels/experimental/level_26.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel26.tscn",
		"target_coins": 9,
		"optimal_route": [[ActionType.THROW, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 1)], [ActionType.MOVE, Vector2i(4, 0)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.STAY, Vector2i(-1, -1)]],
		"blind_route": [[ActionType.THROW, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 1)], [ActionType.MOVE, Vector2i(4, 0)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 1)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 3)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.STAY, Vector2i(-1, -1)]],
	},
	{
		"num": 27,
		"level_path": "res://levels/experimental/level_27.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel27.tscn",
		"target_coins": 8,
		"optimal_route": [[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.THROW, Vector2i(0, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(2, 3)]],
		"blind_route": [[ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.THROW, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.THROW, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(0, 3)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 3)], [ActionType.MOVE, Vector2i(2, 3)]],
	},
	{
		"num": 28,
		"level_path": "res://levels/experimental/level_28.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel28.tscn",
		"target_coins": 9,
		"optimal_route": [[ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.THROW, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(3, 3)], [ActionType.THROW, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 3)]],
		"blind_route": [[ActionType.MOVE, Vector2i(2, 3)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.THROW, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(3, 3)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.STAY, Vector2i(-1, -1)]],
	},
	{
		"num": 29,
		"level_path": "res://levels/experimental/level_29.tres",
		"scene_path": "res://scenes/experimental/PuzzleLevel29.tscn",
		"target_coins": 9,
		"optimal_route": [[ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(0, 0)], [ActionType.MOVE, Vector2i(2, 1)], [ActionType.MOVE, Vector2i(1, 2)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 2)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 2)]],
		"blind_route": [[ActionType.MOVE, Vector2i(1, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.THROW, Vector2i(3, 1)], [ActionType.MOVE, Vector2i(3, 1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(3, 0)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.THROW, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(2, 0)], [ActionType.MOVE, Vector2i(1, 0)], [ActionType.THROW, Vector2i(0, 1)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(0, 1)], [ActionType.MOVE, Vector2i(0, 2)], [ActionType.MOVE, Vector2i(1, 3)], [ActionType.MOVE, Vector2i(2, 3)], [ActionType.STAY, Vector2i(-1, -1)], [ActionType.MOVE, Vector2i(3, 2)], [ActionType.THROW, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(4, 2)], [ActionType.MOVE, Vector2i(3, 1)]],
	},
]


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	var passed := 0
	var failures := 0
	for item: Dictionary in CASES:
		var num: int = item["num"]
		var level := load(item["level_path"]) as PuzzleLevelData
		var scene := load(item["scene_path"]) as PackedScene
		var target_coins: int = item["target_coins"]
		var ok := level != null and scene != null and level.validation_error().is_empty()
		if not ok:
			push_error("level_%d invalid data: %s" % [num, level.validation_error() if level != null else "load failed"])
			failures += 1
			continue
		if not _verify_route(level, item["optimal_route"], target_coins, "L%d optimal" % num):
			failures += 1
			continue
		var blind: Array = item["blind_route"]
		if not blind.is_empty() and not _verify_route(level, blind, target_coins, "L%d blind" % num):
			failures += 1
			continue
		if not await _verify_scene(level, scene, item["optimal_route"][0], num):
			failures += 1
			continue
		passed += 1
	if failures == 0:
		print("puzzle_levels_18_to_29_exp_smoke: PASS (%d / %d iterative experimental levels verified: data, optimal & blind routes, scene UI/undo/restart)" % [passed, CASES.size()])
	else:
		print("puzzle_levels_18_to_29_exp_smoke: FAIL (%d failures of %d)" % [failures, CASES.size()])
	quit(0 if failures == 0 else 1)


func _verify_route(level: PuzzleLevelData, route: Array, target_coins: int, tag: String) -> bool:
	var game := PuzzleSession.new()
	if not game.start_level(level) or game.get_target_coins() != target_coins:
		push_error("%s failed start_level or target_coins mismatch (%d vs %d)" % [tag, game.get_target_coins(), target_coins])
		return false
	for index in route.size():
		var step: Array = route[index]
		var target: Vector2i = step[1]
		if step[0] == ActionType.STAY and target.x < 0:
			target = game.get_board_snapshot().get_unit_by_id(PuzzleLevelData.PLAYER_ID).pos
		if game.get_phase() != PuzzleSession.Phase.ACTIVE or not game.submit_turn(step[0], target):
			push_error("%s step %d (%s) failed: %s" % [tag, index + 1, str(step), game.last_error])
			return false
	var board := game.get_board_snapshot()
	var player := board.get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	var won := (
		game.get_phase() == PuzzleSession.Phase.WON
		and board.turn_index == route.size()
		and player != null and player.alive and player.coins == target_coins
	)
	if not won:
		push_error("%s did not win (phase=%d, coins=%d/%d)" % [tag, game.get_phase(), player.coins if player != null else -1, target_coins])
	return won


func _verify_scene(level: PuzzleLevelData, scene: PackedScene, first_step: Array, num: int) -> bool:
	var view := scene.instantiate()
	root.add_child(view)
	await process_frame
	var title: Label = view.get_node("%Title")
	var board: PuzzleBoardView = view.get_node("%Board")
	var status: Label = view.get_node("%Status")
	var stay: Button = view.get_node("%Stay")
	var submit: Button = view.get_node("%Submit")
	var undo: Button = view.get_node("%Undo")
	var restart: Button = view.get_node("%Restart")
	var first_status := status.text
	var ok := title.text == level.title and first_status.contains("回合 0")
	if first_step[0] == ActionType.STAY:
		stay.pressed.emit()
	else:
		var side: float = board.call("_cell_size")
		var origin: Vector2 = board.call("_board_origin", side)
		var click := InputEventMouseButton.new()
		click.pressed = true
		click.button_index = MOUSE_BUTTON_RIGHT if first_step[0] == ActionType.THROW else MOUSE_BUTTON_LEFT
		click.position = origin + (Vector2(first_step[1]) + Vector2(0.5, 0.5)) * side
		board._gui_input(click)
	ok = ok and not submit.disabled
	submit.pressed.emit()
	ok = ok and status.text.contains("回合 1") and not undo.disabled
	undo.pressed.emit()
	ok = ok and status.text == first_status and undo.disabled
	restart.pressed.emit()
	ok = ok and status.text == first_status
	if not ok:
		push_error("L%d scene UI check failed" % num)
	view.queue_free()
	await process_frame
	return ok