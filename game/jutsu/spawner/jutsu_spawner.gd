class_name JutsuSpawner
extends Node
## Turns a JutsuCast into nodes: instantiates the jutsu's shape scene, hands it the cast, and
## adds it to the world. It knows nothing about specific jutsu or natures.

signal jutsu_spawned(shape: Node3D, cast: JutsuCast)

## Where shapes are added. Defaults to this node's parent.
@export var world: Node


func spawn(cast: JutsuCast) -> Node3D:
	if cast == null or cast.jutsu == null:
		return null
	var scene: PackedScene = cast.jutsu.shape_scene
	if scene == null:
		push_warning("JutsuSpawner: %s has no shape_scene" % cast.jutsu.id)
		return null
	var shape := scene.instantiate() as Node3D
	if shape == null:
		push_warning("JutsuSpawner: %s's shape scene root isn't a Node3D" % cast.jutsu.id)
		return null
	if shape.has_method("setup"):
		shape.setup(cast)
	var parent: Node = world if world != null else get_parent()
	parent.add_child(shape)
	jutsu_spawned.emit(shape, cast)
	return shape
