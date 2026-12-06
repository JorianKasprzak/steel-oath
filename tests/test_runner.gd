extends SceneTree

func _init() -> void:
	call_deferred("_run")

func _run() -> void:
	var data := GameData.load_default()
	var errors := data.validate()
	if not errors.is_empty():
		print("DATA FAIL")
		for err in errors:
			print("  ", err)
		quit(1)
		return
	var suite = load("res://tests/combat_tests.gd").new()
	var failed: int = suite.run_all(data)
	if failed == 0:
		print("ALL PASS")
		quit(0)
	else:
		print("FAILED %d" % failed)
		quit(1)
