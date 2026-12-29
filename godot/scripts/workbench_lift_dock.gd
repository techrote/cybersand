extends RefCounted

const Setup = preload("res://scripts/workbench_setup.gd")

static func build(policy: Variant) -> Dictionary:
	var doc := Setup.fresh(PackedInt32Array(policy),Vector2i(512,512))
	doc.edits = [[0,320,262,12,Setup.WALL],[209,317,21,3,Setup.WALL],[262,422,250,12,Setup.WALL],
		[500,282,12,140,Setup.WALL],[250,332,12,90,Setup.WALL],[262,362,238,60,Setup.WATER]]
	doc.actors = [Setup.instance("pixeltank_atlas_virtual",1,Vector2(160,298)),
		Setup.instance(Setup.BARREL,2,Vector2(221,309)),
		Setup.instance("pixelboat_motor",3,Vector2(380,342))]
	doc.next_id = 4
	doc.selected = 1
	return doc
