extends RefCounted

# Explicit presentation comparison only. The real RenderingServer/WebGL
# backend is never inferred from the selected shader contract.
const SETTING := "cybersand/web_presentation_route"
const BALANCED := "web-balanced"
const FAST := "web-fast"
const REFERENCE := "reference"
const DESKTOP_ANGLE := "desktop-angle-experimental"
const ANGLE_DRIVER := "opengl3_angle"
static var _graphics: Dictionary = {}


static func select(is_web: bool, request: Variant, actual_driver: String) -> Dictionary:
	var lightweight: bool = is_web and request is String and request in [BALANCED,FAST]
	var experimental: bool = is_web and request is String and request == DESKTOP_ANGLE
	return {"schema":"cybersand-web-presentation-route-v1",
		"selected_contract":request if lightweight or experimental else (REFERENCE if is_web else "native"),
		"experimental":experimental,
		"request_accepted":request is String and request in [REFERENCE,DESKTOP_ANGLE,BALANCED,FAST] if is_web else true,
		"actual_driver":actual_driver,
		"effective_driver":request if lightweight else ANGLE_DRIVER if experimental else actual_driver,
		"certificate_policy":"measured" if experimental else "unchanged",
		"scope":"Explicit presentation contract selection; this does not identify the actual graphics backend or qualify browser appearance/performance."}


static func browser_graphics() -> Dictionary:
	if not OS.has_feature("web"): return {}
	if _graphics.is_empty():
		var raw: Variant = JavaScriptBridge.eval("""
(() => {
  const result = {renderer: "unavailable", vendor: "unavailable",
    scope: "WebGL context report at launcher initialization; not hardware or performance qualification."};
  try {
    const canvas = document.querySelector("canvas");
    const gl = canvas && canvas.getContext("webgl2");
    if (!gl) return JSON.stringify(result);
    result.version = gl.getParameter(gl.VERSION);
    const debug = gl.getExtension("WEBGL_debug_renderer_info");
    if (debug) {
      result.renderer = gl.getParameter(debug.UNMASKED_RENDERER_WEBGL);
      result.vendor = gl.getParameter(debug.UNMASKED_VENDOR_WEBGL);
    }
  } catch (_) {}
  return JSON.stringify(result);
})()
""")
		var decoded: Variant = JSON.parse_string(str(raw))
		_graphics = decoded if decoded is Dictionary else {"renderer":"unavailable","vendor":"unavailable",
			"scope":"Browser did not expose a readable WebGL context report."}
	return _graphics.duplicate(true)


static func capture() -> Dictionary:
	var result: Dictionary = select(OS.has_feature("web"),
		ProjectSettings.get_setting(SETTING,BALANCED),RenderingServer.get_current_rendering_driver_name())
	if OS.has_feature("web"): result["actual_graphics"] = browser_graphics()
	result.make_read_only()
	return result
