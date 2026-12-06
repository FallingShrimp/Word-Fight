extends SceneTree
var w: Node
var failures := 0
func check(ok: bool, label: String):
	if not ok:
		failures += 1
		push_error(label)
	else: print("PASS: ", label)
func wait_for(seconds: float):
	await create_timer(seconds).timeout
func press(action: String):
	Input.action_press(action)
	await physics_frame
	await physics_frame
	Input.action_release(action)
func _initialize():
	call_deferred("run")
func run():
	w = load("res://World.tscn").instantiate()
	root.add_child(w)
	check(w.parser.words.size() > 368, "full vocabulary loaded")
	for key in w.parser.words:
		for child in w.parser.words[key].childrens:
			if not w.parser.words.has(child):
				check(false, "missing vocabulary link: " + str(child))
	w.spawnTick = 100000
	await physics_frame
	await press("attack")
	check(w.state == w.PlayerState.ATTACK, "attack enters")
	await press("attack")
	await wait_for(0.30)
	check(w.segmentAnimationID == 2, "early buffered attack reaches segment 2")
	await press("attack")
	await wait_for(0.48)
	check(w.segmentAnimationID == 3, "buffer reaches segment 3")
	await wait_for(0.48)
	check(w.state == w.PlayerState.RUN, "combo completes")
	for action in ["attack", "parry", "jump"]:
		await press(action)
		await press("dash")
		check(w.state == w.PlayerState.DASH, "dash interrupts " + action)
		var boost: float = w.speed
		await press("dash")
		check(absf(w.speed - boost) < 0.1, "dash does not stack boost")
		await wait_for(0.25)
		check(w.state == w.PlayerState.RUN, "dash finishes")
		check(w.textureUseSpeed and not w.sword.visible, "interrupted action cleans up")
	for action in ["attack", "parry", "jump"]:
		await press("jump")
		await press(action)
		check(w.state == w.PlayerState.JUMP, "no premature interrupt: " + action)
		await wait_for(0.50)
		var expected: int = {"attack": w.PlayerState.ATTACK, "parry": w.PlayerState.GUARD, "jump": w.PlayerState.JUMP}[action]
		check(w.state == expected, "buffered action executes: " + action)
		await wait_for(0.60)
		check(w.state == w.PlayerState.RUN, "buffered action completes: " + action)
	for source in ["attack", "parry", "jump", "dash"]:
		for target in ["attack", "parry", "jump"]:
			await press(source)
			var initial: int = w.state
			await press(target)
			check(w.state == initial, source + " buffers " + target + " without interruption")
			await wait_for(1.1)
			check(w.state == w.PlayerState.RUN, source + " -> " + target + " returns to run")
	check(w.playerTexture.sprite_frames.get_frame_count("attack1") == 7, "attack1 frames preserved")
	check(w.playerTexture.sprite_frames.get_frame_count("attack2") == 12, "attack2 frames preserved")
	check(w.playerTexture.sprite_frames.get_frame_count("attack3") == 11, "attack3 frames preserved")
	check(w.sword.sprite_frames.get_frame_count("attack") == 29, "sword frames preserved")
	print("FAILURES: ", failures)
	w.queue_free()
	await process_frame
	quit(failures)
