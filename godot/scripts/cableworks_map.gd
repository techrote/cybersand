extends RefCounted

# All modules paint the same v2 Play plane and editable STRATA rectangles.
# The recipe is run only when opening a built-in start. No live map scripts.
const Baseline = preload("res://scripts/workbench_material_baseline.gd")
var extent: Vector2i
var cells := PackedByteArray()
var planes := {"scripted": [], "effects": [], "background": []}
var lights: Array = []

func _init(size: Vector2i) -> void:
	extent = size
	cells.resize(size.x * size.y * Baseline.STRIDE)
	cells.fill(0)

func play(x: int, y: int, w: int, h: int, material: int, finish: int = 0) -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, extent))
	for row in range(rect.position.y, rect.end.y):
		var at := (row * extent.x + rect.position.x) * Baseline.STRIDE
		for column in rect.size.x:
			cells.encode_u16(at, material)
			cells[at + 2] = finish
			at += Baseline.STRIDE

func rear(x: int, y: int, w: int, h: int, value: int, plane: String = "scripted") -> void:
	var rect := Rect2i(x, y, w, h).intersection(Rect2i(Vector2i.ZERO, extent))
	if rect.has_area():
		planes[plane].append([rect.position.x, rect.position.y, rect.size.x, rect.size.y, value])

func light(x: int, y: int, radius: float, color: Color, energy: float = 1.0) -> void:
	lights.append({"kind":"spot", "name":"Bay %02d" % (lights.size() + 1), "on":true,
		"at":[x,y], "aim":90.0, "spread":108.0, "reach":radius, "falloff":0.8,
		"soft":0.45, "strength":energy, "colour":color.to_html(false), "pattern":"none",
		"scale":1.0, "drift":0.0, "length":64.0, "shadows":true, "mounted":false})

func start(id: String, title: String, spawn: Vector2, model: String) -> Dictionary:
	var plane := Baseline.restore_plane(2, extent, cells, Baseline.GeneratedMaps.digest(cells))
	var origin := (Vector2i(spawn) - Vector2i(128,104)).max(Vector2i.ZERO)
	return {"id":id, "title":title, "about":"P to play · mouse aim · Space rope · X/Z reel · M tool",
		"extent":[extent.x,extent.y], "view":[origin.x,origin.y,320,192], "planes":planes,
		"actors":[{"model":model, "x":spawn.x, "y":spawn.y}], "route":[], "atmosphere":[],
		"fog":0.16, "parallax":0.32, "baseline":plane, "cells":cells, "lights":lights,
		"lighting":{"relief":1.0,"light":1.0,"shadow":0.8,"ambient":0.65,"mirror":0.83,
			"foliage":0.8,"surface":1.0,"bloom":0.45,"haze":0.2,"shafts":0.8}}
