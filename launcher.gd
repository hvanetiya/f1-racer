extends Node3D

const Goal = preload("res://challenge.gd")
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
		elif setup.panel.visible:
			setup.panel.close.call_deferred()
		elif not game:
			setup.back.call_deferred()


func _input(event: InputEvent) -> void:
	if setup.panel.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		setup.panel.close()
	elif aids.visible and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		aids.close()
	elif not game and event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
		setup.back()


func _start() -> void:
	if is_instance_valid(game):
		return
	if setup.mode == Goal.GP and not setup.garage.config.ready():
		setup.reset_loading()
		return
	game = Track.instantiate()
	game.race.goal.mode = setup.mode
	game.race.goal.level = setup.stages[setup.mode]
	game.weekend = setup.garage.config
	var selection: int = setup.selected
	if setup.mode != Goal.GP:
		selection = Goal.TRACKS[setup.mode]
		var kit := preload("res://weekend.gd").new()
		kit.save_path = ""
		kit.paint = setup.garage.config.paint
		kit.tyre = 0
		game.weekend = kit
		if setup.garage.config.save_path.is_empty():
			game.race.goal.save_path = ""
	game.get_node("Circuit").weekend = game.weekend
	game.get_node("Circuit").selection = selection
	game.race.difficulty = setup.difficulty if setup.mode == Goal.GP else 1
	game.aids_panel = aids
	game.get_node("HUD/Timing").aids_requested.connect(aids.open)
	_apply()
	game.race.laps = setup.laps if setup.mode == Goal.GP else (2 if setup.mode == Goal.KNOCKOUT else 1)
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
