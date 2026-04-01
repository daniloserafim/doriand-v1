extends RefCounted
class_name RandomProvider

func get_seed() -> int:
	return 0

func next_int(_minimum: int, _maximum: int) -> int:
	push_error("RandomProvider.next_int must be implemented by a subclass.")
	return 0

func shuffle_array(values: Array) -> Array:
	push_error("RandomProvider.shuffle_array must be implemented by a subclass.")
	return values

func roll_dice(count: int, sides: int) -> Array[int]:
	var results: Array[int] = []
	for _index in range(count):
		results.append(next_int(1, sides))
	return results
