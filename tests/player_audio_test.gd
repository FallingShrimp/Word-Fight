extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	w.spawnTick = 100000
	w.playAudio("swing1.mp3")
	var first = w.audio.get_parent().get_child(w.audio.get_parent().get_child_count() - 1)
	var original = first.stream
	w.playAudio("swing2.mp3")
	w.playAudio("dash.wav")
	assert(first.stream == original and first.playing, "Next sound interrupted the first swing")
	w._finish_action()
	assert(first.playing, "Action completion interrupted sound")
	var duration: float = original.get_length()
	await create_timer(duration + 0.5).timeout
	assert(not is_instance_valid(first), "Finished voice was not freed")
	print("PASS: independent sound playback, action completion, automatic cleanup")
	w.queue_free()
	await process_frame
	quit()
