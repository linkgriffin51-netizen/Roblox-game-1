extends Control
# A first screen to prove the GitHub pipeline works. Change BUILD in the repo,
# `git pull`, and this number changes in Godot.

const BUILD := 2

func _ready() -> void:
	$Label.text = "Pipeline connected\nbuild %d" % BUILD
	print("Water Dreams: build ", BUILD)
