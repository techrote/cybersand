extends Node

## Holds the rectangles of the body above it, which live in the physics server alone.
## A scene node for every rectangle cost four times what the solver asks for it, and a piece
## of a hundred and sixty made the solver build itself again for each one as it arrived.
## The server frees no shapes with a body, so they go when this node does: with its body.
const KEEPER := "ServedCover"
const NATIVE := &"CyberNativeCellWorld"


static func available() -> bool:
	return ClassDB.class_exists(NATIVE) and ClassDB.class_has_method(NATIVE,&"cover_install")


## Puts a keeper under a body that has none. The cover itself is the native cover_install.
static func keep(body: PhysicsBody2D) -> void:
	var keeper: Node = (load("res://scripts/served_cover.gd") as GDScript).new()
	keeper.name = KEEPER
	body.add_child(keeper)


static func drop(body: PhysicsBody2D) -> void:
	var keeper: Node = body.get_node_or_null(KEEPER)
	if keeper != null: keeper.free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE and get_parent() is PhysicsBody2D:
		ClassDB.class_call_static(NATIVE,&"cover_drop",(get_parent() as PhysicsBody2D).get_rid())
