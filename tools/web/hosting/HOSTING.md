# CyberSand Web static hosting

The evaluator ZIP contains the complete application. The bundled local preview
is the shortest path to evaluation: extract everything, run `Open CyberSand.cmd`
on Windows, or `python3 serve_web.py --open` on Linux/macOS.

An evaluator containing `UX-LAB-START.txt` also offers the explicit experimental
`Open CyberSand UX Lab.cmd` / `python3 serve_web.py --open --ux-lab` launch.
It adds `?web_ux=1` after the same verification, on the same origin and port.
Ordinary launch remains unchanged. For a deployed LAB-capable evaluator, append
that query to the application URL; save active work before reloading.

## Deploy one complete version

Upload the complete extracted directory to a static HTTPS origin. Keep every
relative path and filename, including `.wasm`, `.pck`, `build-info.json`, and
the optional `goblin.html` evaluator. Use a separate version directory for each
build; publish its files together so an old engine cannot load a new PCK.
The adjacent `SHA256SUMS` records the expected bytes.

Check the hosting service's **per-file** and total-upload limits before choosing
it. `HOST-FILE-SIZES.json` records this exact evaluator's files and largest
payload; compressed ZIP size does not establish whether a host accepts the
uncompressed WASM file. No third-party hosting service is prequalified by this
package.

## Headers and MIME types

The threaded profile requires cross-origin isolation. Serve all files from the
same origin and return these headers, including on error responses:

```text
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
Cross-Origin-Resource-Policy: same-origin
```

Serve `.wasm` as `application/wasm`, `.pck` as
`application/octet-stream`, `.js` and `.mjs` as JavaScript, and `.html` as HTML.
Do not rewrite missing assets to `index.html`.

The compatibility profile uses no shared WASM memory and can run without
COOP/COEP. Browser storage still requires a secure context, IndexedDB, and
Web Locks. The threaded profile must show its missing-feature notice when
cross-origin isolation is unavailable; it must not silently switch native
semantics. The bundled preview enables isolation for both profiles.

`nginx.conf.example` is a complete HTTPS server example with explicit certificate
and application paths to replace. `_headers.example` supplies equivalent rules
for hosts that support that header-file format; consult that host's syntax and
copy it to the host's configuration location as `_headers` only when appropriate.
Keep host configuration outside the immutable application version directory and
leave every sealed evaluator file unchanged. Do not rename the sealed example,
write reports or place downloaded backups inside the local evaluator folder.
These examples disable caching
for evaluator source consistency. A production cache policy can be introduced
with immutable version URLs and a complete-version publication step.

## Verify the deployed bytes and policy

Replace the URL below with the directory containing this exact `index.html`.
On Windows use `curl.exe` to avoid a shell alias.

```sh
curl --fail --silent --show-error --head https://example.org/cybersand/index.html
curl --fail --silent --show-error --head https://example.org/cybersand/index.wasm
curl --fail --silent --show-error https://example.org/cybersand/build-info.json
```

Check the three isolation headers, the WASM content type, and the source/runtime
identity against the local `build-info.json`. `Content-Length`, when returned,
must agree with the deployed encoding; the uncompressed bytes are recorded in
`HOST-FILE-SIZES.json`. If the host compresses responses, download and decompress
them before checking `SHA256SUMS`.

Open the deployed URL in Firefox and Chromium. In developer tools,
`window.crossOriginIsolated` must be `true` for the threaded profile. Launch
Development workbench, paint, Play/Pause, download/import an authored start,
return with F2, then reload. A successful HTTP response alone is not browser
qualification. The repository's `tools/web_browser_smoke.py` runs the same
source-matched application against a local HTTP server; its
`--without-isolation` and `--expect-isolation-refusal` controls exercise the
compatibility and threaded failure contracts separately.

No PWA or offline browser cache is installed. Keep the complete evaluator and
its preview launcher for local use without the Internet; its local server must
stay running. A successful first visit is not a durable offline installation.
An existing controlling worker can make LAB launch refuse because cached bytes
have no established identity. Use a clean origin or a version URL outside its
scope, preserving/exporting work before changing origins; no automatic worker
removal or site-data clearing occurs.

## Persistence and credentials

Browser profiles belong to the origin, browser profile, and site-data lifetime.
A successful Save acknowledges an atomic browser database transaction; eviction
protection is a separate browser capability. Keep downloaded authored starts for
portable authoring. **Save & download checkpoint** in Persistent areas downloads
the original evolved native A/B/C checkpoints. **Open persistent checkpoint** in
the launcher restores those bytes into a separate profile, preserving the default
and any earlier imports. **Continue imported profile** resumes the latest imported
copy after a browser reload. Checkpoints require their exact native runtime, so
retain the corresponding evaluator ZIP with the download; they are not a
cross-version migration format.

Compatibility and threaded evaluators keep separate default persistent profiles.
Continue with the same browser/evaluator and exact origin: `localhost` and
`127.0.0.1`, or different ports, have different browser storage. A profile already
open in another tab is refused rather than
allowing concurrent writers. Private browsing or cleared site data can remove
the origin's files.

The optional `goblin.html` CONTROL evaluator uses disposable memory only and does
not open the ordinary persistent-area database. F2 reloads the normal launcher.
No browser-side model-service credential or local filesystem path is required
for the application. Never insert private API keys into this static payload.
