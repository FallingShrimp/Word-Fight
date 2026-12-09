@tool
extends Node2D
class_name WorldManager
const SPEEDLERP = 0.1
const MAXSEGMENT = 3
const DASHCD = 1
const INPUT_BUFFER_TIME = 0.2
const DASH_TIME = 0.2
enum PlayerState {RUN, ATTACK, PARRY, DASH, JUMP}
const SEGMENTHITBOX = {
	1: {
		"start": 0,
		"end": 5
	},
	2: {
		"start": 11,
		"end": 14
	},
	3: {
		"start": 23,
		"end": 27
	}
}
const SCOREPERSECOND = 100
static var instance: WorldManager
static var attractor: Node2D
static var speed: float = 1
static var scoreMult: float = 1
static var playerSpeed: float = 1
static var score: float = 0
@onready var animator: AnimationPlayer = $%Animator
@onready var parser: WordParser = $%Parser
@onready var player: CharacterBody2D = $%Player
@onready var playerTexture: AnimatedSprite2D = $%Texture
@onready var camera: Camera2D = $%Camera
@onready var trail: GPUParticles2D = $%Trail
@onready var sword: AnimatedSprite2D = $%AttackSword
@onready var hurtbox: Area2D = $%HurtBox
@onready var hurtShape: CollisionShape2D = $%HurtBox/CollisionShape2D
@onready var jumper: AnimationPlayer = $%Jumper
@onready var audio: AudioStreamPlayer2D = $%Audio
@onready var extremeAnimator: AnimationPlayer = $%ExtrameAnimator
@onready var parryer: Node2D = $%Parryer
@onready var questionLabel: Label = $%Question
@onready var dasher: Control = $%Dasher
@onready var dasherAnchor: Node2D = $%Anchor
@onready var attacker: Node2D = $%Attacker
@onready var attackBox: Area2D = $%AttackBox
@onready var attackHitbox: CollisionShape2D = $%AttackBox/Hitbox
@onready var scorer: Label = $%Score
@onready var layer: ColorRect = $%Layer
@onready var golay: ColorRect = $%GO
@onready var gos: Label = $%GOS
@onready var hpbar: ProgressBar = $%HPBar
@onready var hplabel: Label = $%HP
@onready var diff: HSlider = $%Diff
@onready var startBtn: Button = $%StartBtn
@onready var importBtn: Button = $%ImportBtn
@onready var tiper: Label = $%Tiper
@onready var starter: Control = $%Starter
var state: PlayerState = PlayerState.RUN
var dasherMat: ShaderMaterial
var segment = 0
var currentSpeed = 1
var textureUseSpeed = true
var tick = 0
var segmentAnimationID = 1
var maxHp: float = 100
var hp: float = 100
var uiHp: float = 0
var defense: float = 0
var attackSpeedMult: float = 1.0
var comboAttackSpeed: float = 1.0
var parryHeal := 0.0
var thirdHitBonus := 0.0
var shields := 0
var dashHitBonus := 0.0
var dashBonusReady := false
var cleanWaveReward := false
var cleanWaves := 0
var firstMissGuard := false
var missedThisWave := false
var wavePerfect := true
var waveStarted := false
var comboCount := 0
var comboLabel: Label
var bonusLabel: Label
var comboHBox: HBoxContainer
var comboGroup: Node2D
var comboTween: Tween
var specialLabel: Label
var specialTween: Tween
var specialWave := false
var useSheet: String
var sheetBasePath := "res://sheets"
var sheetDialog: FileDialog
var sheetError: AcceptDialog
static var doubleScoreWaves := 0
var spawnTick = 0
var input_buffer := {"attack": 0.0, "parry": 0.0, "dash": 0.0, "jump": 0.0}
var dash_timer := 0.0
var dash_visual_timer := 0.0
var attack_sword_timer := -1.0
var saved_action_speed := 1.0
var difficulty: float = 1
var action_finished := false
var hit_targets: Array[int] = []
func _ready() -> void:
	if Engine.is_editor_hint(): return
	instance = self
	doubleScoreWaves = 0
	attractor = $%Attractor
	dasherMat = dasher.material
	playerTexture.play("run")
	playerTexture.animation_finished.connect(func(): action_finished = true)
	attackBox.body_entered.connect(attackTest)
	hurtbox.body_entered.connect(parryTest)
	var f = FileAccess.open("res://sheets/PEP_选必一.txt", FileAccess.ModeFlags.READ)
	useSheet = f.get_as_text()
	sheetDialog = FileDialog.new()
	sheetDialog.title = "导入词表"
	sheetDialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	sheetDialog.access = FileDialog.ACCESS_FILESYSTEM
	sheetDialog.filters = PackedStringArray(["*.txt ; Word sheets", "* ; All files"])
	sheetDialog.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sheetDialog)
	sheetDialog.file_selected.connect(_import_sheet)
	importBtn.pressed.connect(func(): sheetDialog.popup_centered_ratio(0.7))
	sheetError = AcceptDialog.new()
	sheetError.title = "词表加载失败"
	sheetError.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(sheetError)
	comboLabel = $%Combo
	bonusLabel = $%Bonus
	comboHBox = $%HBox
	comboGroup = $%ComboGroup
	specialLabel = $%SpecialWave
	get_tree().paused = true
	startBtn.pressed.connect(
		func():
			parser.words.clear()
			parser.parseText(useSheet, sheetBasePath)
			parser.words.erase(&"")
			if parser.words.is_empty():
				_show_sheet_error("该词表为空")
				return
			for word in parser.words.values():
				for child in word.childrens:
					if not parser.words.has(child):
						_show_sheet_error("缺少【%s】的条目" % child)
						return
			difficulty = diff.value
			starter.hide()
			get_tree().paused = false
	)
func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	tick += delta
	_update_player_fsm(delta)
	currentSpeed = lerpf(currentSpeed, speed, SPEEDLERP)
	if textureUseSpeed:
		playerTexture.speed_scale = currentSpeed
	animator.speed_scale = currentSpeed
	trail.speed_scale = currentSpeed
	trail.amount_ratio = currentSpeed
	attackHitbox.disabled = !(state == PlayerState.ATTACK && sword.is_playing() && _combo_frame() >= SEGMENTHITBOX[segmentAnimationID]["start"] && _combo_frame() <= SEGMENTHITBOX[segmentAnimationID]["end"])
	score += SCOREPERSECOND * speed * delta * scoreMult * (2.0 if doubleScoreWaves > 0 else 1.0)
	scorer.text = "%d"%score
	if tick - spawnTick > 3:
		var count = get_tree().get_node_count_in_group("enemies")
		if count > 0:
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy is Enemy:
					if enemy.position.x < getViewrect().position.x:
						if not enemy.killing:
							miss_enemy(easeDifficulty(randf_range(15, 30)) * (2.0 if specialWave else 1.0))
							if not specialWave and comboCount > 0:
								combo_stop()
								comboCount = 0
						enemy.queue_free()
		else:
			if waveStarted:
				finish_wave()
			else:
				tiper.text = "斩碎错误答案，格挡正确答案"
			waveStarted = true
			wavePerfect = true
			missedThisWave = false
			specialWave = randf() < 0.25 and generateSpecialQuestion(randi_range(2, 6))
			if specialWave:
				special_pop()
			else:
				generateQuestion("【%s】", parser.words.keys().pick_random(), randi_range(2, 6))
	speed += easeDifficulty(0.05) * delta
	uiHp = lerpf(uiHp, hp, 0.1)
	hpbar.max_value = maxHp
	hpbar.value = uiHp
	var uiprogress = hp / maxHp
	hplabel.text = "%.1f%%" % (uiprogress * 100)
	layer.modulate.a = 1 - uiprogress
func easeDifficulty(sample: float):
	return sqrt(difficulty) * sample
func generateQuestion(template: String, word: StringName, answerCount: int):
	questionLabel.text = template % word
	var quest = parser.words[word]
	var truthAnswer = quest.childrens.pick_random()
	var answers = [truthAnswer]
	var choices: Array = []
	for key in parser.words:
		if parser.words[key].type != quest.type and key not in quest.childrens:
			choices.append(key)
	choices.shuffle()
	answers.append_array(choices.slice(0, maxi(0, answerCount - 1)))
	answers.shuffle()
	spawnEnemies(answers, truthAnswer)
func generateSpecialQuestion(answerCount: int) -> bool:
	var formable := parser.getFormableWords()
	if formable.is_empty():
		return false
	var word: StringName = formable.pick_random()
	var forms := parser.words[word].forms
	var formKey: StringName = forms.keys().pick_random()
	var truthAnswer := forms[formKey]
	questionLabel.text = "【%s】的%s？" % [word, formKey]
	var others: Array[StringName] = []
	for f in forms:
		if forms[f] != truthAnswer:
			others.append(forms[f])
	var pool: Array[StringName] = []
	for key in parser.words:
		for f in parser.words[key].forms:
			if parser.words[key].forms[f] != truthAnswer:
				pool.append(parser.words[key].forms[f])
	pool.shuffle()
	var answers: Array = [truthAnswer]
	for candidate in others + pool:
		if answers.size() >= answerCount: break
		if candidate not in answers:
			answers.append(candidate)
	answers.shuffle()
	spawnEnemies(answers, truthAnswer)
	return true
func spawnEnemies(answers: Array, truthAnswer: StringName):
	var i = 0
	for answerWord in answers:
		var enemy = Enemy.craete(answerWord, parser.words.get(answerWord))
		var vr = getViewrect()
		enemy.position.x = vr.end.x + i * 1000
		enemy.position.y = 0
		if answerWord == truthAnswer:
			enemy.defenseType = Enemy.DefenseType.PARRY
		else:
			enemy.defenseType = Enemy.DefenseType.ATTACK
		add_child(enemy)
		i += 1
func hurt(amount: float):
	if shields > 0:
		shields -= 1
		tiper.text = "护盾已破碎"
		return
	var total = amount / (1 + defense / 100)
	hp -= total
	if hp <= 0:
		gos.text = "GameOver!\nScore: %d" % score
		golay.show()
		get_tree().paused = true
func extreme():
	extremeAnimator.stop()
	extremeAnimator.play("extreme")
func attackTest(body: Node):
	if body is Enemy:
		if state == PlayerState.ATTACK:
			if body.get_instance_id() in hit_targets: return
			hit_targets.append(body.get_instance_id())
			effectShoot("SwordHit", body.position)
			body.apply_central_impulse(Vector2(2000, 0))
			body.playHurt()
			shake(0.2, 20)
			extreme()
			for i in randi_range(1, 3):
				effectShoot(
					"Cutter",
					attacker.global_position + Vector2.from_angle(randf() * TAU) * randf_range(0, 100),
					randf_range(-1, 1) * deg_to_rad(30),
					randf_range(0.8, 1.2) * Vector2.ONE
				)
			get_tree().paused = true
			await get_tree().create_timer(1.0 / 20).timeout
			get_tree().paused = false
			body.kill(Enemy.DefenseType.ATTACK, reward_hit(body, Enemy.DefenseType.ATTACK))
			await body.animator.animation_finished
			body.invincible()
func parryTest(body: Node):
	if body is Enemy:
		if state == PlayerState.PARRY:
			if body.get_instance_id() in hit_targets: return
			hit_targets.append(body.get_instance_id())
			extreme()
			effectShoot("Parry", parryer.global_position)
			effectShoot("ParrySparks", parryer.global_position)
			shake(0.3, 30)
			get_tree().paused = true
			await get_tree().create_timer(1.0 / 15).timeout
			get_tree().paused = false
			body.playHurt()
			body.apply_central_impulse(Vector2(2000, 0))
			body.kill(Enemy.DefenseType.PARRY, reward_hit(body, Enemy.DefenseType.PARRY))
			await body.animator.animation_finished
			body.invincible()
func _combo_frame() -> int:
	return sword.frame

func _update_player_fsm(delta: float) -> void:
	for action in input_buffer:
		if state == PlayerState.RUN:
			input_buffer[action] = maxf(0.0, input_buffer[action] - delta)
		if Input.is_action_just_pressed(action):
			input_buffer[action] = INPUT_BUFFER_TIME

	# Dash is the only action that interrupts an active state.
	if input_buffer["dash"] > 0.0:
		input_buffer["dash"] = 0.0
		_enter_dash()
		return

	if dash_visual_timer > 0.0:
		dash_visual_timer = maxf(0.0, dash_visual_timer - delta)
		var progress := 1.0 - dash_visual_timer / DASHCD
		dasherMat.set_shader_parameter("angle", -1.0 + 0.7 * progress)
		if is_zero_approx(dash_visual_timer):
			dasherAnchor.hide()

	match state:
		PlayerState.RUN:
			if input_buffer["attack"] > 0.0:
				input_buffer["attack"] = 0.0
				segment = 0
				_enter_attack()
			elif input_buffer["parry"] > 0.0:
				input_buffer["parry"] = 0.0
				_enter_guard()
			elif input_buffer["jump"] > 0.0:
				input_buffer["jump"] = 0.0
				_enter_jump()
		PlayerState.ATTACK:
			if attack_sword_timer >= 0.0:
				attack_sword_timer -= delta
				if attack_sword_timer <= 0.0:
					sword.visible = true
					sword.frame = 0
					sword.play("attack")
			if action_finished:
				segment += 1
				if input_buffer["attack"] > 0.0 && segment < MAXSEGMENT:
					input_buffer["attack"] = 0.0
					_enter_attack()
				else:
					_finish_action()
		PlayerState.PARRY:
			if action_finished:
				_finish_action()
		PlayerState.JUMP:
			if !jumper.is_playing():
				_finish_action()
		PlayerState.DASH:
			dash_timer -= delta
			if dash_timer <= 0.0:
				speed -= 5.0
				dash_visual_timer = DASHCD
				dasherAnchor.show()
				_enter_run()

func _enter_attack() -> void:
	action_finished = false
	hit_targets.clear()
	# Keep one speed for the entire combo, including the continuous sword effect.
	if segment == 0:
		comboAttackSpeed = attackSpeedMult
	state = PlayerState.ATTACK
	saved_action_speed = speed if segment == 0 else saved_action_speed
	speed = 0.0
	textureUseSpeed = false
	playerTexture.speed_scale = comboAttackSpeed
	sword.speed_scale = comboAttackSpeed
	player.position.y = 49
	segmentAnimationID = segment + 1
	playerTexture.play("attack%d" % segmentAnimationID)
	playAudio("swing%d.mp3" % segmentAnimationID)
	attack_sword_timer = 0.08 / comboAttackSpeed if segmentAnimationID == 1 else -1.0

func _enter_guard() -> void:
	action_finished = false
	hit_targets.clear()
	hurtShape.set_deferred("disabled", false)
	playerTexture.speed_scale = 1.0
	state = PlayerState.PARRY
	saved_action_speed = speed
	speed = 0.0
	textureUseSpeed = false
	playerTexture.play("parry")

func _enter_jump() -> void:
	state = PlayerState.JUMP
	jumper.play("jump")

func _enter_dash() -> void:
	dashBonusReady = true
	var interrupted_state: PlayerState = state
	state = PlayerState.DASH
	hurtShape.set_deferred("disabled", true)
	# Interrupting an action restores its normal pose and speed before applying dash.
	if interrupted_state == PlayerState.ATTACK || interrupted_state == PlayerState.PARRY:
		speed = saved_action_speed
		textureUseSpeed = true
	player.position.y = 93
	segment = 0
	attack_sword_timer = -1.0
	sword.visible = false
	sword.pause()
	playerTexture.play("run")
	jumper.stop()
	if interrupted_state != PlayerState.DASH:
		speed += 5.0
	dash_timer = DASH_TIME
	dash_visual_timer = 0.0
	dasherAnchor.hide()
	playAudio("dash.wav")

func _finish_action() -> void:
	if state == PlayerState.ATTACK || state == PlayerState.PARRY:
		speed = saved_action_speed
	hurtShape.set_deferred("disabled", true)
	textureUseSpeed = true
	segment = 0
	attack_sword_timer = -1.0
	sword.visible = false
	sword.pause()
	_enter_run()

func _enter_run() -> void:
	state = PlayerState.RUN
	player.position.y = 93
	textureUseSpeed = true
	if playerTexture.animation != "run":
		playerTexture.play("run")
func playAudio(fn: StringName):
	# Each sound owns its playback, so a new action cannot replace its tail.
	var voice := audio.duplicate() as AudioStreamPlayer2D
	voice.autoplay = false
	voice.stream = load("res://player/sound/%s" % fn)
	audio.get_parent().add_child(voice)
	voice.finished.connect(voice.queue_free)
	voice.play()
func scorePop(amount: float) -> void:
	var pop := (load("res://effects/score_pop.tscn") as PackedScene).instantiate() as Node2D
	pop.position = playerTexture.global_position + Vector2(40, -20)
	pop.setPopText("%d" % amount)
	add_child(pop)
func effectShoot(nam: StringName, pos: Vector2, rot: float = 0, scal: Vector2 = Vector2.ONE):
	var eff = (load("res://effects/%s.tscn" % nam) as PackedScene).instantiate() as Node2D
	eff.position = pos
	eff.rotation = rot
	eff.scale = scal
	add_child(eff)
	return eff
func getViewrect() -> Rect2:
	var tran = get_canvas_transform()
	return Rect2(-tran.get_origin() / tran.get_scale(), get_viewport_rect().size / tran.get_scale())
func shake(duration: float, indensity: float):
	var start = tick
	while tick - start <= duration:
		await get_tree().process_frame
		camera.offset = Vector2.from_angle(randf_range(-1, 1) * TAU) * randf_range(0, indensity)
static func getScore(mult: float):
	addScore(instance.easeDifficulty(SCOREPERSECOND * speed * mult * scoreMult * (2.0 if doubleScoreWaves > 0 else 1.0)))
static func addScore(amount: float) -> void:
	if amount <= 0.0: return
	score += amount
	instance.scorePop(amount)

# Reward IDs 0-3 retain the original rewards. New upgrades are 4-11.
func grant_reward(id: int) -> String:
	match id:
		0:
			defense += 20
			return "防御+20"
		1:
			scoreMult += 0.08
			return "伤害+8%"
		2:
			hp = minf(hp + 15, maxHp)
			return "恢复15点HP"
		3:
			attackSpeedMult += 0.1
			return "攻击速度+10%"
		4:
			parryHeal += 3
			return "完美格挡时恢复3点HP"
		5:
			thirdHitBonus += 0.20
			return "普攻第三段伤害+20%"
		6:
			shields += 1
			return "获得一个护盾"
		7:
			dashHitBonus += 0.30
			return "冲刺后的攻击伤害+30%"
		8:
			cleanWaveReward = true
			cleanWaves = 0
			return "每三次无伤通过波次，获得1个额外加成"
		9:
			firstMissGuard = true
			return "每波首次受到的伤害-50%"
		10:
			maxHp += 10
			hp = minf(hp + 10, maxHp)
			return "生命上限+10"
		11:
			doubleScoreWaves += 3
			return "接下来的3波中伤害+100%"
		12:
			speed /= 1.4
			scoreMult *= 1.4
			return "速度-40%但得分+40%"
	return ""

func roll_reward() -> String:
	# Basic rewards are common; double score is rare. Do not roll owned one-time upgrades.
	var pool: Array[int] = [0, 0, 0, 1, 1, 1, 2, 2, 2, 3, 3, 3, 4, 4, 5, 5, 7, 7, 10, 10, 11, 12, 12]
	if not cleanWaveReward: pool.append(8)
	if not firstMissGuard: pool.append(9)
	if shields == 0:
		pool.append(6)
		pool.append(6)
	return grant_reward(pool.pick_random())

func finish_wave() -> void:
	# Expire the wave just completed before rolling rewards for the next wave.
	doubleScoreWaves = maxi(0, doubleScoreWaves - 1)
	var extra := false
	if cleanWaveReward:
		cleanWaves = cleanWaves + 1 if wavePerfect else 0
		if cleanWaves >= 3:
			cleanWaves = 0
			extra = true
	var reward_count := randi_range(1, maxi(1, roundi(difficulty)))
	var rewards: Array[String] = []
	for i in range(reward_count):
		rewards.append(roll_reward())
	if extra:
		rewards.append(roll_reward())
	tiper.text = "Wave cleared! %d reward(s):\n%s" % [rewards.size(), "\n".join(rewards)]

func reward_hit(body: Enemy, by: Enemy.DefenseType) -> float:
	if body.killing: return 0.0
	if body.defenseType != by:
		wavePerfect = false
		if by == Enemy.DefenseType.ATTACK: dashBonusReady = false
		if not specialWave:
			if comboCount > 0: combo_stop()
			comboCount = 0
		return 0.0
	comboCount += 1
	var combo_mult := 1.0
	if comboCount >= 2:
		combo_pop()
		combo_mult = 1.0 + (comboCount - 1) * easeDifficulty(0.1)
	var hit_score_mult := 1.0
	if by == Enemy.DefenseType.PARRY:
		hp = minf(maxHp, hp + parryHeal)
		hit_score_mult = 4.0
	elif by == Enemy.DefenseType.ATTACK:
		hit_score_mult = [1.0, 1.5, 2.0][clampi(segmentAnimationID - 1, 0, 2)]
		if segmentAnimationID == 3: hit_score_mult += thirdHitBonus
		if dashBonusReady:
			hit_score_mult += dashHitBonus
			dashBonusReady = false
	# Freeze the value before Enemy's delayed death; attack sets global speed to zero.
	return SCOREPERSECOND * maxf(saved_action_speed, 1.0) * 10 * scoreMult * hit_score_mult * combo_mult * (2.0 if doubleScoreWaves > 0 else 1.0) * (2.0 if specialWave else 1.0)

func combo_pop() -> void:
	comboLabel.text = "Combo x%d" % (comboCount - 1)
	bonusLabel.text = "+%d%%" % roundi((comboCount - 1) * easeDifficulty(0.1) * 100.0)
	comboGroup.visible = true
	comboGroup.position.x = 40.0
	if comboTween: comboTween.kill()
	comboGroup.scale = Vector2.ONE * 0.2
	comboTween = create_tween()
	comboTween.tween_property(comboGroup, "scale", Vector2.ONE * 1.4, 0.3).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	comboTween.tween_property(comboGroup, "scale", Vector2.ONE, 0.2)
	comboTween.tween_callback(combo_breathe)

func combo_breathe() -> void:
	comboTween = create_tween().set_loops()
	comboTween.tween_property(comboGroup, "scale", Vector2.ONE * 1.08, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	comboTween.tween_property(comboGroup, "scale", Vector2.ONE, 0.9).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)

func combo_stop() -> void:
	if comboTween: comboTween.kill()
	comboTween = create_tween()
	comboTween.tween_property(comboGroup, "position:x", -comboHBox.size.x - 40.0, 0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)

func special_pop() -> void:
	specialLabel.visible = true
	if specialTween: specialTween.kill()
	specialLabel.scale = Vector2.ONE * 0.2
	specialLabel.modulate.a = 0.0
	specialTween = create_tween()
	specialTween.tween_property(specialLabel, "scale", Vector2.ONE, 0.4).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	specialTween.parallel().tween_property(specialLabel, "modulate:a", 1.0, 0.2)
	specialTween.tween_interval(1.4)
	specialTween.tween_property(specialLabel, "modulate:a", 0.0, 0.3)
	specialTween.tween_callback(func(): specialLabel.visible = false)

func miss_enemy(amount: float) -> void:
	wavePerfect = false
	if firstMissGuard and not missedThisWave: amount *= 0.5
	missedThisWave = true
	hurt(amount)

func _import_sheet(path: String) -> void:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		_show_sheet_error("Cannot read this file. Please choose another file.")
		return
	var text := file.get_as_text()
	if text.strip_edges().is_empty():
		_show_sheet_error("This file is empty. Please choose another file.")
		return
	useSheet = text
	sheetBasePath = path.get_base_dir()
	importBtn.text = "Sheet: " + path.get_file()

func _show_sheet_error(message: String) -> void:
	sheetError.dialog_text = message
	sheetError.popup_centered()
