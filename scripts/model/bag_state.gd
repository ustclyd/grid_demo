class_name BagState
extends RefCounted

var id: int = -1
var pos: Vector2i = Vector2i.ZERO
var coins: int = 0
var required_coins: int = -1

var is_throw_bag: bool = false


func is_vault() -> bool:
	return required_coins >= 0


func duplicate_state() -> BagState:
	var copy := BagState.new()
	copy.id = id
	copy.pos = pos
	copy.coins = coins
	copy.required_coins = required_coins
	copy.is_throw_bag = is_throw_bag
	return copy
