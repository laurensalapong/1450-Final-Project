
extends Node2D

var crates_collected: int = 0
var total_crates: int = 8
var level_complete: bool = false

@onready var crate_label = $HUD/CrateLabel
@onready var return_message = $HUD/ReturnMessage
@onready var level_complete_label = $HUD/LevelCompleteLabel

func _ready():
	update_crate_counter()
	return_message.visible = false
	level_complete_label.visible = false

func collect_crate():
	if crates_collected >= total_crates:
		return

	crates_collected += 1
	update_crate_counter()

	if crates_collected == total_crates:
		return_message.visible = true

func update_crate_counter():
	crate_label.text = "CRATES: %d/%d" % [crates_collected, total_crates]

func try_complete_level():
	if level_complete:
		return

	if crates_collected == total_crates:
		complete_level()

func complete_level():
	level_complete = true
	return_message.visible = false
	level_complete_label.visible = true
	get_tree().paused = true
