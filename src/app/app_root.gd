class_name AppRoot
extends Node

const TITLE_SCENE: PackedScene = preload("res://src/ui/screens/title_screen.tscn")
const LOCKER_SCENE: PackedScene = preload("res://src/ui/screens/locker_screen.tscn")
const MATCH_SCENE: PackedScene = preload("res://src/gameplay/match/match_scene.tscn")

var _current_scene: Node


func _ready() -> void:
	GameBus.request_start_match.connect(_on_start_match)
	GameBus.request_start_practice.connect(_on_start_practice)
	GameBus.request_open_locker.connect(_on_open_locker)
	GameBus.request_return_to_title.connect(_on_return_to_title)
	_swap_scene(TITLE_SCENE.instantiate())


func _on_start_match(mode_id: StringName) -> void:
	var m := MATCH_SCENE.instantiate() as MatchController
	m.initial_mode_id = mode_id
	m.practice_mode = false
	_swap_scene(m)


func _on_start_practice() -> void:
	var m := MATCH_SCENE.instantiate() as MatchController
	m.initial_mode_id = &"1v1"
	m.practice_mode = true
	_swap_scene(m)


func _on_open_locker() -> void:
	_swap_scene(LOCKER_SCENE.instantiate())


func _on_return_to_title() -> void:
	_swap_scene(TITLE_SCENE.instantiate())


func _swap_scene(next_scene: Node) -> void:
	if _current_scene != null:
		_current_scene.queue_free()
	_current_scene = next_scene
	add_child(_current_scene)
