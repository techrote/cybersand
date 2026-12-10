# Pinned Godot viewport timing interpretation

This source review uses Godot `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`, the executable used by the 006C local experiments. The five official source files are retained with verified Git blob IDs and SHA-256 in the raw-evidence archive. No engine or application production change is proposed.

## Timestamp boundaries and units

`_draw_viewport` brackets a viewport with `vp_begin_<RID>` and `vp_end_<RID>`. `handle_timestamp` stores those values. CPU milliseconds measure elapsed OS wall time across viewport work and graphics calls, potentially including waits. GPU milliseconds derive from nanosecond timestamps with integer microsecond quantization. [Official viewport source](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.cpp)

On the GLES3 backend, GPU timestamps use `glQueryCounter(GL_TIMESTAMP)` only when native GL is compiled and `is_gles_over_gl()` holds. Query results are drained through `glGetQueryObjectui64v(..., GL_QUERY_RESULT, ...)` from a ring described as approximately two frames behind. CPU values come from `OS::get_ticks_usec()`. Waiting for an unavailable query can add overhead; a missing or zero GPU number is not proof of zero work. These are backend timestamp observations, and local llvmpipe remains software rendering. [Official GLES3 utilities](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/drivers/gles3/storage/utilities.cpp)

`RenderingServerDefault` delivers named viewport timestamps after its post-draw steps. The public values therefore have backend and observation-stage lag, and must not be assigned to the currently sampled application frame. [Official rendering-server source](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/rendering_server_default.cpp)

## Cached targets retain old query values

Disabled viewports skip `_draw_viewport`, so existing timing and render-info fields remain unchanged. `viewport_get_render_info` returns retained counters. A nonzero emission timing or draw count during reuse can describe its last literal fill; repeated queries do not establish repeated work. Initial timing fields are zero. [Viewport source](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.cpp) · [Viewport initialization](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.h)

The node's `render_target_update_mode` getter returns its cached requested mode. The rendering server changes `UPDATE_ONCE` to disabled after drawing, while the node getter can still return once. Log that property as **requested update mode**, not actual execution proof. [Official SubViewport implementation](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/scene/main/viewport.cpp)

Global rendering totals sum only viewports drawn in that pass. The measured Main changes—71 to 70 calls and 2,994 to 2,992 primitives—therefore corroborate removal of one source draw. Those comparisons did not enable timestamps. [Official viewport draw loop](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/renderer_viewport.cpp)

## Reporting rule

Keep queried values as last-available per-target observations, record target RID, requested mode and the engine's ability to supply timestamps, and separate them from natural application frame intervals and process CPU counters. Do not aggregate stale target values into phase GPU totals or infer physical NVIDIA performance. Exact phase GPU totals need a returned-query frame identity for every contributing target, which these per-target getter samples do not provide.
