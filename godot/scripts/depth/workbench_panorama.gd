extends RefCounted

## Two experimental desktop shapes. The low one keeps the existing 2048² plane
## area; the tall one is the native 8,388,608-cell maximum. A saved document
## cannot enable this option or expand its own admission.
const EXTENT := Vector2i(8192, 512)
const TALL := Vector2i(8192, 1024)
const EXTENTS := [EXTENT, TALL]


static func enabled() -> bool:
	if OS.get_name() != "Windows": return false
	var args := OS.get_cmdline_user_args()
	return "--panorama" in args or "--meridian" in args


static func admits(extent: Vector2i) -> bool:
	return extent in EXTENTS and enabled()
