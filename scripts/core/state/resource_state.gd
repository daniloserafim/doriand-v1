extends RefCounted
class_name ResourceState

var amounts: Dictionary = {
	"AL": 0,
	"AG": 0,
	"BA": 0,
	"CR": 0,
	"GA": 0,
	"MA": 0,
	"MI": 0,
	"PE": 0,
	"PX": 0,
	"DM": 0,
	"ES": 0,
	"OU": 0,
	"RU": 0,
	"SR": 0,
	"PD": 0,
}

func to_dictionary() -> Dictionary:
	return {
		"amounts": amounts.duplicate(true),
	}
