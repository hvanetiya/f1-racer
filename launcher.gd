extends Node3D

const Track = preload("res://main.tscn")
@onready var setup := $Menu/Setup
var game: Node3D


func _ready() -> void:
	setup.start.connect(_start)


func _start() -> void:
	if is_instance_valid(game):
		return
	game = Track.instantiate()
	game.get_node("Circuit").selection = setup.selected
	game.race.difficulty = setup.difficulty
	game.race.laps = setup.laps
	game.exit_requested.connect(_return_to_menu)
	$Menu.hide()
	add_child(game)


func _return_to_menu() -> void:
	game.queue_free()
	game = null
	$Menu.show()
	setup.loading = false
	setup.queue_redraw()
