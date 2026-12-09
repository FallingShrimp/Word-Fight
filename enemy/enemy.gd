extends RigidBody2D
class_name Enemy
enum DefenseType {
	ATTACK,
	PARRY
}
@onready var hitbox: CollisionShape2D = $%Hitbox
@onready var box: Control = $%Box
@onready var animator: AnimationPlayer = $%Hurter
@onready var textLabel: Label = $%Text
var defenseType: DefenseType = DefenseType.ATTACK
var shape: RectangleShape2D
var wordName: StringName
var word: WordParser.Word = null
var killing: bool = false
var hurtTween: Tween
func _ready() -> void:
	if Engine.is_editor_hint(): return
	shape = hitbox.shape
	if is_instance_valid(word):
		textLabel.text = wordName
		await get_tree().process_frame
		shape.size = box.size
	add_to_group("enemies")
func _physics_process(_delta: float) -> void:
	if Engine.is_editor_hint(): return
	if !killing:
		apply_central_force(Vector2.LEFT * 1000 * (WorldManager.speed + WorldManager.playerSpeed) / 2)
func kill(by: DefenseType, earned_score: float = -1.0):
	if killing: return
	if by == defenseType:
		killing = true
		if earned_score >= 0.0:
			WorldManager.addScore(earned_score)
		else:
			WorldManager.getScore(10)
		await get_tree().create_timer(1).timeout
		linear_velocity = Vector2.ZERO
		apply_central_impulse(Vector2(0, -10000))
		await get_tree().create_timer(1).timeout
		queue_free()
	else:
		killing = true
		await animator.animation_finished
		linear_velocity = Vector2.ZERO
		WorldManager.instance.miss_enemy(WorldManager.instance.easeDifficulty(randf_range(15, 30)) * (2.0 if WorldManager.instance.specialWave else 1.0))
		apply_central_impulse(Vector2.LEFT * 10000)
func playHurt() -> void:
	animator.play("hurt")
	if hurtTween: hurtTween.kill()
	hurtTween = create_tween()
	hurtTween.tween_property(box, "scale:x", -0.5, 0.1).from(1.0).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	hurtTween.tween_property(box, "scale:x", 1.0, 0.5).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
func invincible():
	hitbox.set_deferred("disabled", true)
	modulate.a *= 0.75
static func craete(nam: StringName, worm: WordParser.Word):
	var instance = preload("res://enemy/enemy.tscn").instantiate() as Enemy
	instance.wordName = nam
	instance.word = worm
	return instance
