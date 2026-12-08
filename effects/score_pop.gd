extends Node2D
const POP_OFFSET := Vector2(300, -200)
const POP_TIME := 0.6
const HOLD_TIME := 0.5
const FADE_TIME := 0.2
@onready var textLabel: Label = $%Text
var popText := ""
func _ready() -> void:
	position += Vector2.from_angle(randf() * TAU) * randf_range(100, 300)
	textLabel.text = popText
	var tw := create_tween()
	tw.set_parallel(true)
	tw.tween_property(textLabel, "position", textLabel.position + POP_OFFSET, POP_TIME).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.tween_property(textLabel, "scale", Vector2.ONE, POP_TIME).from(Vector2(0.4, 0.4)).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	tw.chain().tween_interval(HOLD_TIME)
	tw.chain().tween_property(self, "modulate:a", 0.0, FADE_TIME)
	tw.chain().tween_callback(queue_free)
func setPopText(v: String) -> void:
	popText = v
