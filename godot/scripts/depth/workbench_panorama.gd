extends RefCounted

## Windows desktop shape, preserving the existing 2048² plane area.
## A saved document cannot enable this option or expand its own admission.
const EXTENT := Vector2i(8192, 512)


static func enabled() -> bool:
	return OS.get_name() == "Windows"


static func admits(extent: Vector2i) -> bool:
	return extent == EXTENT and enabled()
