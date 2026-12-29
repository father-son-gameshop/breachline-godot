extends SceneTree
## Run: godot --headless --path . --script tests/sounds_test.gd
## Checks that the CC0 recordings load (not the code-made fallback) and are the right length.

var failed := 0


func _check(ok: bool, what: String) -> void:
	print(("PASS  " if ok else "FAIL  "), what)
	if not ok:
		failed += 1


func _initialize() -> void:
	var b := Sfx.bank()
	for cls in ["pistol", "smg", "rifle", "marksman", "sniper", "shotgun", "lmg", "launcher"]:
		var arr: Array = b["shot_" + cls]
		_check(arr.size() >= 3, "shot_%s has %d recordings" % [cls, arr.size()])
		for s in arr:
			var len: float = (s as AudioStream).get_length()
			_check(len > 0.2 and len < 2.0, "shot_%s clip is %.2f s" % [cls, len])
	for surface in ["sand", "stone", "wood"]:
		var arr: Array = b["step_" + surface]
		_check(arr.size() >= 3 and arr[0] is AudioStreamOggVorbis, "step_%s has %d recorded steps" % [surface, arr.size()])
		for s in arr:
			var len: float = (s as AudioStream).get_length()
			_check(len > 0.05 and len < 1.0, "step_%s clip is %.2f s" % [surface, len])
	var smoke: Array = b["smoke"]
	_check(smoke.size() == 5 and (smoke[0] as AudioStream).get_length() > 1.5, "smoke hiss recordings loaded")
	print("ALL PASSED (0 failed)" if failed == 0 else "FAILED (%d)" % failed)
	quit(1 if failed > 0 else 0)
