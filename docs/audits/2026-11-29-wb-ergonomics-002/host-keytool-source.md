# Pinned Godot source note: host keytool during portable editor import

## Disposition

The official Godot source contains a concrete, conditional editor-initialization path that can launch a host Java keytool to prepare an Android debug keystore, without a user initiating an Android export. This is a plausible explanation for the recorded child process, not proof of its actual purpose. Clean-host dependency isolation remains unqualified.

This read-only investigation used only official Godot source at commit `5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88` (the pinned Godot 4.7 source). It did not execute Godot, import a project, acquire another qualification artifact, modify the application, or test a host without Java.

## Observed execution, separately from source

The distribution reviewers reported that the fresh package's first ordinary editor-import process, bundled Godot GUI PID 6256, spawned an admitted host `keytool.exe` PID 7228 from the hosted runner's `Java_Temurin-Hotspot_jdk/8.0.512-9` toolcache. Its recorded lifetime was 2.863152 seconds and its exit code was 0. The available original logs do not state its purpose.

Those are the retained receipt findings supplied by the distribution reviewers. This source-only note does not independently re-read that receipt or infer the child's command line, environment, working directory, settings values, or output-file effects. Exit 0 establishes the recorded process outcome, not which source call site ran or whether a keystore was created.

## What the pinned source establishes

- **An import starts the editor.** The `--import` option sets `editor = true`, `cmdline_tool = true`, and `wait_for_import = true`. The editor path constructs `EditorNode`; its initialization calls `register_exporters()`. See [main.cpp, option handling](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/main/main.cpp#L1678-L1682), [EditorNode construction](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/main/main.cpp#L4597-L4607), and [exporter registration](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/editor/editor_node.cpp#L8642-L8644).

- **The Android exporter can initialize during that editor startup.** The build generator emits registration calls for the configured exporters. Android registration defines `export/android/java_sdk_path` using `JAVA_HOME` as its default and adds an Android export platform. `EditorExport::add_export_platform()` immediately calls the platform's `initialize()`. This describes an editor build that includes that exporter; this lookup did not reconstruct the official binary's build configuration. See [registration generator](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/editor/editor_builders.py#L32-L50), [build wiring](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/editor/SCsub#L20-L28), [Android settings and registration](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/android/export/export.cpp#L47-L88), and [platform initialization](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/editor/export/editor_export.cpp#L139-L145).

- **The desktop Android initializer calls the debug-keystore helper.** With an existing EditorNode and a non-Android build, `EditorExportPlatformAndroid::initialize()` calls `_create_editor_debug_keystore_if_needed()`. The helper resolves `bin/keytool.exe` on Windows from the Java SDK editor setting. It returns if that executable does not exist or the configured editor debug keystore already exists. If needed, it creates the default keystore directory and, if the default keystore file is absent, executes keytool with the source's generation operation. The helper later updates the editor's debug-keystore settings. These are conditional source behaviors, not recovered arguments or effects of PID 7228. See [initializer](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/android/export/export_plugin.cpp#L4484-L4506), [helper and guards](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/android/export/export_plugin.cpp#L927-L985), and [keytool path](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/android/export/export_plugin.cpp#L2695-L2702).

- **The default target belongs to editor data.** On desktop, `EditorPaths::get_debug_keystore_path()` returns the editor data directory joined with `keystores/debug.keystore`. This does not establish the observed process's actual target or data-directory resolution. See [default path](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/editor/file_system/editor_paths.cpp#L79-L84).

- **The source has another keytool execution path.** `has_valid_keystore_credentials()` invokes keytool for credential inspection. Its existence is another reason that a process name and parent cannot uniquely identify the call site. See [credential validation](https://github.com/godotengine/godot/blob/5b4e0cb0fd279832bbdd69fed5354d4e5ad26f88/platform/android/export/export_plugin.cpp#L2834-L2858).

## Portability wording

The precise retained limitation is:

> Fresh extracted execution completed on the hosted Windows image, and the original package payload passed its post-use integrity verification. During the first ordinary editor import, the bundled Godot process also launched a host-installed Java keytool. Pinned Godot source contains a conditional Android debug-keystore initialization path consistent with such a launch, but the receipt does not establish this child's arguments or purpose. A clean Windows host without that external tool was not qualified, so dependency-isolated, Java-free portability is not demonstrated.

The helper's missing-executable early return shows that this particular generation path does not itself require a present keytool before returning. It is not a whole-application proof that Java is optional, nor does the observed launch prove that Java is required for ordinary CyberSand use. No required/optional dependency classification is made.

The successful distribution and integrity findings remain valid within their observed hosted environment. This note narrows the possible source mechanism while retaining the untested environment boundary. It changes no qualification result or acceptance gate.

## Source custody

Every source link is pinned to the same official Godot commit. The accompanying JSON records the retrieved source paths, Git blob identities, UTF-8 byte counts, and SHA-256 hashes. These hashes identify the reviewed source text; they do not bind an unobserved keytool command line to that text.
