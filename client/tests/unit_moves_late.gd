extends "res://tests/unit_moves.gd"
## unit_moves.gd 的后半：中年、老年
##   godot --headless --path client -s res://tests/unit_moves_late.gd -- --say


func _part() -> Array:
	return ["middle", "old"]
