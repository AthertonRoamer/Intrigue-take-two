extends SceneTree

##Runs every test_ function of every tests/test_*.gd, each in a fresh instance:
##godot --headless --path . -s tests/run_tests.gd
##To run only some files, name them: ... -s tests/run_tests.gd -- test_war.gd test_trade.gd
##The exit code is 1 if anything failed.


func _initialize() -> void:
	_run.call_deferred() #once the autoloads are in the tree


func _run() -> void:
	var failed : int = 0
	var passed : int = 0
	var wanted : PackedStringArray = OS.get_cmdline_user_args()
	for file in DirAccess.get_files_at("res://tests"):
		if not wanted.is_empty() and not wanted.has(file):
			continue
		if not (file.begins_with("test_") and file.ends_with(".gd")):
			continue
		var script : GDScript = load("res://tests/" + file)
		if script == null or not script.can_instantiate():
			print("FAILED  %s doesn't load" % file)
			failed += 1
			continue
		for method in script.get_script_method_list():
			if not method.name.begins_with("test_"):
				continue
			var test : TestCase = script.new()
			root.add_child(test)
			@warning_ignore("redundant_await")
			await test.call(method.name)
			if test.checks == 0:
				test.failures.append("checked nothing") #a script error ends a test early
			for failure in test.failures:
				print("FAILED  %s %s: %s" % [file, method.name, failure])
			failed += int(not test.failures.is_empty())
			passed += int(test.failures.is_empty())
			test.free()
	print("%d passed, %d failed" % [passed, failed])
	quit(int(failed > 0))
