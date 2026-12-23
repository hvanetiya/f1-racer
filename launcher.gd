extends Node3D

const Track = preload("res://main.tscn")
@onready var setup := $Menu/Setup
var game: Node3D
var aids := preload("res://driving_aids.gd").new()


func _ready() -> void:
	# Keep the existing Godot user directory and Android package for upgrades.
	get_window().title = "Formula Sprint"
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	layer.add_child(aids)
	setup.start.connect(_start)
	setup.aids_requested.connect(aids.open)
	aids.applied.connect(_apply)
	_apply()


func _apply() -> void:
	setup.summary = "Steering  %s     /     Brake  %s" % [aids.LEVELS[aids.choices[0]], aids.LEVELS[aids.choices[1]]]
	setup.speed_label = aids.SPEEDS[aids.choices[2]]
	setup.queue_redraw()
	if not is_instance_valid(game):
		return
	game.race.assist = aids.choices[0]
	game.race.brake_assist = aids.choices[1]
	game.race.speed_assist = aids.choices[2]
	game.race.set_guide(aids.choices[3] == 1)
	game.get_node("HUD/Controls").tilt = aids.tilt


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST and is_node_ready():
		if aids.visible:
			aids.close.call_deferred()
		elif setup.garage.visible:
			setup.garage.close.call_deferred()
		elif setup.panel.visible:
			setup.panel.close.call_deferred()


func _input(event: InputEvent) -> void:
	if setup.garage.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		setup.garage.close()
	elif setup.panel.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		setup.panel.close()
	elif aids.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		aids.close()


func _start() -> void:
	if is_instance_valid(game):
		return
	if not setup.garage.config.ready():
		setup.reset_loading()
		setup.garage.open()
		return
	game = Track.instantiate()
	game.weekend = setup.garage.config
	game.get_node("Circuit").weekend = game.weekend
	game.get_node("Circuit").selection = setup.selected
	game.race.difficulty = setup.difficulty
	game.aids_panel = aids
	game.get_node("HUD/Timing").aids_requested.connect(aids.open)
	_apply()
	game.race.laps = setup.laps
	game.graphics = setup.graphics
	game.get_node("Circuit").high_quality = setup.graphics.preset() >= 2
	game.exit_requested.connect(_return_to_menu)
	$Menu.hide()
	add_child(game)


func _return_to_menu() -> void:
	if not is_instance_valid(game):
		return
	game.get_node("HUD").hide()
	game.release_graphics()
	game.queue_free()
	game = null
	$Menu.show()
	setup.reset_loading()
	if not setup.garage.config.ready():
		setup.garage.open()
