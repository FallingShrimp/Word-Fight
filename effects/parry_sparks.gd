extends Node2D
@onready var P:GPUParticles2D=$%P
func _ready() -> void:
	P.emitting=true
