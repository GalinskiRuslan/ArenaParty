# Пустая главная сцена: заводит стенд отдельным узлом в корне, чтобы он пережил смену сцен.
extends Node

func _ready() -> void:
	var runner := Node.new()
	runner.set_script(load("res://_sim_runner.gd"))
	get_tree().root.add_child.call_deferred(runner)
