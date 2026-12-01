class_name PuzzleStunHunterPolicy
extends PuzzleEnemyPolicy


func _init() -> void:
	kind = Kind.STUN_HUNTER


func get_display_name() -> String:
	return "硬直猎手"


func is_available() -> bool:
	return kind == Kind.STUN_HUNTER


func choose_intent(board: GameState, unit_id: int, _player_id: int) -> ActionIntent:
	var unit := board.get_unit_by_id(unit_id)
	var target := Vector2i(-1, -1)
	var best_distance := board.board_size.x + board.board_size.y + 1
	for other in board.units:
		if not other.alive or other.id == unit_id or other.stun_turns <= 0:
			continue
		var distance := _chebyshev_distance(unit.pos, other.pos)
		var comes_first := other.pos.y < target.y or (other.pos.y == target.y and other.pos.x < target.x)
		if distance < best_distance or (distance == best_distance and comes_first):
			best_distance = distance
			target = other.pos

	if target.x < 0:
		return PuzzleActions.create_intent(board, unit_id, ActionType.STAY)

	var step := _step_toward(unit.pos, target)
	var move := PuzzleActions.create_intent(board, unit_id, ActionType.MOVE, unit.pos + step)
	return move if move != null else PuzzleActions.create_intent(board, unit_id, ActionType.STAY)
