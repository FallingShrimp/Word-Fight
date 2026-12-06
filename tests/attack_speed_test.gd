extends SceneTree
func _initialize():
	call_deferred("run")
func run():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	w.spawnTick = 100000
	w.attackSpeedMult += 0.15
	w._enter_attack()
	assert(is_equal_approx(w.playerTexture.speed_scale, 1.15))
	assert(is_equal_approx(w.sword.speed_scale, 1.15))
	assert(is_equal_approx(w.attack_sword_timer, 0.08 / 1.15))
	w.attackSpeedMult += 0.15
	w.segment = 1
	w._enter_attack()
	assert(is_equal_approx(w.playerTexture.speed_scale, 1.15), "Mid-combo rewards must not desync sword")
	w._finish_action()
	w._enter_attack()
	assert(is_equal_approx(w.playerTexture.speed_scale, 1.30))
	w._finish_action()
	w._enter_guard()
	assert(is_equal_approx(w.playerTexture.speed_scale, 1.0))
	print("PASS: attack speed stacking, synchronized sword/delay, combo snapshot, parry unchanged")
	w.queue_free()
	await process_frame
	quit()
