extends Area2D

@export var oxygen_refill: float = 100.0

func _ready():
	body_entered.connect(_on_body_entered)

func _on_body_entered(body):
	if body.is_in_group("player"):
		if body.oxygen >= body.max_oxygen:
			return
		body.refill_oxygen(oxygen_refill)
		queue_free()
