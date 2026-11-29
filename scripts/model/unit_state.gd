class_name UnitState
extends RefCounted

const PLAYER_ID := 1
const FIRST_ENEMY_ID := 2

var id: int = -1
var pos: Vector2i = Vector2i.ZERO
var prev_pos: Vector2i = Vector2i.ZERO

var coins: int = 0
var entry_coins: int = 0

var alive: bool = true
var stun_turns: int = 0


static func enemy_id_for_index(index: int) -> int:
	return FIRST_ENEMY_ID + index


func can_throw() -> bool:
	return coins > 1


func duplicate_state() -> UnitState:
	var copy := UnitState.new()
	copy.id = id
	copy.pos = pos
	copy.prev_pos = prev_pos
	copy.coins = coins
	copy.entry_coins = entry_coins
	copy.alive = alive
	copy.stun_turns = stun_turns
	return copy
