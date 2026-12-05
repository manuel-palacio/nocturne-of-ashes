class_name SoundPoint
extends Node3D
## A sound a room keeps playing at a place in it: a torch, the forge, the well, a seal's hum. Put one in
## a room's scene (by hand or by a room's generator) with `sound` naming a bed of the sound table
## (`SoundTable`, "beds"); it loops there, heard by distance from the camera's focus, on the Ambience
## bus, from the first input on (`AudioLayer`), and stops with the room. Its level can be driven from
## 0 to 1: by the room's fight clock (`driven_by` "fight_clock": the ninth seal's hum rising as the seal
## fills), or by name through `AudioLayer.drive()` (`layer`). Without a layer or a driver it plays at its
## level.

## The bed of the sound table it plays.
@export var sound: StringName = &""
## Added to the bed's own level, in decibels.
@export var volume_db: float = 0.0
## "" for none, or "fight_clock": the room's fight clock, 0 to 1, drives its level.
@export var driven_by: StringName = &""
## A name `AudioLayer.drive()` drives its level by; empty for none.
@export var layer: StringName = &""

## The level it is driven to, 0 to 1 (1 when nothing drives it).
var drive: float = 1.0


func _ready() -> void:
	var audio: Node = get_node_or_null(^"/root/Audio")
	if audio != null and audio.has_method(&"add_point"):
		audio.add_point(self)
