extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	w.spawnTick = 100000
	w.set_physics_process(false)
	var e = load("res://enemy/enemy.tscn").instantiate()
	e.defenseType = Enemy.DefenseType.PARRY
	w.hp = 50
	w.grant_reward(4)
	w.reward_hit(e, Enemy.DefenseType.PARRY)
	assert(w.hp == 53)
	e.defenseType = Enemy.DefenseType.ATTACK
	w.segmentAnimationID = 3
	w.comboCount = 0
	w.grant_reward(5)
	assert(is_equal_approx(w.reward_hit(e, Enemy.DefenseType.ATTACK), 2200))
	w.grant_reward(7)
	w.dashBonusReady = true
	w.comboCount = 0
	assert(is_equal_approx(w.reward_hit(e, Enemy.DefenseType.ATTACK), 2500))
	w.comboCount = 0
	assert(is_equal_approx(w.reward_hit(e, Enemy.DefenseType.ATTACK), 2200))
	w.grant_reward(6)
	w.hurt(20)
	assert(w.hp == 53 and w.shields == 0)
	w.grant_reward(9)
	w.miss_enemy(20)
	assert(w.hp == 43 and not w.wavePerfect)
	w.miss_enemy(20)
	assert(w.hp == 23)
	w.grant_reward(10)
	assert(w.maxHp == 110 and w.hp == 33)
	w.grant_reward(11)
	assert(w.doubleScoreWaves == 3)
	w.comboCount = 0
	assert(is_equal_approx(w.reward_hit(e, Enemy.DefenseType.ATTACK), 4400))
	w.grant_reward(8)
	for i in range(2):
		w.wavePerfect = true
		w.finish_wave()
		assert(not "Extra reward!" in w.tiper.text)
	w.wavePerfect = true
	w.finish_wave()
	assert("Extra reward!" in w.tiper.text)
	w.cleanWaves = 2
	w.wavePerfect = false
	w.finish_wave()
	assert(w.cleanWaves == 0)
	for id in range(12):
		var label: String = w.grant_reward(id)
		assert(not label.is_empty())
		for c in label: assert(c.unicode_at(0) < 128)
	print("PASS: all 8 new rewards, one-use dash/shield, first-miss limit, clean-wave streak/reset, English labels")
	e.free()
	w.queue_free()
	await process_frame
	quit()
