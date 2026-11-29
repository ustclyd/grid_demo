class_name PuzzleEnemyPolicy
extends Resource

# Keep existing enum numeric order stable because .tres level files serialize Kind as integers.
enum Kind {
	SENTRY,
	STRAIGHT_MOVER,
	BOUNCER,
	PATROLLER,
	PURSUER,
	FLEEING,
	WATCHER,
	COIN_SEEKER,
	INTERCEPTOR,
	THROWER,
	LEADING_THROWER,
	KNOCKBACK_SPECIALIST,
	STUN_HUNTER,
	LURE,
	COORDINATED,
	PORTAL_TRAVELER,
	FOG_SCOUT,
}

@export var kind: Kind = Kind.SENTRY


func get_display_name() -> String:
	return "敌人"


func is_available() -> bool:
	return false


func accepts_spawn(_cell: Vector2i, _board_size: Vector2i) -> bool:
	return true


# Called once when a level starts so home-cell policies can record their fixed spawn tile.
func bind_spawn(_spawn_cell: Vector2i) -> void:
	pass


func duplicate_policy() -> PuzzleEnemyPolicy:
	return duplicate(true) as PuzzleEnemyPolicy


# Implementations choose from the supplied pre-turn snapshot without storing mutable turn state.
func choose_intent(_board: GameState, _unit_id: int, _player_id: int) -> ActionIntent:
	return null


static func _chebyshev_distance(from: Vector2i, to: Vector2i) -> int:
	var offset := (to - from).abs()
	return maxi(offset.x, offset.y)


static func _step_toward(from: Vector2i, to: Vector2i) -> Vector2i:
	var offset := to - from
	return Vector2i(signi(offset.x), signi(offset.y))


static func _nearest_cell(from: Vector2i, candidates: Array[Vector2i]) -> Vector2i:
	var target := candidates[0]
	var best_distance := _chebyshev_distance(from, target)
	for cell in candidates:
		var distance := _chebyshev_distance(from, cell)
		if distance < best_distance:
			target = cell
			best_distance = distance
	return target
