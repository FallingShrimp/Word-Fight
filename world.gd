@tool
extends Node2D
class_name WorldManager
const SPEEDLERP = 0.1
const MAXSEGMENT = 3
const DASHCD = 1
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
var state = "run"
var dasherMat: ShaderMaterial
var segment = 0
var currentSpeed = 1
var textureUseSpeed = true
var tick = 0
var segmentAnimationID = 1
var willNextSegment = false
var spawnTick = 0
func _ready() -> void:
	if Engine.is_editor_hint(): return
	attractor = $%Attractor
	dasherMat = dasher.material
	inputAttackLoop()
	inputDashLoop()
	inputJumpLoop()
	inputParryLoop()
	attackBox.body_entered.connect(attackTest)
	hurtbox.body_entered.connect(parryTest)
	parser.parseFile("res://sheets/PEP_选必一_Unit1.txt")
func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint(): return
	tick += delta
	currentSpeed = lerpf(currentSpeed, speed, SPEEDLERP)
	if textureUseSpeed:
		playerTexture.speed_scale = currentSpeed
	animator.speed_scale = currentSpeed
	trail.speed_scale = currentSpeed
	trail.amount_ratio = currentSpeed
	attackHitbox.disabled = !sword.is_playing() || playerTexture.frame >= SEGMENTHITBOX[segmentAnimationID]["start"] && playerTexture.frame <= SEGMENTHITBOX[segmentAnimationID]["end"]
	score += SCOREPERSECOND * speed * delta
	scorer.text = "分数：%d\n分数倍率：%.1f%%" % [score, speed * 100]
	if tick - spawnTick > 2:
		var count = get_tree().get_node_count_in_group("enemies")
		if count > 0:
			for enemy in get_tree().get_nodes_in_group("enemies"):
				if enemy is Enemy:
					if enemy.position.x < getViewrect().position.x:
						enemy.queue_free()
		else:
			generateQuestion("【%s】的意思是？", parser.words.keys().pick_random(), 4)
	speed += 0.05 * delta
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
func extreme():
	extremeAnimator.stop()
	extremeAnimator.play("extreme")
func attackTest(body: Node):
	if body is Enemy:
		if state == "attack":
			state = "run"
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
			await get_tree().create_timer(1.0 / 15).timeout
			get_tree().paused = false
			body.kill(Enemy.DefenseType.ATTACK)
func parryTest(body: Node):
	if body is Enemy:
		if state == "parry":
			state = "run"
			extreme()
			effectShoot("Parry", parryer.global_position)
			effectShoot("ParrySparks", parryer.global_position)
			shake(0.3, 30)
			body.animator.play("parry")
			body.apply_central_impulse(Vector2(2000, 0))
			body.kill(Enemy.DefenseType.PARRY)
func inputJumpLoop():
	if !Engine.is_editor_hint():
		while true:
			await get_tree().process_frame
			if state == "run" && Input.is_action_just_pressed("jump"):
				state = "jump"
				jumper.play("jump")
				await jumper.animation_finished
				state = "run"
func inputDashLoop():
	if !Engine.is_editor_hint():
		while true:
			await get_tree().process_frame
			if state == "run" && Input.is_action_just_pressed("dash"):
				state = "dash"
				playAudio("dash.wav")
				speed += 5
				await get_tree().create_timer(0.2).timeout
				speed -= 5
				state = "run"
				var start = tick
				dasherAnchor.show()
				while tick - start < DASHCD:
					await get_tree().process_frame
					var progress = (tick - start) / DASHCD
					dasherMat.set_shader_parameter("angle", -1 + 0.7 * progress)
				dasherAnchor.hide()
func inputAttackLoop():
	if !Engine.is_editor_hint():
		willNextSegment = false
		var final = speed
		while true:
			await get_tree().process_frame
			if state in ["run", "attack"] && (willNextSegment || Input.is_action_just_pressed("attack")):
				state = "attack"
				if !willNextSegment:
					final = speed
				speed = 0
				willNextSegment = false
				textureUseSpeed = false
				playerTexture.speed_scale = 1
				player.position.y = 49
				segmentAnimationID = segment % MAXSEGMENT + 1
				var start = tick
				var started = false
				playerTexture.play("attack%d" % segmentAnimationID)
				playAudio("swing%d.mp3" % segmentAnimationID)
				while playerTexture.is_playing():
					await get_tree().process_frame
					if !started && segmentAnimationID == 1:
						if tick - start >= 0.08:
							sword.visible = true
							sword.frame = 0
							sword.play("attack")
							started = true
					if Input.is_action_just_pressed("attack"):
						willNextSegment = true
				segment += 1
				if !willNextSegment:
					player.position.y = 93
					segment = 0
					playerTexture.play("run")
					speed = final
					textureUseSpeed = true
					sword.visible = false
					sword.pause()
func inputParryLoop():
	if !Engine.is_editor_hint():
		while true:
			await get_tree().process_frame
			if state in ["run", "attack"] && Input.is_action_just_pressed("parry"):
				state = "parry"
				var final = speed
				speed = 0
				textureUseSpeed = false
				playerTexture.play("parry")
				await playerTexture.animation_finished
				playerTexture.play("run")
				speed = final
				textureUseSpeed = true
func playAudio(fn: StringName):
	audio.stream = load("res://player/sound/%s" % fn)
	audio.play()
	await audio.finished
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
	score += SCOREPERSECOND * speed * mult
