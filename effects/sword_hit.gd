extends Node2D
@onready var particles: GPUParticles2D = $%Particle
@onready var audio: AudioStreamPlayer2D = $%Audio
func _ready() -> void:
	particles.emitting = true
	audio.play()
