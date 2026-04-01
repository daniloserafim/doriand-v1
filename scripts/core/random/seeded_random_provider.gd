extends RandomProvider
class_name SeededRandomProvider

var _seed: int
var _generator := RandomNumberGenerator.new()

func _init(p_seed: int = 1) -> void:
	_seed = p_seed
	_generator.seed = p_seed

func get_seed() -> int:
	return _seed

func next_int(minimum: int, maximum: int) -> int:
	return _generator.randi_range(minimum, maximum)

func shuffle_array(values: Array) -> Array:
	var clone := values.duplicate()
	var size := clone.size()
	for index in range(size - 1, 0, -1):
		var swap_index := _generator.randi_range(0, index)
		var cached_value = clone[index]
		clone[index] = clone[swap_index]
		clone[swap_index] = cached_value
	return clone
