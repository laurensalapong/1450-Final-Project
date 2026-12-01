
extends CharacterBody2D

const SPEED = 200.0
const BUBBLE = preload("res://bubble.tscn")

@onready var animated_sprite = $AnimatedSprite2D
@onready var bubble_timer = $BubbleTimer
@onready var flashlight_beam = $FlashlightBeam

@onready var oxygen_bar = get_tree().current_scene.get_node("HUD/OxygenBar")
@onready var health_bar = get_tree().current_scene.get_node("HUD/HealthBar")
@onready var game_over_label = get_tree().current_scene.get_node("HUD/GameOverLabel")
@onready var inventory_grid = get_tree().current_scene.get_node("HUD/InventoryPanel/GridContainer")

var idle_time = 0.0
var sprite_start_y = 0.0

var jump: Tween
var jump_offset_y = 0.0

var damage: Tween
var damage_jump: Tween
var damage_offset_y = 0.0

var health = 100.0
var max_health = 100.0

var oxygen = 100.0
var max_oxygen = 100.0
var oxygen_drain_rate = 2.0
var oxygen_damage_rate = 10.0

var invulnerability_duration = 1.0
var invulnerability_timer = 0.0

var inventory = {}
var inventory_slots = []

var is_dead = false

func _ready():
	sprite_start_y = animated_sprite.position.y

	bubble_timer.timeout.connect(_on_bubble_timer_timeout)

	# Flashlight
	flashlight_beam.polygon = PackedVector2Array([
		Vector2(0, -8),
		Vector2(110, -32),
		Vector2(110, 32),
		Vector2(0, 8)
	])

	flashlight_beam.color = Color(1.0, 0.95, 0.6, 0.22)
	flashlight_beam.position = Vector2(8, 0)
	flashlight_beam.z_index = -1
	flashlight_beam.visible = false

	# Health bar
	health_bar.min_value = 0
	health_bar.max_value = max_health
	health_bar.value = health

	# Oxygen bar
	oxygen_bar.min_value = 0
	oxygen_bar.max_value = max_oxygen
	oxygen_bar.value = oxygen

	# Game over
	game_over_label.text = "GAME OVER"
	game_over_label.visible = false

	# Inventory slots
	for slot in inventory_grid.get_children():
		inventory_slots.append(slot)

func _physics_process(delta: float) -> void:
	if is_dead:
		velocity = Vector2.ZERO
		return

	var direction = Input.get_axis("ui_left", "ui_right")

	velocity.x = direction * SPEED
	velocity.y = 0

	# Face movement direction
	if direction < 0:
		animated_sprite.flip_h = true
	elif direction > 0:
		animated_sprite.flip_h = false

	# Flashlight direction
	flashlight_beam.scale.x = -1 if animated_sprite.flip_h else 1

	# Walking animation
	if direction != 0:
		animated_sprite.play("new_animation")
	else:
		animated_sprite.stop()
		animated_sprite.frame = 0

	# Underwater bobbing
	idle_time += delta
	var bob_offset = sin(idle_time * 4.0) * 4.0

	animated_sprite.position.y = (
		sprite_start_y
		+ bob_offset
		+ damage_offset_y
		+ jump_offset_y
	)

	# Oxygen
	drain_oxygen(delta)

	if oxygen <= 0:
		health -= oxygen_damage_rate * delta
		health = max(health, 0)
		update_health_bar()

		if health <= 0:
			die()

	oxygen_bar.value = oxygen

	move_and_slide()


func _process(delta: float) -> void:
	if invulnerability_timer > 0:
		invulnerability_timer -= delta
		animated_sprite.visible = int(invulnerability_timer * 10.0) % 2 == 0
	else:
		animated_sprite.visible = true


func _unhandled_input(event: InputEvent) -> void:
	if is_dead:
		return

	if event is InputEventKey and event.pressed and not event.echo:

		if event.keycode == KEY_F:
			flashlight_beam.visible = not flashlight_beam.visible

		if event.keycode == KEY_H:
			take_damage(20)

		if event.keycode == KEY_SPACE:
			play_jump()

		if event.keycode == KEY_E:
			add_item("Artifact")


# Bubbles
func _on_bubble_timer_timeout():
	if is_dead:
		return

	var bubble = BUBBLE.instantiate()
	get_tree().current_scene.add_child(bubble)
	bubble.global_position = global_position + Vector2(-10, -5)


# Damage
func take_damage(amount: float = 20.0):
	if is_dead or invulnerability_timer > 0:
		return

	health -= amount
	health = max(health, 0)

	update_health_bar()
	play_damage()

	invulnerability_timer = invulnerability_duration

	if health <= 0:
		die()

func update_health_bar():
	health_bar.value = health

func play_damage():
	if damage and damage.is_running():
		damage.kill()

	if damage_jump and damage_jump.is_running():
		damage_jump.kill()

	animated_sprite.modulate = Color(1, 0.2, 0.2)

	damage = create_tween()
	damage.tween_property(
		animated_sprite,
		"modulate",
		Color.WHITE,
		0.3
	)

	damage_jump = create_tween()
	damage_jump.tween_property(
		self,
		"damage_offset_y",
		-15.0,
		0.12
	)

	damage_jump.tween_property(
		self,
		"damage_offset_y",
		0.0,
		0.18
	)

# Jump
func play_jump():
	if jump and jump.is_running():
		jump.kill()

	jump = create_tween()

	jump.tween_property(
		self,
		"jump_offset_y",
		-50.0,
		0.35
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

	jump.tween_property(
		self,
		"jump_offset_y",
		0.0,
		0.45
	).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


# Oxygen
func drain_oxygen(delta):
	oxygen -= oxygen_drain_rate * delta
	oxygen = max(oxygen, 0)


func refill_oxygen(amount: float):
	if is_dead:
		return

	oxygen += amount
	oxygen = min(oxygen, max_oxygen)
	oxygen_bar.value = oxygen


# Healing
func heal(amount: float):
	if is_dead:
		return

	health += amount
	health = min(health, max_health)
	update_health_bar()

# Inventory
func add_item(item_name: String, icon: Texture2D = null):
	if is_dead:
		return

	if inventory.size() >= inventory_slots.size():
		print("Inventory is full!")
		return

	inventory[item_name] = icon
	update_inventory_display()

func remove_item(item_name: String):
	if not inventory.has(item_name):
		return

	inventory.erase(item_name)
	update_inventory_display()

func update_inventory_display():
	for i in range(inventory_slots.size()):
		var slot = inventory_slots[i]

		for child in slot.get_children():
			child.queue_free()

	var index = 0

	for item_name in inventory:
		if index >= inventory_slots.size():
			break

		var icon = inventory[item_name]

		if icon != null:
			var texture_rect = TextureRect.new()
			texture_rect.texture = icon
			texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			texture_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			inventory_slots[index].add_child(texture_rect)

		index += 1

# Death
func die():
	if is_dead:
		return

	is_dead = true
	velocity = Vector2.ZERO

	bubble_timer.stop()
	flashlight_beam.visible = false

	animated_sprite.visible = true
	animated_sprite.modulate = Color.WHITE
	animated_sprite.stop()

	game_over_label.visible = true
