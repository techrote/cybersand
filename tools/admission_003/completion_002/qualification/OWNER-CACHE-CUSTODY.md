# Owner cache observations

`isolated_cli.py` now writes a SHA256-sealed cache inventory immediately before
each original `Popen`. The original command, profile environment, parent
watchdog, process owner and cleanup remain authoritative. The observer's elapsed
time is recorded and remains inside the original supervisor's already-started
deadline. A failed seal write occurs before process creation. A failure writing
the later child index still returns the live handle to its original owner.

For an identified Godot project or delivered CMD, the record binds the project
configuration and, for CMD, the actual launcher's bytes. It observes the standard
project `user://shader_cache` and `user://shader_cache/EGL` roots, a platform
Godot editor-cache envelope, and the project's `.godot/shader_cache`. Each root
records existence, complete file inventory, byte count, per-file SHA256 and
inventory SHA256. An absent root is an empty-file observation. Custom user
directories, path transformations, project overrides, explicit cache-path
options, links/junctions or exhausted capacities receive no empty-root claim.

The mapping is grounded in pinned Godot `5b4e0cb0f`: runtime
[`RasterizerGLES3`](https://github.com/godotengine/godot/blob/5b4e0cb0f/drivers/gles3/rasterizer_gles3.cpp)
and the
[`EGLManager`](https://github.com/godotengine/godot/blob/5b4e0cb0f/drivers/egl/egl_manager.cpp)
append `shader_cache` and `shader_cache/EGL` to the configured engine cache path,
falling back to `user://`.
[`OS_Windows`](https://github.com/godotengine/godot/blob/5b4e0cb0f/platform/windows/os_windows.cpp)
uses `APPDATA` for project data and `LOCALAPPDATA` for its cache path. These are
owned per-child roots. Editor/import observations remain distinct from later
runtime launches, and external engine cache configuration is not inferred.

Each root is bounded to 256 files, 256 directories, 16 MiB per file, 64 MiB of
file bytes, and a two-second polling budget. Limits refuse a complete inventory;
they never truncate a populated root into an empty result. Files are hashed
read-only, and changing size/mtime/inode refuses the observation. No cache is
deleted, cleared, imported or prewarmed. Only the receipts, not cache payloads or
profiles, enter the return manifest.

The additive owner adjudicator joins each portable launch's PID and exact CMD
argument vector to one prelaunch seal, then joins the returned engine project to
that configuration. It records the engine-reported driver/adapter where present
and the actual graphics banner separately. The CIM hardware inventory is not
used to infer the adapter selected by the engine. A required portable root that
was populated or unobserved cannot obtain an empty-root pass.

**Global, driver and physical GPU cache coldness remain unverified.** Verified
empty project/ANGLE paths establish only those paths, on that launch. They do
not prove a vendor driver cache was empty, that a cache was never resident in a
different process, or that the owner used the expected physical adapter. The
owner packet remains Experimental / Draft / HOLD until its other original and
physical requirements independently pass.

`test_owner_cache_custody.py` exercises actual filesystem inventories, bounded
failure, prelaunch ordering, a real synthetic child creating cache bytes only
after the seal, unchanged receipt bytes, and adverse PID/project joins. Those
controls provide no Windows/ANGLE/performance or physical acceptance credit.
