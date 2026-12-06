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
@onready var hpbar: ProgressBar = $%HPBar
@onready var hplabel: Label = $%HP
@onready var tiper: Label = $%Tiper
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
var spawnTick = 0
var input_buffer := {"attack": 0.0, "parry": 0.0, "dash": 0.0, "jump": 0.0}
var dash_timer := 0.0
var dash_visual_timer := 0.0
var attack_sword_timer := -1.0
var saved_action_speed := 1.0
var action_finished := false
var hit_targets: Array[int] = []
func _ready() -> void:
	if Engine.is_editor_hint(): return
	attractor = $%Attractor
	dasherMat = dasher.material
	playerTexture.play("run")
	playerTexture.animation_finished.connect(func(): action_finished = true)
	attackBox.body_entered.connect(attackTest)
	hurtbox.body_entered.connect(parryTest)
	parser.parseFile("res://sheets/PEP_选必一.txt")
	parser.words.erase(&"")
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
	score += SCOREPERSECOND * speed * delta
	scorer.text = "%d"%score
	if tick - spawnTick > 3:
		var count = get_tree().get_node_count_in_group("enemies")
		if count > 0:
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy is Enemy:
					if enemy.position.x < getViewrect().position.x:
						hurt(randf_range(10, 20))
						enemy.queue_free()
		else:
			generateQuestion("【%s】", parser.words.keys().pick_random(), 4)
			var reward = "no reward.."
			match randi_range(0, 3):
				0:
					reward = "less 10% damage"
					defense += 10
				1:
					reward = "extra 8% scores"
					scoreMult += 0.08
				2:
					reward = "+15 HP"
					hp = clamp(hp + 10, 0, maxHp)
				3:
					reward = "extra 15% attack speed"
					attackSpeedMult += 0.15
			tiper.text = "Wave cleared! You got %s." % reward
	speed += 0.05 * delta
	uiHp = lerpf(uiHp, hp, 0.1)
	hpbar.max_value = maxHp
	hpbar.value = uiHp
	var uiprogress = hp / maxHp
	hplabel.text = "%.1f%%" % (uiprogress * 100)
	layer.modulate.a = 1 - uiprogress
func generateQuestion(template: String, word: StringName, answerCount: int):
	questionLabel.text = template % word
	var quest = parser.words[word]
	var truthAnswer = quest.childrens.pick_random()
	var answers = [truthAnswer]
	while len(answers) < answerCount:
		var key = parser.words.keys().pick_random() as StringName
		var value = parser.words[key] as WordParser.Word
		if value.type != quest.type && key not in quest.childrens:
			answers.append(key)
	answers.shuffle()
	var i = 0
	for answerWord in answers:
		var enemy = Enemy.craete(answerWord, parser.words[answerWord])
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
	var total = amount / (1 + defense / 100)
	hp -= total
	if hp < 0:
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
			body.animator.play("hurt")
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
			body.kill(Enemy.DefenseType.ATTACK)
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
			body.animator.play("hurt")
			body.apply_central_impulse(Vector2(2000, 0))
			body.kill(Enemy.DefenseType.PARRY)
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
	var interrupted_state: PlayerState = state
	state = PlayerState.DASH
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
func effectShoot(nam: StringName, pos: Vector2, rot: float = 0, scal: Vector2 = Vector2.ONE):
	var instance = (load("res://effects/%s.tscn" % nam) as PackedScene).instantiate() as Node2D
	instance.position = pos
	instance.rotation = rot
	instance.scale = scal
	add_child(instance)
	return instance
func getViewrect() -> Rect2:
	var tran = get_canvas_transform()
	return Rect2(-tran.get_origin() / tran.get_scale(), get_viewport_rect().size / tran.get_scale())
func shake(duration: float, indensity: float):
	var start = tick
	while tick - start <= duration:
		await get_tree().process_frame
		camera.offset = Vector2.from_angle(randf_range(-1, 1) * TAU) * randf_range(0, indensity)
static func getScore(mult: float):
	score += SCOREPERSECOND * speed * mult * scoreMult
