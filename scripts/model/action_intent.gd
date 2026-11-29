class_name ActionIntent
extends RefCounted

var actor_id: int = -1
var type: String = ActionType.STAY

var target_pos: Vector2i = Vector2i.ZERO
var throw_amount: int = 0


func is_stationary() -> bool:
	return type == ActionType.STAY or type == ActionType.THROW


func duplicate_state() -> ActionIntent:
	var copy := ActionIntent.new()
	copy.actor_id = actor_id
	copy.type = type
	copy.target_pos = target_pos
	copy.throw_amount = throw_amount
	return copy
