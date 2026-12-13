extends "res://tests/probe_foundation_palette_prepass.gd"
## Supplemental LDR target comparison. The original HDR population and its
## predicates remain unchanged; this run is identified independently.

func _initialize() -> void:
	print("FOUNDATION_PALETTE_LDR_SUPPLEMENT ", JSON.stringify({
		"target_hdr": false,
		"scope": "Supplemental LDR framebuffer comparison; no original HDR qualification credit"}))
	super._initialize()

func make_target() -> Dictionary:
	var target: Dictionary = super.make_target()
	target.viewport.use_hdr_2d = false
	return target

func configure(target: Dictionary, row: Dictionary) -> void:
	# The production cache must preserve this target through its direct path.
	# Pixel predicates and all original input cases remain unchanged.
	row["expect_cache"] = false
	super.configure(target, row)
