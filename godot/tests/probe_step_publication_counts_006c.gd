extends "res://tests/test_workbench_step_material_completion.gd"

## Read-only additive observer of the unchanged original Step fixture.
## The original moving/unchanged populations, assertions and acknowledgements
## execute through super. Only its existing boundary rows gain scalar status.
func state_row(label: String) -> Dictionary:
	var row := super.state_row(label)
	row["006c_material_publication"] = host.material_publication_status()
	row["006c_vapour_source_scan"] = host._vapour_source_certificate.source_scan_status()
	row["006c_original_fixture_sha256"] = FileAccess.get_sha256("res://tests/test_workbench_step_material_completion.gd")
	row["006c_observer_sha256"] = FileAccess.get_sha256(get_script().resource_path)
	return row
