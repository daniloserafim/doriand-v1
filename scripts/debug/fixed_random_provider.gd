extends RandomProvider
class_name FixedRandomProvider

var _seed: int = 999
var _d20_rolls: Array[int] = []

func _init(d20_rolls: Array[int] = []) -> void:
	_d20_rolls = d20_rolls.duplicate()

func get_seed() -> int:
	return _seed

func next_int(minimum: int, maximum: int) -> int:
	if minimum == 1 and maximum == 20 and not _d20_rolls.is_empty():
		return _d20_rolls.pop_front()
	return minimum

func shuffle_array(values: Array) -> Array:
	return values.duplicate()
