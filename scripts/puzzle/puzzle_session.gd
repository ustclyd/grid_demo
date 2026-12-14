class_name PuzzleSession
extends RefCounted

## Observers see the final phase. Defer session changes until all synchronous
## listeners have returned, e.g. session.start_level.call_deferred(next_level).
signal turn_resolved(result: TurnResult)
signal level_won(collected_coins: int, turns: int, score: float)
signal level_lost(turns: int)

enum Phase { IDLE, ACTIVE, WON, LOST }
enum GoalMode { COLLECT_COINS, PRESSURE_PLATES }


class _HistoryEntry:
	extends RefCounted

	var board: GameState
	var enemy_policies: Dictionary[int, PuzzleEnemyPolicy] = {}


var last_error := ""

var _phase: Phase = Phase.IDLE
var _target_coins: int

var _board: GameState
var _starting_coins: int
var _resolver := TurnResolver.new()
var _enemy_policies: Dictionary[int, PuzzleEnemyPolicy] = {}
var _history: Array[_HistoryEntry] = []
var _record_history := true
var _last_turn_result: TurnResult
var _notifying := false


func _reject_during_notification() -> bool:
	if not _notifying:
		return false
	last_error = "正在通知回合结果，请在通知结束后操作。"
	return true


func start_level(level: PuzzleLevelData) -> bool:
	if _reject_during_notification():
		return false
	last_error = "缺少关卡数据。" if level == null else level.validation_error()
	if last_error != "":
		return false

	_board = level.build_board()
	_starting_coins = level.player_coins
	_target_coins = 0
	for unit in _board.units:
		_target_coins += unit.coins
	for bag in _board.bags:
		_target_coins += bag.coins

	_enemy_policies.clear()
	for index in level.enemies.size():
		var spawn := level.enemies[index]
		var policy := spawn.policy.duplicate_policy()
		policy.bind_spawn(spawn.cell)
		_enemy_policies[UnitState.enemy_id_for_index(index)] = policy
	_history.clear()
	_last_turn_result = null
	_phase = Phase.ACTIVE
	return true


func get_phase() -> Phase:
	return _phase


func get_target_coins() -> int:
	return _target_coins


func get_goal_mode() -> GoalMode:
	if _board != null and not _board.pressure_cells.is_empty():
		return GoalMode.PRESSURE_PLATES
	return GoalMode.COLLECT_COINS


func get_goal_progress() -> Vector2i:
	if _board == null:
		return Vector2i.ZERO
	if get_goal_mode() == GoalMode.PRESSURE_PLATES:
		return Vector2i(_board.occupied_pressure_cells().size(), _board.pressure_cells.size())
	var player := _board.get_unit_by_id(UnitState.PLAYER_ID)
	return Vector2i(player.coins if player != null else 0, _target_coins)


func get_board_snapshot() -> GameState:
	return _board.duplicate_state() if _board != null else null


func get_last_turn_result() -> TurnResult:
	return _last_turn_result.duplicate_snapshot() if _last_turn_result != null else null


func can_undo() -> bool:
	return not _history.is_empty()


func undo() -> bool:
	if _reject_during_notification() or _history.is_empty():
		return false
	var previous: _HistoryEntry = _history.pop_back()
	_board = previous.board
	_enemy_policies = previous.enemy_policies
	_last_turn_result = null
	_phase = Phase.ACTIVE
	last_error = ""
	return true


func fork() -> PuzzleSession:
	var branch := PuzzleSession.new()
	branch._phase = _phase
	branch._target_coins = _target_coins
	branch._starting_coins = _starting_coins
	branch._record_history = false
	# The resolver replaces the board with a new state, and callers only receive snapshots.
	branch._board = _board
	branch._enemy_policies = _duplicate_policies()
	return branch


func preview_enemy_intent(unit_id: int) -> ActionIntent:
	if _phase != Phase.ACTIVE or not _enemy_policies.has(unit_id):
		return null
	var unit := _board.get_unit_by_id(unit_id)
	if not unit.alive:
		return null
	if unit.stun_turns > 0:
		return PuzzleActions.create_intent(_board, unit_id, ActionType.STAY)

	# Each policy sees an isolated copy of the same starting board.
	var proposed := _enemy_policies[unit_id].choose_intent(
		_board.duplicate_state(), unit_id, PuzzleLevelData.PLAYER_ID
	)
	if proposed == null or proposed.actor_id != unit_id:
		return null
	var checked := PuzzleActions.create_intent(_board, unit_id, proposed.type, proposed.target_pos)
	if checked == null or checked.throw_amount != proposed.throw_amount:
		return null
	return checked


func submit_turn(action_type: String, target: Vector2i = Vector2i.ZERO) -> bool:
	if _reject_during_notification() or _phase != Phase.ACTIVE:
		return false

	var player_intent := PuzzleActions.create_intent(_board, PuzzleLevelData.PLAYER_ID, action_type, target)
	if player_intent == null:
		last_error = "该动作当前不可执行。"
		return false

	var pre_turn_policies: Dictionary[int, PuzzleEnemyPolicy] = {}
	if _record_history:
		pre_turn_policies = _duplicate_policies()
	var intents: Array[ActionIntent] = [player_intent]
	for unit in _board.units:
		if unit.id == PuzzleLevelData.PLAYER_ID or not unit.alive:
			continue
		var intent := preview_enemy_intent(unit.id)
		if intent == null:
			if _record_history:
				_enemy_policies = pre_turn_policies
			last_error = "敌人 %d 的行动不符合规则。" % unit.id
			return false
		intents.append(intent)

	last_error = ""
	if _record_history:
		var entry := _HistoryEntry.new()
		entry.board = _board
		entry.enemy_policies = pre_turn_policies
		_history.append(entry)

	var turn_result := _resolver.resolve_turn(_board, intents)
	_board = turn_result.state_after
	if _record_history:
		_last_turn_result = turn_result.duplicate_snapshot()
	_finish_turn(turn_result)
	return true


func _finish_turn(turn_result: TurnResult) -> void:
	var player := _board.get_unit_by_id(PuzzleLevelData.PLAYER_ID)
	var turns := _board.turn_index
	var collected := 0
	if not player.alive:
		_phase = Phase.LOST
	elif _goal_is_met():
		_phase = Phase.WON
		if get_goal_mode() == GoalMode.COLLECT_COINS:
			collected = player.coins - _starting_coins

	# Keep the same board visible even if an earlier outcome listener wants to restart.
	_notifying = true
	if not turn_resolved.get_connections().is_empty():
		turn_resolved.emit(turn_result.duplicate_snapshot())
	if _phase == Phase.LOST:
		level_lost.emit(turns)
	elif _phase == Phase.WON:
		level_won.emit(collected, turns, float(collected) / turns)
	_notifying = false
	# A rejected nested call reports its own error only during the callback.
	last_error = ""


func _duplicate_policies() -> Dictionary[int, PuzzleEnemyPolicy]:
	var copies: Dictionary[int, PuzzleEnemyPolicy] = {}
	for unit_id in _enemy_policies:
		copies[unit_id] = _enemy_policies[unit_id].duplicate_policy()
	return copies


func _goal_is_met() -> bool:
	var progress := get_goal_progress()
	return progress.x == progress.y
