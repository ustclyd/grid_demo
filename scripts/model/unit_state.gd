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
var won: bool = false

var stun_turns: int = 0

var queued_teleport_to: Vector2i = Vector2i.ZERO
var has_queued_teleport: bool = false

var queued_exit: bool = false
var teleported_this_turn: bool = false

var discovered_portal_ids: Array[int] = []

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
	copy.won = won
	copy.stun_turns = stun_turns
	copy.queued_teleport_to = queued_teleport_to
	copy.has_queued_teleport = has_queued_teleport
	copy.queued_exit = queued_exit
	copy.teleported_this_turn = teleported_this_turn
	copy.discovered_portal_ids = discovered_portal_ids.duplicate()
	return copy
