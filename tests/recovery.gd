extends SceneTree
# godot --headless --script res://tests/recovery.gd
# This test never passes a live user profile to the session.
func _initialize() -> void:
	call_deferred("_test")


func _test() -> void:
	var m := MetaStore.new()
	assert(m.profile().integrity == 30)
	m.recover(0, 25)
	assert(m.data.processed == 0)
	m.recover(1, 33)
	assert(m.data.modules == {"randomQuadrant": 0})
	m.recover(1, 10)
	assert(m.data.modules.randomQuadrant == 10)
	m.recover(1, 100)
	assert(m.data.modules.flip == 34)
	m.recover(2, 60)
	assert(m.data.modules.inverse == 7)
	m.recover(2, 1)
	assert(m.data.modules.inverse == 8)
	assert(not m.data.modules.has("garbage"))
	var cfg := ConfigFile.new()
	m.save_to_cfg(cfg)
	var loaded := MetaStore.new()
	var file := "user://recovery_test_%d.cfg" % Time.get_ticks_usec()
	assert(cfg.save(file) == OK)
	var disk := ConfigFile.new()
	assert(disk.load(file) == OK)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(file))
	loaded.load_from_cfg(disk)
	assert(loaded.data == m.data)
	cfg = ConfigFile.new()
	cfg.set_value("meta", "save_version", 2)
	cfg.set_value("meta", "cleared_1", true)
	cfg.set_value("meta", "buy_backup_plus", 4)
	loaded.load_from_cfg(cfg)
	assert(loaded.first_uncleared_level() == 2)
	assert(loaded.profile().integrity == 30 and loaded.unlocked_screens().is_empty())
	for i in 3:
		m.recover(4, 300)
	assert(m.profile().integrity == 100)
	for key in Levels.MOD_NAMES_RU:
		assert(m.data.modules[key] == 400)
	assert(is_equal_approx(m.profile().inverse, 0.4))
	assert(is_equal_approx(m.profile().reroll, 1.75))
	assert(is_equal_approx(m.profile().fade, 2.5))
	assert(is_equal_approx(m.profile().garbage, 0.45))
	assert(Levels.damage({"type":"garbage"}) == 25)
	assert(Levels.damage({"isRed":true}) == 20)
	assert(Levels.damage({"isRed":false}) == 35)
	seed(456)
	for screen in ["boot_screen", "config_menu", "help_screen", "main_menu", "lose_cutscene", "end_cutscene", "shift_complete", "unlock_stub"]:
		assert(load("res://scripts/screens/"+screen+".gd").can_instantiate())
	var game = load("res://scenes/Main.tscn").instantiate()
	root.add_child(game)
	var s = game._session
	for sig in [s.run_finished, s.save_requested]:
		for connection in sig.get_connections():
			sig.disconnect(connection.callable)
	s.meta = MetaStore.new()
	s.start_level(1)
	for i in 90:
		s._credit_correct_answer()
	assert(s.meta.data.processed == 0 and s.integrity == 30)
	s.current_item = {"type":"letter"}
	assert(s._apply_error() == "fail_error")
	s.end_game("fail_error")
	s.end_game("fail_error")
	assert(s.meta.data.processed == 90)
	s.start_level(1)
	assert(s.integrity == 37)
	s.current_item = {"type":"letter"}
	assert(s._apply_error() == "" and s.integrity == 2 and s.timer_value == 100.0)
	s.timer_value = 1.0
	s.tick_countdown()
	assert(not s.active)
	s.start_level(4, true)
	s.combo = 260
	s.end_game("aborted")
	assert(s.meta.data.processed == 90)
	s.meta.reset()
	# This accelerated pass covers only scored tasks. See calibration.gd for lessons.
	for key in Levels.MOD_NAMES_RU:
		s.meta.data.lessons[key] = true
	for lv in 5:
		s.start_level(lv)
		while s.combo < Levels.target(lv):
			if s.waiting_for_garbage:
				s.garbage_timer.stop()
				s.tick_garbage()
				continue
			assert(TaskGen.correct_answer(s.current_item,s.current_quadrant) in [1,2])
			if s._credit_correct_answer():
				s.show_next_item()
		s.end_game("level_complete")
	assert(s.meta.data.processed == 770)
	assert(s.meta.data.modules.common == 75)
	assert(s.meta.data.modules.fade == 352)
	assert(s.meta.unlocked_screens().size() == 3)
	game._router.show_unlock_stub("system check", s.meta.snapshot(), game._show_main_menu)
	await process_frame
	game._router.show_lose_cutscene("fail_error", 2, 33)
	await process_frame
	game._router.show_shift_complete(1, 100)
	await process_frame
	game._router.show_main_menu(s.meta.unlocked_screens())
	await process_frame
	s.start_level(1)
	s._answer_locked = false
	s.handle_answer(TaskGen.correct_answer(s.current_item, s.current_quadrant))
	assert(s.combo == 1)
	await create_timer(0.15).timeout
	s.end_game("aborted")
	assert(s.meta.data.processed == 771)
	game.queue_free()
	await create_timer(2.0).timeout
	print("PASS recovery, migration, snapshot, damage, timer, debug, 795 tasks")
	quit()

