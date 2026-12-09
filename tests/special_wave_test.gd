extends SceneTree
func _initialize(): call_deferred("run")
func run():
	var w = load("res://World.tscn").instantiate()
	root.add_child(w)
	await process_frame
	var ok := true
	w.parser.parseText(w.useSheet, w.sheetBasePath)
	w.parser.words.erase(&"")
	var formable: Array[StringName] = w.parser.getFormableWords()
	print("formable words: ", formable.size())
	if formable.size() < 50: ok = false
	for i in range(20):
		if not w.generateSpecialQuestion(randi_range(2, 6)):
			ok = false
			print("FAIL: generateSpecialQuestion returned false at ", i)
			break
		var q: String = w.questionLabel.text
		if not q.contains("【") or not q.contains("？"):
			ok = false
			print("FAIL: bad question text: ", q)
			break
	w.free()
	if ok: print("PASS: special wave question generation")
	quit()
