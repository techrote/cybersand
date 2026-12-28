extends "res://tests/play_pace003_palette_atlas.gd"

# Preserve the original atlas and comparator byte-for-byte. This adapter adds
# backend custody and the compatible program page to the isolated render.
const Context = preload("res://tests/palette_qualification_context.gd")

func _run() -> void:
	Context.emit(get_script().resource_path)
	await super._run()

func _render(index: int, phase: int, moment: float, blend: float,
		smoke_previous: bool, structured: float) -> void:
	# The historical shader addresses 256 program rows with a literal
	# divisor. Bind exactly that page to all arms of this 132-ID RG8 atlas.
	# test_palette_crossfade_render reads back both production pages.
	if index == 0:
		var program := CyberMaterialAppearanceLut.create_program_image()
		program_lut = ImageTexture.create_from_image(program.get_region(Rect2i(0, 0, 4, 256)))
	await super._render(index, phase, moment, blend, smoke_previous, structured)
