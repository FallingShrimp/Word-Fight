extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	w.spawnTick = 100000
	w.set_physics_process(false)
	for d in range(1, 6):
		w.difficulty = d
		for n in range(50):
			w.cleanWaveReward = false
			w.finish_wave()
			var count := int(w.tiper.text.get_slice(" ", 2))
			assert(count >= 1 and count <= d, "Reward count outside difficulty bound")
	print("PASS: rewards per wave stay between 1 and selected difficulty (1-5)")
	w.queue_free()
	await process_frame
	quit()
