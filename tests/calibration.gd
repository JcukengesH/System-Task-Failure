extends SceneTree
# godot --headless --script res://tests/calibration.gd
func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	game.set_process(false)
	var s = game._session
	for sig in [s.run_finished, s.save_requested]:
		for conn in sig.get_connections():
			sig.disconnect(conn.callable)
	s.meta = MetaStore.new()
	var solutions := {
		"randomQuadrant":[2,1,1,2], "flip":[1,1,1,2,2],
		"inverse":[2,1,1,2,2,1], "garbage":[1,0,2,0,2,0],
		"double":[1,1,2,2,2,1], "reroll":[1,2,1,2],
		"fade":[2,1,1,2], "shift":[2,1,1,2,2],
		"split":[2,2,1,1,2,1], "common":[2,2,2,1,1,2]
	}
	var trials := 0
	for lv in range(1,5):
		s.start_level(lv)
		await create_timer(0.39).timeout
		var gates: Dictionary = Levels.level(lv).mods
		for key in gates:
			s.waiting_for_garbage = false
			s.garbage_timer.stop()
			s.combo = gates[key]
			s.show_next_item()
			assert(s.lesson.key == key and s.countdown_timer.paused)
			var time: float = s.timer_value
			var hp: int = s.integrity
			s.tick_countdown()
			s.toggle_pause()
			s.tick_lesson(3.0)
			s.handle_answer(1)
			assert(s.lesson.age == 0.0 and s.lesson.delay == 0.0)
			s.toggle_pause()
			assert(s.countdown_timer.paused)
			for expected in solutions[key]:
				trials += 1
				assert(s.lesson.key == key)
				var guided: bool = s.lesson.guided()
				var q: int = s.current_quadrant
				if guided:
					assert(s.presenter._cues[q].visible)
				await process_frame
				if expected == 0:
					s.handle_answer(1)
					assert(s.presenter._cues[q].choice == 0)
					s.tick_lesson(0.76)
					continue
				if key == "reroll":
					s.tick_lesson(1.1)
					assert(s.lesson.changed)
				if key == "fade":
					s.tick_lesson(1.0)
					assert(s.presenter.quadrants[q].content_root.modulate.a < 1)
				assert(TaskGen.correct_answer(s.current_item,q) == expected)
				if not guided:
					assert(not s.presenter._cues.has(q) or not s.presenter._cues[q].visible)
					s.handle_answer(3-expected)
					assert(s.presenter._cues[q].visible)
					assert(s.presenter._cues[q].choice == expected)
					await create_timer(0.17).timeout
				s.handle_answer(expected)
				s.tick_lesson(0.11)
			assert(s.lesson.key == "" and not s.countdown_timer.paused)
			assert(s.combo == gates[key] and s.integrity == hp and s.run_errors == 0)
			assert(s.timer_value == time and s.meta.data.processed == 0)
			for c in s.presenter._cues.values():
				assert(not c.visible)
	assert(s.meta.data.lessons.size() == 10)
	var cfg := ConfigFile.new()
	s.meta.save_to_cfg(cfg)
	s.meta = MetaStore.new()
	s.meta.load_from_cfg(cfg)
	assert(s.meta.data.lessons.size() == 10)
	s.start_level(2)
	s.combo = 53
	s.show_next_item()
	assert(s.lesson.key == "")
	s.start_level(2,true)
	s.combo = 53
	s.show_next_item()
	assert(s.lesson.key == "inverse")
	s.end_game("aborted")
	assert(s.lesson.key == "")
	s.start_level(3, true)
	s.combo = 105
	s.show_next_item()
	s._answer_locked = false
	s.handle_answer(2)
	s.tick_lesson(0.11)
	assert(s.current_item.display == "K7" and s.lesson.index == 0)
	s.handle_answer(1)
	s.tick_lesson(0.11)
	assert(s.lesson.index == 1)
	s.end_game("aborted")
	s.meta.reset()
	s.start_level(1)
	s.combo = 33
	s.show_next_item()
	s.end_game("aborted")
	assert(s.meta.data.lessons.is_empty())
	game.queue_free()
	await create_timer(2.0).timeout
	print("PASS ",trials," calibration trials, retries, timer, pause, persistence, abort")
	quit()
