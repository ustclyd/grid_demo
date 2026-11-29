class_name PuzzleFixedThrowerPolicy
extends PuzzleEnemyPolicy

@export var target_cell := Vector2i.ZERO
@export var home_cell := Vector2i(-1, -1)


func _init() -> void:
	kind = Kind.THROWER


func get_display_name() -> String:
	return "定点投手"


func is_available() -> bool:
	return kind == Kind.THROWER


func accepts_spawn(cell: Vector2i, board_size: Vector2i) -> bool:
	return TurnResolver.is_valid_throw_target(cell, target_cell, board_size)


func bind_spawn(spawn_cell: Vector2i) -> void:
	if home_cell.x < 0 or home_cell.y < 0:
		home_cell = spawn_cell


func choose_intent(board: GameState, unit_id: int, _player_id: int) -> ActionIntent:
	var unit := board.get_unit_by_id(unit_id)
	if home_cell.x >= 0 and home_cell.y >= 0 and unit.pos != home_cell:
		# If pushed off its fixed post, step back toward home_cell before resuming throws.
		var return_move := PuzzleActions.create_intent(
			board, unit_id, ActionType.MOVE, unit.pos + _step_toward(unit.pos, home_cell)
		)
		if return_move != null:
			return return_move
	var shot := PuzzleActions.create_intent(board, unit_id, ActionType.THROW, target_cell)
	return shot if shot != null else PuzzleActions.create_intent(board, unit_id, ActionType.STAY)
