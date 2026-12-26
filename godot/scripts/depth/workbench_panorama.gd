extends RefCounted

## One experimental desktop shape, preserving the existing 2048² plane area.
## A saved document cannot enable this option or expand its own admission.
const EXTENT := Vector2i(8192, 512)


static func enabled() -> bool:
	if OS.get_name() != "Windows": return false
	var args := OS.get_cmdline_user_args()
	return "--panorama" in args or "--meridian" in args


static func admits(extent: Vector2i) -> bool:
	return extent == EXTENT and enabled()
