# First standalone screen: retained failure and frame-counter cause

10 December 2026. Experimental / Draft/HOLD. This is a diagnostic failure,
not an original Main60, cold90 or numerical qualification result.

[Run48582462885](https://github.com/techrote/cybersand/actions/runs/48582462885)
used observer`4894cc263cc8e090ab76af842682ebec0ead4259`, tree
`6c0806ca7036640a7cc254778918770cb13e612a`. Artifact16423890542 is9,175,335
bytes, SHA256`a9981928c9776a04db4584c3428ae18c6b7346a6ed4dd58a649896f347ff2e34`.
All165 archive members were integrity-checked. Raw buffers and cache bytes
remain in that complete archive; selected local extraction is explicit.

Both arms naturally closed with exit1 after the first row. The fixture queried
`Engine.get_frames_drawn()` while executing its `frame_post_draw` continuation,
observed zero delta, failed its progression assertion and stopped before the
remaining four registered rows. The reader correctly rejected both incomplete
populations. The original HDR encoder's independent10-pixel control passed.

## Primary-source cause

The exact official Godot4.7 source commit is
`5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88`.

- [RenderingServerDefault](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/servers/rendering/rendering_server_default.cpp)
  calls `_run_post_draw_steps()` synchronously from `_draw()` when there is no
  separate rendering thread. That helper emits `frame_post_draw` before
  `RenderingServerDefault::draw()` returns. Git blob:
  `49b80b10b67ef11061b37ab7d28ab9e4af5370f0`.
- [Main::iteration](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/main/main.cpp)
  increments the engine frame counter only after that draw call returns.
  Git blob:`b8a7c6c356564f2ac76d6b7a74e6becf4f85e527`.

The continuation therefore inspected the counter too early. The corrective
observer must retain the original first-return timestamp and immediately
freeze every active target. It can then wait for the following process frame
with all candidate targets still disabled and require the counter to advance.
It must neither render another candidate frame before capturing the first image
nor silently replace the first-return clock with a later, favorable boundary.
The failed initial population stays failed; a fresh source-pinned run is required.

## Retained partial observations

Both first and steady all256-ID raw frame digests are identical between B and
pair:`8c5dc9aec7c9241f758e6e927f6abea33233f49b8846eb97e1d804f5e0217563`.
The changed-player control also matches across arms and differs from the
unchanged frame. The missing-complement control differs. This is one-row
diagnostic evidence, not the complete five-row population.

| Observed quantity | Original B | Complete pair |
|---|---:|---:|
| Fixture first returned graph | 60.111032s | 38.534227s |
| One synchronized graph draw | 297.174ms | 968.237ms |
| Natural application process | 65.781s | 45.500s |
| Completed registered rows | 1/5 | 1/5 |

The compiler/startup observation is promising, but the single rendering-cost
sample is substantially adverse. A corrected screen must retain repeated
whole-graph draws on every row, with the HDR encoder disabled during timing.
A faster first return does not justify moving substantial cost into steady
rendering. The two-arm order is also not a balanced performance confirmation.
