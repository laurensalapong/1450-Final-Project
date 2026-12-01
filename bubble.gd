extends Node2D

var rise_speed = 45.0
var life = 2.5

func _process(delta):
	position.y -= rise_speed * delta
	life -= delta

	if life <= 0:
		queue_free()

func _draw():
	draw_circle(Vector2.ZERO, 4.0, Color(0.65, 0.9, 1.0, 0.25))
	draw_arc(Vector2.ZERO, 4.0, 0, TAU, 24, Color(0.8, 0.95, 1.0), 1.2)
	draw_circle(Vector2(-1.2, -1.2), 1.0, Color.WHITE)
