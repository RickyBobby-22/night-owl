extends Node2D
# One drawing pass. main.gd hands it a callable; dynamic passes are redrawn every frame.
var paint: Callable

func _draw() -> void:
	paint.call(self)
