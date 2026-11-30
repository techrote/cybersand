# Browser native checkpoint download and independent restoration

## Result and source

**29 checks passed** in actual headed Firefox 142.0.1 on Linux x64 using the
compatibility Web runtime. The ordinary product controls downloaded evolved
native checkpoints, refused a corrupted archive, restored an independent copy,
continued that copy after a fresh WASM VM, and preserved the default profile.
The [bounded audit receipt](browser-checkpoint-firefox-compat.json) retains every
check, runtime identity, original console record, screenshot identity and native
A/B/C checkpoint comparison.

This run qualified an intermediate application snapshot: base
`a2fff4b7abf64dc78a06dd1822f674e71c8eac6c` plus explicitly inventoried local
changes. Its application input digest is
`abcf4d022f9f5c39e073ca668e42583ab705d90fd9128742c12e8b745bf0892b`.
The original [application inventory](browser-checkpoint-application-source.json)
and [export checksum seal](browser-checkpoint-SHA256SUMS) are retained; later
clean exports are not substituted for this source.

The native WASM SHA256 was
`8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375`,
with Godot `4.7.stable.official.5b4e0cb0f` and Emscripten 4.0.20. Full native
compiler inputs remain in the receipt's build identity. This is Linux software
rendering evidence; owner Windows/GPU acceptance remains Draft/HOLD.

## Ordinary browser actions and authoritative comparisons

The harness used visible buttons, native simulation, actual browser downloads
and actual file choosers. Browser evaluation read the bounded observer; it did
not write IndexedDB, manufacture native results, or call an application command.

1. Open the default three-area profile, advance its real native World, pause,
   and choose **Save & download checkpoint**. The downloaded file's SHA256 and
   byte count equal the controller's post-save receipt.
2. Flip the archive checksum's final byte and choose the ordinary launcher
   import. The launcher reports the checksum refusal and adopts no World.
3. Import the unmodified download. The importer creates a separate profile;
   native payload SHA256, physical hash and completed tick match exactly for
   **all three** areas.
4. Advance the imported active World and save. Its native bytes, physical hash
   and completed tick change, demonstrating a functioning restored owner.
5. Return through **Save & Menu**, reload the page into a fresh WASM VM, choose
   **Continue imported profile**, and compare all three saved records again.
6. Reopen the ordinary default profile. Its A/B/C durable records remain equal
   to the original records, independently of the advanced copy.

| Area | Download / initial copy tick | Advanced copy / fresh-VM restore tick | Original default tick retained |
| --- | ---: | ---: | ---: |
| A | 140 | 258 | 140 |
| B | 0 | 0 | 0 |
| C | 0 | 0 | 0 |

The comparison concerns acknowledged durable checkpoint records. A newly opened
live World can advance before its pause input is processed, so its later live
tick is not misrepresented as the exact load boundary. Full original and copied
native hashes are in the receipt.

The original archive contains **19,604,064 bytes**, SHA256
`023df5740bcf6c9cee8f4b88a4f42d38721813863922022e679bfb37f9e8d591`.
It contains the original native envelopes and requires the exact native runtime;
it does not convert saved state between compatibility/threaded binaries or
replace evolved state with an authored start. The original archive, its corrupt
test copy, full report and harness sources are retained under
`validation/local/web-renaissance/browser/persistent-backup-firefox-compat-01/`.
The full report SHA256 is
`18fc1c6c0409c86673790cfa0a5eb3d4c3bdedca711de5266f8e4b9033932383`.

## Visual witnesses and timing scope

The [informative checksum refusal](browser-checkpoint-refused.png) and
[restored imported World](browser-checkpoint-restored.png) were visually
inspected. The latter shows the ordinary industrial fire/Water scene, an
explicit **Imported copy** label, and the shared Workbench controls.

The whole browser run took 279.79 seconds, including repeated profile opens,
saves and reload; the checkpoint route itself took 264.43 seconds. Read-only
launcher startup took 12.73 seconds. Separate desktop checks could use host CPU,
so these are correctness-run observations rather than a clean performance
benchmark. There were no page exceptions or engine errors. Twenty-six exact
Firefox old-document `InvalidStateError: Navigated away from page` console
messages occurred during the intentional reload; their original text and phase
are retained separately by the existing narrow navigation classification.

## Maintained reproduction

With a source-sealed compatibility export and a working headed Firefox display:

```sh
python tools/web_browser_smoke.py --directory build/web --browser firefox --headed \
  --scenario persistent-backup --skip-native-probe \
  --output evidence/persistent-backup-firefox-compat --timeout-seconds 1200
```

Use a fresh output directory. The wrapper verifies and copies the entire export
before serving it, retaining its exact source inventory and checksum seal.
Private native probes are explicitly omitted from this transport scenario;
separate core jobs exercise them. The permanent extended CI matrices run this
same route independently on Windows Firefox compatibility and Linux Chromium
threaded, with their own original outcomes and artifacts. Native archive
validation also has the focused 61-check `test_web_profile_archive.gd` control.
