class_name CyberPixelboatsCanvas
extends RefCounted

const Limits = preload("res://scripts/workbench_canvas_limits.gd")
const DEFAULT := "legacy"
const PRINCIPAL := "long_coast"
const PRESETS: Array[Dictionary] = [
	{"id":"compact","label":"512 × 512","extent":Vector2i(512,512),"role":"Compact mechanical laboratory","workload":"Light"},
	{"id":"legacy","label":"512 × 768","extent":Vector2i(768,512),"role":"Historical Pixelboats basin","workload":"Light"},
	{"id":"light_channel","label":"512 × 2048","extent":Vector2i(2048,512),"role":"Lightweight channel environment","workload":"Moderate"},
	{"id":"deep_lab","label":"1024 × 1024","extent":Vector2i(1024,1024),"role":"Deep-water laboratory","workload":"Moderate"},
	{"id":"small_exploration","label":"1024 × 2048","extent":Vector2i(2048,1024),"role":"Small exploration world","workload":"Substantial"},
	{"id":"coast","label":"1024 × 4096","extent":Vector2i(4096,1024),"role":"Substantial exploration world","workload":"Heavy"},
	{"id":"long_coast","label":"1024 × 8192","extent":Vector2i(8192,1024),"role":"Principal production world","workload":"Heavy: 8,388,608 cells"}]

static func presets() -> Array[Dictionary]:
	return PRESETS.duplicate(true)

static func extent(id: String) -> Vector2i:
	for row: Dictionary in PRESETS:
		if row.id == id: return row.extent
	return Vector2i.ZERO

static func id_for(size: Vector2i) -> String:
	for row: Dictionary in PRESETS:
		if row.extent == size: return str(row.id)
	return "custom" if Limits.valid(size) else ""

static func describe(size: Vector2i) -> Dictionary:
	var cells := size.x*size.y
	return {"valid":Limits.valid(size),"extent":size,"label":Limits.label(size),"cell_count":cells,
		"rgba8_bytes":cells*4,"material_plane_bytes":cells*2,
		"storage_note":"Native simulation, renderer and checkpoint storage require additional memory.",
		"simulation_note":"Active physical regions continue to evolve outside the camera."}
