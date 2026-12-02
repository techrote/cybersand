---
title: Web UX offline, static-hosting and presentation-sharing experiments
status: Current
document-kind: research
scope: Opt-in browser presentation transport, static package audit and no-service-worker decision; no simulation, persistence or production hosting ownership
canonical-for: []
last-reviewed: 2026-12-02
related-documents: [../../operations/web-threading.md]
---

# Offline, static hosting and sharing

**Experimental / Draft-HOLD.** WEB-RENAISSANCE-002 remains the integration
owner. This lane starts from its `83f68cca90dc` checkpoint and adds optional
presentation transport and independently adoptable qualification tooling. It
does not change simulation laws, native checkpoint compatibility, profile
ownership, the ordinary launcher or accepted main.

## Disposition

| Experiment | Disposition | Reason and remaining gate |
|---|---|---|
| Strict presentation-only view links | PROMOTE contract; CANDIDATE controls | Tested redaction and exact allowlist; physical browser UX evaluation remains. |
| Tiny view document with explicit preview/apply | CANDIDATE | Browser download and bounded import round-trip tested; only presentation settings, with no World/replay claim. |
| Static host versus exact local seal audit | PROMOTE tooling | Detects stale/mixed bytes, wrong MIME, missing isolation, redirects and SPA rewrites. It does not qualify runtime behavior. |
| Existing complete evaluator plus local preview | CANDIDATE offline route | Reuses the existing verified launcher and closed payload; the local server must remain running. |
| Observed service-worker control notice | PROMOTE contract | A live controller makes cache identity unknown. The panel never clears storage or unregisters workers. |
| Generic PWA export toggle or cache-first fallback | REJECT | It supplies no qualified whole-version admission or invalidation contract for this application. |
| Immutable, fully verified PWA installation | LAB proposal only | No installer, manifest, service worker or offline browser cache is shipped by this experiment. |
| Context-routing gate for native offline qualification | REJECT gate; LAB counterexample retained | Chromium can omit a followed redirect from automation events and falsely attribute the final response to the permitted origin. No application or offline claim is based on this apparatus. |
| Already-loaded session under browser offline emulation | LAB qualification candidate | Bounded helpers pass both browsers; the separate native Workbench route still needs exact-source application execution. No cold offline or OS-disconnection claim. |

These are selective-adoption recommendations, not mainline promotions or
owner-device acceptance.

## Presentation sharing

[`ux_offline_share.mjs`](../../../tools/web/ux_offline_share.mjs) exports
`mountOfflineShareLab({win, doc, host, getSettings, applySettings})`. The root
experiment panel supplies the display/input lane's settings. The mount returns
`snapshot()` and `destroy()`; it creates no continuous observer or interval.

**Prepare view link** builds a new query from four allowed keys:

```text
?web_ux=1&ux_link=1&ux_view=exhibition&ux_scale=integer
```

`ux_view` accepts `standard`, `focus` or `exhibition`; `ux_scale` accepts `fit`,
`integer` or `readable`. The version is explicit. Missing, duplicate, unsupported or
partially valid settings apply nothing and display a correction. The parser
admits at most 8,192 characters of incoming query; generated links are limited
to 2,048 characters. Other application parameters retain their original owner
but are omitted when generating a view link.

The generated link strips account credentials, all earlier query parameters and
the fragment. It never reads the application observer, profile names, world
cells, imported designs, private filenames or transcripts. Touch is deliberately
not shared. The link preview is visible before an explicit clipboard action;
the fallback selects it for the browser's Copy command if clipboard access is
unavailable. Preparing a link does not navigate or rewrite the current page.

The host and path remain in the link and are explicitly shown for review. They
can themselves be private or inaccessible to a recipient; this is not a promise
that an arbitrary address is public. Loopback links state that they require the
same computer and running local preview. No backend upload or social service is
created.

**Download view settings** produces a small `cybersand-web-view-v1` JSON document
containing exactly `schema`, `view` and `scale`. Its status says that a download
was requested and asks the user to check browser downloads. It does not claim
that a download reached durable storage, and the file is not a design, profile,
checkpoint or replay. Authored designs and native checkpoints keep their
existing browser-file workflows and validators.

**Load view settings** has its own picker, separate from the design/checkpoint
inbox. It accepts one nonempty file of at most 4,096 bytes, decodes strict UTF-8
and requires the exact flat `cybersand-web-view-v1` schema. A single initial UTF-8
BOM is accepted. Unknown fields, versions or values and repeated decoded keys
are refused, including an escaped duplicate such as `view` and `v\u0069ew`.
The file's name and rejected contents are not copied into the snapshot or error.

The file is previewed before **Apply view settings**. Only view and scale are
passed to the display owner; its returned refusal remains visible and preserves
the preview. Readable mode uses the same document version with an additional
strict enum value; an older consumer refuses the whole unsupported setting
instead of partially applying it. A consumer without the scroll viewport may
also refuse readable mode. Success requires the display owner to report both
requested settings after application.

**Cancel view import**, replacement selection and destruction invalidate the
owned read generation and abort only this picker's pending `FileReader`. A late
completion cannot replace the current preview or apply settings. This does not
cancel an existing Godot file request. The stored preview contains no World,
profile, touch mode, filename, raw text or file bytes. Cancelling a preview does
not undo settings that were explicitly applied earlier.

## Offline and installation decision

The established [Web platform runbook](../../operations/web-threading.md) and
[`HOSTING.md`](../../../tools/web/hosting/HOSTING.md) already define the useful
offline route: retain a complete evaluator, extract it intact and run its local
preview launcher. The launcher verifies the payload before listening. An
Internet connection is unnecessary for those local files, but the local HTTP
server must remain available. Opening `index.html` as `file:` is unsupported.

The new panel distinguishes a local preview, an online static page, no verified
offline copy, unavailable threaded isolation, an unknown cache-controller state,
and an actually observed controlling service worker. A null controller is not
treated as byte verification. The HTTP audit likewise records browser controller
state as **unmeasured**, never as proven absent.

When the root bootstrap reports a pre-start cache-ownership refusal through
`CyberSandUXBootstrap.refusal`, the panel calls that a launch refusal. A worker
observed after startup receives a separate live warning: it may be serving
different files, so this session has no established cache identity. No automatic
unregistration, cache deletion, profile migration or site-data clearing occurs.
The advice is to export existing work and use a complete evaluator on a clean
local origin or a host version path outside the worker's scope. Changing origins
does not move saved browser profiles.

No Install button is offered. A generic cache-first fallback can combine old
engine/native bytes with a new PCK; neither a successful first visit nor browser
storage protection proves an offline package is intact. Future installability
would need a separate executable contract with an immutable version scope,
complete bounded inventory verification before launch, failed-install cleanup,
no network fallback for missing/mismatched cached assets, no takeover of an
already running version, and retained old-version behavior under eviction and
multiple tabs. Those requirements are a proposal, not implemented guarantees.

Official API evidence supports the narrow decision. Service-worker registration
is scoped and requires a secure context. `updateViaCache: 'none'` affects worker
script update requests, not ordinary application asset requests. A newly
installed worker ordinarily waits while an earlier worker still controls pages;
forcing activation can give old pages a new controller and break subresources.
These facts do not themselves solve CyberSand's package identity requirements.
Sources inspected 2026-12-01:

- [MDN: register(), scope and updateViaCache](https://developer.mozilla.org/en-US/docs/Web/API/ServiceWorkerContainer/register).
- [MDN: Using Service Workers, lifecycle and updates](https://developer.mozilla.org/en-US/docs/Web/API/Service_Worker_API/Using_Service_Workers).
- [Chrome for Developers: service-worker lifecycle and update takeover](https://developer.chrome.com/docs/workbox/service-worker-lifecycle).
- [Godot: Web export and PWA behavior](https://docs.godotengine.org/en/latest/tutorials/export/exporting_for_web.html).

## Static deployment audit

[`audit_static_deployment.py`](../../../tools/web/audit_static_deployment.py)
reuses the existing `verify_payload()` validator before making HTTP requests. It
does not rewrite seals, repack the export, substitute runtime files, or fetch a
replacement. The local inventory records application/native identities, the
checksum-manifest digest, file count/size and a version-directory suggestion.
The seal is the trusted local comparison input, not a signature from an
independent authority.

```sh
python3 tools/web/audit_static_deployment.py --directory build/web \
  --output validation/web-ux/static-local.json
python3 tools/web/audit_static_deployment.py --directory build/web \
  --url https://example.org/cybersand/immutable-version/ \
  --output validation/web-ux/static-deployed.json --progress
```

Reports must be new files outside the sealed payload. HTTPS is required for a
remote host; loopback HTTP supports local controls. URLs with credentials,
query parameters, fragments or no final directory slash are refused. The tool
requests every sealed file plus the checksum manifest without HTTP-cache reuse,
rejects redirects, hashes bounded uncompressed responses and compares exact
bytes. Gzip responses are decompressed for the same comparison. There is no
unbounded response buffer or request for an arbitrary remote path.

The deployed checks include HTML/JS/MJS/CSS/JSON/WASM/PCK MIME types, threaded
COOP/COEP/CORP headers on payload and error responses, and a deliberately missing
WASM path that must return 404/410 instead of a single-page-app rewrite. Declared
HTML resource references must remain inside the local package. The report
explicitly limits that check to declarations: JavaScript's dynamic requests and
an actual browser controller still require browser qualification. Compatibility
can pass plain static hosting; threaded mode cannot pass without isolation.

Each HTTP file observation includes its expected digest, size and applicable
MIME types. Failures carry specific problem codes and suggested corrections;
the top-level `next_steps` removes repeated advice. The auditor records both
wire-body and uncompressed byte counts on completed responses and checks any
declared `Content-Length`. Matching available bytes cannot pass a response that
ends before its declared length. Truncated gzip and HTTP framing failures remain
failed file observations, and later independent checks still run.

`--progress` writes one bounded phase/file update to stderr; stdout remains the
final JSON summary. Ctrl-C during the audit writes a `cancelled` partial receipt
and exits 130. That receipt distinguishes verified local identity, completed
file checks, the active file and whether the missing-file check completed.
Cancellation before local verification records no inferred identity. A partial
receipt never qualifies uncompleted work; run again into a new output path.
Forced termination or interruption while the report itself is being written
does not promise a completed receipt. The existing per-request timeout remains
in `(0, 300]` seconds, with nonfinite values refused; there are no automatic
network retries.

## Qualification and boundaries

Initial Linux source-delta tests on 2026-12-01:

| Gate | Result | Scope |
|---|---|---|
| Node presentation/privacy/controller contracts | 5/5 | Strict enums/version, duplicate refusal, sanitized links, bounded addresses, no profile fields. |
| Python local and actual HTTP controls | 10/10 | Plain compatibility, isolated threaded, missing isolation, stale PCK, MIME/redirect/SPA failures, gzip and bounded oversized refusal. |
| Chromium 141.0.7390.37 | 20/20 | Actual DOM, download, copy attempt/fallback, narrow layout, reload and a real disposable worker. |
| Firefox 142.0.1 | 20/20 | Same independently executed browser route. |

Both browser runs used module SHA-256
`da507e1c967bf0364b3fc97457e408d23ee8581f50ceee723117c01c59020132` and recorded zero
page errors and zero console errors. The subsequent harness cleanup makes the
console-error gate unconditional; it changes no application module bytes. The
fixture records its browser version, module digest, original downloaded bytes,
every check and screenshot. Root qualification owns any later integrated source.

The browser experiment deliberately installs an inert test-origin worker that
returns an old **synthetic** runtime sentinel. Its arrival produces the live
identity warning; destroying the panel leaves that worker registered. Before
that deliberate control, the module registers zero workers. Local-page reload
also succeeds with every non-loopback request blocked. A separate forced
network-loss case blocks loopback too and correctly fails reload without an
offline cache; it represents an unavailable local server, not just an Internet
disconnect.

### 2026-12-01 hosted Firefox navigation failure and fixture isolation

The integrated campaign at source
`7be096356e5402d1eadef61c58701fd41aba4553`,
[run 46557519543](https://github.com/techrote/cybersand/actions/runs/46557519543),
retains a Firefox failure after 14 offline/share checks. Immediately after the
deliberately offline reload was refused, the next `page.goto()` at the then-current
fixture line 123 failed with `NS_BINDING_ABORTED; maybe frame was detached?`.
The later service-worker assertions had not run. The original
[Firefox artifact 15444143301](https://github.com/techrote/cybersand/actions/runs/46557519543/artifacts/15444143301)
is 1,309,860 bytes with SHA-256
`ecb920af585d107615ec61154a02a321e1920a8e223d835e861b703aeb003c1c`.
Chromium passed its contract job; the campaign's native build and actual-application
jobs were blocked by the Firefox failure. This failed attempt remains evidence.

The fixture now closes the page whose navigation deliberately failed and starts
the independent cache-controller case in a fresh page of the same browser context
and origin. This removes the race with Firefox's internal network-error document;
it does not retry that navigation or claim to recover the failed page. The report
records the expected offline rejection separately, labels both page scopes,
includes its own harness digest, and rejects page crashes. All 20 original gates,
the strict page/console-error checks, and the stale synthetic sentinel/controller
checks remain. No product module, timeout or workflow gate changed.

Targeted local Firefox 142.0.1 validation passed **20/20** with zero page errors,
console errors or crashes. The expected reload rejection was `NS_ERROR_OFFLINE`.
The report is retained outside the checkout at
`../qualification/offline-share-ff-page-isolation/report.json`, SHA-256
`2117e0b4721c82ac7824ce4377c850dde2ed0e84d85bbc0f5ca767dcf88c0375`.
It binds harness SHA-256
`14d42bd312b27609e8e545b2d197a5d97379378718cac368741eff3867dccd4c`
and the unchanged module digest above. Its raw browser log is the sibling
`../qualification/offline-share-ff-page-isolation.log`.

An unmodified local replay also passed 20/20 before the fixture change, retained
as `../qualification/offline-share-ff-before-page-isolation/report.json`, SHA-256
`d9e32cf64cd1ea5d49cfcb6143f1c95163c83610dce5be624541e328e3614d0e`;
that pass does not erase the hosted intermittent failure. An earlier local launch
used the absent default browser-cache path and executed zero checks; its separate
receipt remains in `../qualification/offline-share-ff-navigation-original/`.
The targeted runs used the restored workspace-owned pinned browser cache.
Fresh hosted qualification of the revised harness is still required.

Reproduce with the pinned Playwright dependency, executing browsers sequentially
on memory-constrained hosts:

```sh
node --test tools/web/test_ux_offline_share.mjs
python3 -m unittest discover -s tools/web -p test_audit_static_deployment.py -v
node tools/web/test_ux_offline_share_dom.mjs --browser chromium \
  --output validation/web-ux/share-chromium
node tools/web/test_ux_offline_share_dom.mjs --browser firefox \
  --output validation/web-ux/share-firefox
```

These fixtures contain synthetic application/identity bytes. They do **not**
execute Godot/WASM, establish native correctness or persistent-profile
durability, certify a real static hosting service, test an installed PWA, or
establish owner Windows/Firefox/TITAN RTX or physical tablet acceptance. Actual
export/browser and final generated-bootstrap evidence remain separate gates.

## 2026-12-01 sealed evaluator and live HTTP qualification

The fresh hosted qualification required above completed at source
`b94f81ea8a15684bce743e16c495b5803b1c144e`, tree
`0263a7fc80e9688ff1b84602e1c8a2c574e4150a`.
[Campaign 46559637847](https://github.com/techrote/cybersand/actions/runs/46559637847)
completed **SUCCESS**, including both browser contract jobs, both profile builds,
four actual-application jobs and four compatibility recovery jobs. Its original
artifacts have 90-day retention. This section qualifies this lane's package and
delivery evidence; the [qualification ledger](qualification.md) owns the complete
application and recovery interpretation.

The revised offline/share fixture passed 20/20 in each hosted browser. The
original Firefox contract artifact
[15445890972](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445890972)
has archive SHA-256
`00103519233ad5aaef412c3f2654aa85110b4fa4fa62a5a0eb63fb01a08959b3`.
Its `ux-offline-share/report.json` has SHA-256
`b1067349ffdd65642653ae492d1830fa70423077e4bc9a965adf80c27803876c`,
records Firefox 142.0.1 and binds the revised harness and unchanged product-module
hashes recorded above. The earlier hosted navigation failure remains retained.

### Package identity

The original evaluator artifacts were downloaded and checked against GitHub's
artifact byte count and SHA-256. Their inner portable ZIPs were independently
hashed. Each packaged `build-info.json` exactly matched its sidecar manifest;
both report this source/tree with `has_local_changes: false`. The actual main
WASM, side WASM, PCK and CyberSand native module bytes were checked against those
receipts. No evaluator was repacked or resealed for qualification.

| Identity | Compatibility | Threaded |
|---|---|---|
| Original evaluator artifact | [15444733744](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444733744) | [15445552019](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445552019) |
| Original Actions archive SHA-256 | `ff96cd3d13a02e1fd33d6e0a9a1072343b747258aead82940168dd3fb27c4279` | `158509c76d11074e30cd7e23c80ac31ea0e178ea748ede7447358cdb6dbbd4da` |
| Portable evaluator ZIP SHA-256 | `a821724c68184bea37ebedfc9f4737813e7b97afc92332a3621c18af0d328f3f` | `33c9e9a96573b5885a3a2904a98c8d270756a41f064588292aa1e9d812e39987` |
| CyberSand native module SHA-256 | `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375` | `c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada` |
| `index.pck` SHA-256 | `c880a49eda0b1daf876ea1024b7faff3beafa68439a2bda68792706dc1db51e2` | `5df7038f4e7e72ed3cbc828e037fb1a588a4f02bd08820c941cda3954c2445ad` |
| Packaged `SHA256SUMS` SHA-256 | `90d3680f90ed0d0850aa52edbb37f669fcd11b9dae9a3c44e7d7ea97ff074dd0` | `7bf7132bc44deb70bc565792f3f34e1bda10012ff25d2e0064f978ee11bd4253` |

Original ZIPs, manifests and independent `custody-receipt.json` files are retained
outside the checkout under
`../qualification/hosted/46559637847/15444733744/` and
`../qualification/hosted/46559637847/15445552019/`. Build evidence artifacts
[15445227504](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445227504)
and
[15444444049](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444444049)
retain the original compatibility/threaded build logs and passing pre-package
static inventories. The packaged seal includes the evaluator's additional
launcher/documentation files; it is recorded separately from the export seal.

### Live HTTP against the real sealed packages

Fresh extractions of these exact portable ZIPs were served on loopback by each
package's own `serve_web.py`. Compatibility used `--without-isolation`; threaded
used the normal isolation headers. The auditor read every sealed file plus
`SHA256SUMS`, including all seven optional UX assets. This used real exported
application/native bytes, beyond the earlier synthetic HTTP controls.

| Local HTTP gate | Result | Original report SHA-256 |
|---|---|---|
| Compatibility, no isolation headers | **43/43**, 39 files | `92e78dbd736b58ad7886997871dac37bb577d8acb6ebe9138a0f982d66097614` |
| Threaded, required isolation headers | **44/44**, 39 files | `886074f0d04b51e30f36f1e17a1fc3b2bb1ce184b0a26e44096b75931f92adc6` |

Every fetched file matched the sealed byte count and hash and its applicable
MIME type. Every response recorded `Cache-Control: no-store`. All compatibility
responses lacked the three isolation headers; every threaded file had the
required COOP/COEP/CORP values. Missing-file requests returned 404, with threaded
isolation headers retained. Before/after hashes of all 39 files were identical,
including the application source manifest and seal. Both owned preview
processes stopped cleanly with exit code 0.

Raw `audit.json`, `audit-command.log`, `server.log`, `server-ready.json` and
`commands-and-identity.json` are retained beneath
`../qualification/static-http-b94-evaluators/evidence/{compat,threaded}/`.
The command receipts preserve the full executable, arguments, paths and bound
URLs. They record Python 3.12.14, `PYTHONDONTWRITEBYTECODE=1`, a 30-second
per-request audit timeout and a 180-second server lifetime cap; each audit
process also had a 120-second orchestration limit. The auditor source SHA-256 is
`49293e9ca0b589115622525337a91e334966dc3dea9d4462c0388066c1892db1`;
the bundled preview script in both packages is
`757afdebe805d7f21c8f6039965235984455cb742cf1a3c403137d7cd476e258`.

The first orchestration request encountered a workspace transport disconnect.
After the workspace returned, the evidence directory was confirmed absent;
there was no partial audit output to claim or replace. The unchanged operation
then completed as recorded above. This infrastructure interruption is distinct
from the retained Firefox navigation failure and from an HTTP assertion failure.

### Actual Windows preview and remaining boundaries

Both Windows jobs exercised their extracted evaluator through its actual bundled
`Start-WebPreview.ps1`, with **18/18 checks passed per profile** and
`synthetic_fixture: false`. The reports cover HTML/isolation, WASM MIME and size,
the browser shell and all seven UX assets' MIME/bytes/no-store headers, refusal
of an existing sibling path and a missing file, and pre-HTTP refusals for a
damaged native module, a missing side module and three invalid resealed identity
documents.

| Windows PowerShell report | Original artifact | Report SHA-256 |
|---|---|---|
| `windows-preview-compat.json` | [15444469957](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15444469957) | `e57ae2024a7716736a893e95184b1365159114f1d7dbf622c006a609e0c6122d` |
| `windows-preview-threaded.json` | [15445617487](https://github.com/techrote/cybersand/actions/runs/46559637847/artifacts/15445617487) | `bb5a5687f30db45e6f6bc369b6f282114a67b41a3a9c19e0b48dc0980102eda2` |

Each delivery manifest was independently compared byte-for-byte with its
original evaluator manifest, and each extracted audit matched that package's
source, profile, native hash and packaged seal. The original Actions archives
have SHA-256
`31b39c811c06f0185b1cc21dddc558487beba392c6bc90e317414022e88d3a2e`
(compatibility) and
`31eda3aca290083ed6faaa6ba94260086b15ee6eb542358d89dfbfd36bcf0c95`
(threaded).

These results support the complete evaluator plus verified local preview route,
strict presentation sharing and static audit as selective-adoption candidates.
The HTTP checks measure file delivery; browser execution remains separately
reported in the hosted application jobs. No external public hosting provider,
CDN cache behavior, HTTP compression configuration, Internet-disconnected native
session or installed PWA was qualified by these package checks. No service
worker, install manifest or cache fallback was added. The PWA decision remains
REJECT for a generic toggle and LAB for a future complete-version contract.
GitHub-hosted Windows Firefox is cloud evidence, with no owner-device, TITAN RTX,
physical touch/tablet or final mainline acceptance claim.

## 2026-12-01 corrected resize-fixture checkpoint

The follow-up source is `4809c59c1e6f7bfa0307039fe87ed1f4918974b0`, tree
`b3d80c7011f54cc8e80ebf74ee64311503e2e471`, qualified in
[campaign 46562359888](https://github.com/techrote/cybersand/actions/runs/46562359888).
The source diff from the preceding checkpoint changes only
`tools/web/ux_app_scenario.mjs`: the native viewport must settle before the integer
resize assertion samples it. Product/runtime source code is unchanged. New
exports were still built and inspected because commit-derived application and
package identities must match this checkpoint. The preceding source's receipts
remain separate.

Both fresh contract jobs passed Python 63/63, Node 18/18, shell 41/41,
display/input 30/30, files 36/36 and offline/share 20/20. Original contract
artifacts are
[Firefox 15447110235](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447110235)
and
[Chromium 15445733606](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15445733606).
Their API-verified archive SHA-256 values are respectively
`0eda045f87883d5fe2e80ecdd9ec474b1baab24cef6c56c7192fafdad51dc91c`
and `14a7e6e4d5d1bfc2e4098d9fc62cd4520a4d75759d285c8adfb31caad5a6856d`.
The fresh offline/share report hashes are
`b26533cd3e5b679e3303ed8c3052d05ee97ee48533538dc0346de981a7b08606`
(Firefox) and
`116a232d0c4fcc6cbd3977df097250772772d353e471bba14bf461e203698037`
(Chromium).

Both build/seal jobs passed. Fresh build evidence artifacts
[compatibility 15447190964](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447190964)
and
[threaded 15447090995](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447090995)
retain passing static inventories. The compatibility logs also record native
profile archive 61/61, focus input 21/21 and synchronous owner 67/67 checks, with
zero failures; their browser/native scope boundaries remain unchanged.

### Fresh package identities

Each original artifact archive and inner portable ZIP was independently hashed.
Every sealed file in each new ZIP, its closed file set, checksum manifest and
embedded build information were checked against the new original manifest.
Both manifests declare this exact source/tree and a clean source state.

| Identity | Compatibility | Threaded |
|---|---|---|
| Original evaluator artifact | [15446507278](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446507278) | [15446307394](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446307394) |
| Original Actions archive SHA-256 | `6e0c9a364624f1cfed0caa95ba553a477447e1d16e4fec0c819035e3663eb54f` | `c725ecab5a8b24083872173d203be010067c2c7c14299ccef94bacba856cd26c` |
| Portable evaluator ZIP SHA-256 | `5544e6c66dfb7565f0d57a791ce3ef9921d28a32f27884ffada517cc836ea90a` | `0b382748c91eb1d725831070d2cf5d5c7e5d5acb09f256a5094d98cd49af98e1` |
| CyberSand native module SHA-256 | `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375` | `c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada` |
| `index.pck` SHA-256 | `4132bcec9c84d3d0d438ba8767a5494b6bb0db093df247402e105f61269bebe9` | `9b7effa3d28d35b0134b9949deb5945f818c06cac6ca1f162572cfefb05eb077` |
| Application-input SHA-256 | `8aeb14c478f1e4ec722dd466b5fa9f0a03089506d834ee18588e0cd44a62d0e4` | `2c8d759b620e526461ab1a0656268382282faecfd431bca46946e99ebaeaad65` |
| Packaged `SHA256SUMS` SHA-256 | `2b8bc2414c2402ba79151be748c52ecdffb15af73e94879bd71774617e4aed13` | `9129fce5a4012aa254957c734aa8f5d3763f0f1d4cf2a9014f6320879497c1fe` |

The native-module hashes happen to match the preceding packages; that equality
was measured from these newly downloaded bytes. The new PCK, application-input,
seal and ZIP identities were measured independently. Local original artifacts,
manifests and custody receipts are retained under
`../qualification/hosted/46562359888/{15446507278,15446307394}/`.

### Fresh real-package HTTP and Windows preview results

The same auditor was run against fresh extractions of these new sealed packages,
using each bundled Python preview and distinct evidence directories. Compatibility
again used no isolation headers; threaded retained all required headers. Every
file's bytes and applicable MIME type matched, every fetched file recorded
`no-store`, and missing paths returned 404 with the required threaded headers.
All 39 payload files and both source manifests were unchanged before/after.
Both owned servers stopped cleanly with exit code 0.

| Live HTTP audit | Result | New report SHA-256 |
|---|---|---|
| Compatibility | **43/43**, 39 files | `30420de3de908ba995ff59ee09349ddc27a8d91ade9a0a646db815764fd016e4` |
| Threaded | **44/44**, 39 files | `793f6f17bf54969c4cb8b4e8971e4d9ddf2cb5be2bd6ba7ff04c379c125518a4` |

Raw reports, command receipts and server logs are retained separately at
`../qualification/static-http-4809-evaluators/evidence/{compat,threaded}/`.
The exact commands and environment are in each `commands-and-identity.json`;
the 30-second request timeout, 120-second audit process limit and 180-second
preview lifetime cap were unchanged. These new runs completed without a
transport interruption or retry.

Both new Windows PowerShell preview reports passed **18/18** with
`synthetic_fixture: false`. Each delivery manifest was compared byte-for-byte
with its new original evaluator manifest. Each extracted audit matched the new
source, profile, native hash and packaged seal; all seven UX asset hashes also
matched the fresh package receipt.

| Windows report | New original artifact | Report SHA-256 |
|---|---|---|
| `windows-preview-compat.json` | [15447322418](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15447322418) | `a5f0fd22b792302f58cde10498a7180a59c90bf3502e383c483ad045f08a7851` |
| `windows-preview-threaded.json` | [15446188645](https://github.com/techrote/cybersand/actions/runs/46562359888/artifacts/15446188645) | `c12b6bf283be1e99107959d6a82b192fc3bbeb258e0fce8cdaa7127a972a1210` |

The original Windows artifact archive hashes are
`d501449806e3068f65690e4e9f7c0e3b0a90490cdc0d5266af955bfa917a0d31`
(compatibility) and
`46d7321544fbedf546678b612bfa33e71cc89bbdda7082050663b8553cb27ebb`
(threaded). The source-bound local handoff is
`../qualification/hosted/46562359888/c-lane-summary.json`.
The [qualification ledger](qualification.md) separately owns the corrected
application scenario and recovery outcomes. External-host/CDN, installed PWA,
Internet-disconnected native-session and physical-device limitations remain as
stated above; no product promotion or mainline acceptance follows from these
cloud delivery checks.

## 2026-12-02 bounded view import and audit continuation

This continuation extends the research worktree after reconciliation with
owner integration `e0d87528017e79a7457cca60b883976281a433f0` and accepted main
`7b991938`. The checks below identify the exact changed module and apparatus
bytes; they are local source-delta evidence, not a new native application or
evaluator qualification. The preceding 4809 application/package receipts retain
their original scope. The owner Windows standard-user socket transport is
preserved by the root integration, with the optional seven-asset UX receipt
and `.mjs` delivery checks composed into that transport.

### Presentation-file experiment

The new picker closes the former download-only loop without importing a second
design format. All nine supported view/scale combinations round-trip through
the small document. Pure contracts refuse extra/private fields, malformed and
nonstring values, unsupported versions/settings, duplicate decoded keys and
UTF-8 byte-limit violations. The UI requires an explicit preview/apply step,
reports display-provider refusal and fences cancellation/replacement/destruction.
Only the existing `ux_offline_share.mjs` runtime asset changes; the mount
signature and seven-asset receipt file set remain unchanged.

| Local gate | Outcome | Retained scope |
|---|---|---|
| Node presentation/document contracts | **10/10** | Original URL/controller controls plus exact schema, duplicate-key and byte-bound rules. |
| Chromium 141.0.7390.37 | **33/33** | Real DOM, picker, FileReader, download and worker lifecycle with synthetic application identity. |
| Firefox 142.0.1 | **33/33** | Same independently executed browser route. |
| Python static-auditor controls | **18/18** | Synthetic sealed packages, actual local HTTP and a real interrupted CLI process. |

Both browser runs used Node v24.22.3 and pinned Playwright 1.56.1. Each had zero
page errors, console errors and page crashes. The actual downloaded settings
file was selected through the browser picker and previewed before application.
Invalid UTF-8 and an oversized file were refused, with the oversized control
confirming no `readAsArrayBuffer` call. A separate held-FileReader apparatus
delivered a captured completion after cancellation; that stale-callback control
uses real browser File bytes but does not establish physical file-device timing.
The independent cache-controller page remains separate from the deliberately
failed offline reload, preserving the original Firefox correction.

The original reports are in
`../qualification/2026-12-02/offline-share-import-chromium-01/report.json` and
`../qualification/2026-12-02/offline-share-import-firefox-01/report.json`, with
SHA-256 respectively
`dccd9fad80a24ba2004ee7b33a69d2b2e8dcb516cea84a3ef2b533b391f5d8aa`
and `0b751d293015853ea210bfc779b79d1882e80a7a11adee6b24491390719ad34d`.
The retained 360-pixel Firefox capture shows wrapped, reachable sharing controls;
it is an isolated fixture, not acceptance of the composed native Workbench.

The browser commands were run sequentially with
`PLAYWRIGHT_BROWSERS_PATH=/workspace/scratch/429869c9ff38/toolchains/playwright`:

```sh
node --test tools/web/test_ux_offline_share.mjs
node tools/web/test_ux_offline_share_dom.mjs --browser chromium \
  --output ../qualification/2026-12-02/offline-share-import-chromium-01
node tools/web/test_ux_offline_share_dom.mjs --browser firefox \
  --output ../qualification/2026-12-02/offline-share-import-firefox-01
```

### Static-auditor correction and cancellation

Review found two concrete evidence failures. A truncated gzip response could
raise `EOFError` outside the former exception boundary and lose the report.
Separately, a controlled PCK response supplied the exact 38 sealed bytes while
declaring 48 bytes; the former auditor labelled that response passed. Its
unchanged original result and finding are retained in
`../qualification/2026-12-02/static-audit-framing-negative-01/`. That positive
label is a recorded apparatus defect, not delivery acceptance.

The corrected auditor retains truncated gzip/framing errors as failed file
observations and compares the declared length against counted wire-body bytes,
before any optional gzip decoding. It preserves the previous exact-body,
MIME, isolation, redirect and missing-file controls. The final regression
refuses the overdeclared-length case for both plain and gzip responses while
valid gzip delivery still passes. It adds actionable, deduplicated advice and
optional phase/file progress without buffering whole response bodies.

The actual CLI cancellation control waits for the local server to receive a
request, sends POSIX SIGINT, and verifies a retained cancelled report, zero
completed HTTP files, a marked interrupted file, no missing-file acceptance
and exit code 130. This signal-delivery control is explicitly POSIX-only; the
cross-platform pure cancellation controls retain already completed observations
and make no local identity claim if verification was cancelled before completion.

The final command was
`python3 -m unittest discover -s tools/web -p test_audit_static_deployment.py -v`,
with a 90-second outer limit. Its original log and source-hash receipt are in
`../qualification/2026-12-02/static-audit-controls-02/`.
The earlier 17-control pass remains separately retained in
`static-audit-controls-01`; it predates the newly revealed framing control and
does not qualify that correction.

| Exact source file | SHA-256 at the reported focused execution |
|---|---|
| `ux_offline_share.mjs` | `f3fbcf2ebf97523303c45c3bda53b1d1b54e0bc2ed270a9d7282325b6fbdbbe0` |
| `test_ux_offline_share.mjs` | `2a1207e1c6d5fe641aa1b712b70828f2f56e26e8b9b0d776ee043af70fa3ea23` |
| `test_ux_offline_share_dom.mjs` | `27e5da76636683ff94d41026946bf7b74306618b49ae26d70766ad35db3f33be` |
| `audit_static_deployment.py` | `d1dea37cba0d5825b75ef45c5c8fb068011099cd0cd94a936b0d79214e8c9805` |
| `test_audit_static_deployment.py` | `2cc23b34edc5f401f6791a680905fb582dc25a28d84d99c1946384fdc78a1710` |

No service-worker installer, cache takeover, PWA manifest, storage migration,
simulation change or backend sharing service is introduced. Current-source
native/browser/evaluator qualification, external-host cache behavior and actual
Internet-disconnected native use still need their own evidence. Cloud pointer
and browser automation cannot establish physical tablet, owner Firefox,
Windows desktop ergonomics or TITAN RTX acceptance. Draft/HOLD and the
no-generic-PWA decision remain in force.

### Explicit evaluator launch follow-on

Read-only review found that the packaged evaluator opened ordinary CyberSand
while its owner guide contained no LAB activation path. The new optional
`Open CyberSand UX Lab.cmd` and `open-cybersand-ux-lab.sh` make that deliberate
choice discoverable. They are packaged, together with `UX-LAB-START.txt`, only
when the already verified payload declares the strict seven-asset UX receipt.
These three auxiliary files join the evaluator seal; no eighth runtime UX asset
or alternative application is introduced. The ordinary launchers retain their
previous commands and defaults.

Python `--ux-lab` and PowerShell `-UXLab` add only `?web_ux=1` to the selected
launch address after original whole-payload verification. Neither changes the
origin/port, selects another port, edits browser storage nor installs a cache.
An evaluator without the declared laboratory refuses the option before
listening. Python's ready receipt retains the original base `url` and adds the
explicit `launch_url` and `ux_lab` fields; existing orchestration keeps the same
base-address contract. The Windows standard-user C# socket transport is unchanged.

The short LAB guide explains launch, stopping/keeping the local preview open,
profile-origin ownership, view import, save acknowledgement and cache-worker
refusal. The ordinary guide now asks the owning tab to Save & Menu before a
second tab retries. Hosting guidance puts host configuration outside the
immutable version directory and preserves sealed examples, reports and backups
in their proper locations. No installed PWA or browser offline-cache guarantee
is added.

The focused local Web delivery suite passed **24/24** at 02:35 UTC on 2026-12-02.
The three new cases verify the sealed launcher/guide bundle, an actual fresh
extracted Python preview with the LAB query, unchanged origin and original
verification, and pre-listen refusal when the LAB receipt is absent. The
extracted positive case also damages an owned copy of `ux_lab.mjs` and confirms
checksum refusal with no ready/listener receipt. The existing ordinary preview,
closed-payload and provenance negatives remain in the suite. No local browser
or actual PowerShell process was started for these checks.

Original log and final source-byte receipt are retained at
`../qualification/2026-12-02/launch-package-controls-02/`. The earlier
`launch-package-controls-01/` remains separate: the final guide corrects its tab
name to About, and the final PowerShell working copy preserves the repository's
declared CRLF form before its hash is recorded. The final package/preview hashes
are:

| File | SHA-256 |
|---|---|
| `tools/package_web.py` | `1e4e68926480d8ee70acb051d8727f6d129fe2604a59db95c83f06140efbe6d3` |
| `tools/serve_web.py` | `f00659c0ccd50765e2552c85aac11309a412f2966f5552b31dac4346228f5922` |
| `tools/web/Start-WebPreview.ps1`, CRLF bytes | `91a5043d4a6f757efdb1c744de7a5876e5f7f66a54e84d1a01838ca14a1176fa` |
| `tools/web/test_web_delivery.py` | `56014c32fd94f55873cb4e1bbb3931b63c91f7e8e9c105d10203ff8522702386` |
| `tools/web/test_windows_preview.py` | `aba74b8c0f0def80593505fb1cd5db8ca5a7a69d719359ef20ac95c0251777c1` |
| `tools/web/UX-LAB-START.txt` | `6856fd997b600bc171c6305809757885c1a2b52cd5dcf310d5672f8be61d0214` |

The additive Windows helper preserves all ordinary transport and standard-user
checks, then starts a separate owned `-NoOpen -UXLab` process on an explicitly
reserved test port. It checks the query-selected address, original HTML bytes,
isolation/no-store headers and process identity. Its result explicitly excludes
browser launch/execution. That actual Windows helper and new complete evaluator
bytes remain pending the forthcoming hosted campaign; local Python passes and
unchanged transport text do not supply Windows acceptance.

### Rejected request-policy gate: observed redirect counterexample

The 2026-12-02 follow-on tested a qualification-only context route that allowed
the exact local preview origin and denied other HTTP origins. It used fresh
contexts with explicit `serviceWorkers: 'block'`, original streamed responses,
bounded observations and no third-party target. All browser negative controls
used a second owned loopback server. The direct page/module/dedicated-worker/
blob-worker denial controls prevented those four requests from reaching that
server. Shared workers and other protocols were outside the experiment.

This is **rejected as a native self-contained/offline qualification gate**.
Playwright documents that a [route handles only the initial URL of a redirected
request](https://playwright.dev/docs/api/class-page#page-route), that
[page routes take precedence and routing disables the HTTP cache](https://playwright.dev/docs/api/class-browsercontext#browser-context-route),
and that service-worker interception has separate limitations. The proposed
gate therefore attempted to refuse observed redirects or bypasses. A final
Chromium control demonstrated that those observations themselves can be absent.

The retained failing loopback trace is explicit: the browser's `fetch` returned
`redirected: true`, a secondary-origin URL, status 200 and the secondary server's
body; the secondary server also recorded the request. Playwright instead emitted
one request for the original permitted `/redirect` URL and a status-200 response
under that same original URL with the secondary response headers. It emitted no
302 response, redirected-from/to chain or secondary request. The counters showed
three routed, observed and completed requests and zero redirects, bypasses or
nonallowed responses, so the proposed gate would falsely accept that session.
Pinned Playwright 1.56.1 also derives its response URL from its request record;
comparing those two reported URLs would not independently repair this case.

| Retained control | Exact outcome and evidence scope |
|---|---|
| `local-network-chromium-03/report.json` | 17 checks passed, redirect refusal failed; Chromium 141.0.7390.37, original final harness. Report SHA-256 `a15ec52b7fba8796a27556be02182bc814d82c525aa75a0d803350b16f190a10`. |
| `local-network-firefox-02/report.json` | 21/21 on Firefox 142.0.1 with the same final harness; does not override Chromium's counterexample. Report SHA-256 `3f820177bf2cc7e38e2c777c1db821f0e3025d820ab0ac22b12a823afad82c3b`. |
| `local-network-redirect-diagnostic/case-03/report.json` | Third of three bounded trace runs reproduced the missing redirect chain; first two observed it. These are diagnosis, not a retry-based acceptance. Report SHA-256 `515bdc8f5bceb4a48389f350a0f80e49c710b1ef22ff9257929987b75a1792d1`. |

Paths above are relative to `../qualification/2026-12-02/`. The failed original,
all three traces and their exact synthetic source remain retained. The original
helper SHA-256 is `801e457063735eca8a24071b32171316a0dfedda134ca39513795878a928c947`;
the final browser harness is
`911b55b0546695814bd0961495dea803dd6e1f44c1ae81f2a995ac007021da92`.
The helper and both tests were preserved under
`local-network-rejected-apparatus/` with a hash receipt, then removed from the
untracked application-tools candidates. No native dispatcher or workflow uses
the misleading `assertQualified` gate. There is no proxy redesign, replacement
cache, PWA installation or claim of physical disconnection.

An earlier apparatus correction is also retained: Playwright's blocked
service-worker registration resolves as an undefined no-op in this pinned
version instead of necessarily rejecting. The corrected control observed no
registration, controller, context worker or service-worker-script request.
That clarification does not repair the later redirect observation failure.

### First continuation evaluator: exact `d698dc5d` delivery

Hosted run [46798541098](https://github.com/techrote/cybersand/actions/runs/46798541098)
built both profiles from clean source
`d698dc5d9aca994ac19d88101938ae708d97c9f3`, tree
`f6ba692b982be250424e24f0b30d4ba54e22ac5b`. The original artifact ZIPs were
downloaded, checked against their API SHA-256 digests and CRCs, and retained
before extraction. The existing delivery verifier independently checked each
nested evaluator ZIP, all 41 sealed payload files, the application/native source
join and the 1,585-entry application inventory. `SHA256SUMS` is the 42nd served
file. The rejected request-policy apparatus is absent from these evaluators.

| Exact item | Compatibility | Threaded |
|---|---|---|
| Package artifact ID | `15565457360` | `15564857469` |
| Original artifact ZIP SHA-256 | `97c3a8acf4b63679091c9a16b121c5a6f504083ccab597ac6e9f21b7014f94c1` | `0c44ad5d6a53ceb77501d57a4b197010eaef030eaeca303fb922e58ac0ede3e5` |
| Nested evaluator ZIP SHA-256 | `5899be4994ab28bb4cdd480f118387964b109914e67948c3f8744cee9445f66d` | `cfde3935eb74110283cd8a7311a7c61f843429ec569ebeb6adc60c4800272937` |
| Native module SHA-256 | `8c504d09e4b24fcc94d6d14897c51edd59a165ae07302f50c42fd08b327b3375` | `f8d75e903c7c073ff8f66cc722d1f8299c253aaf3ea3704af0ae8196a3921ed4` |
| Application PCK SHA-256 | `0b66f99ff1eac799aeba2a716483329c79188c8d2b843f2927211cfec4bb0c05` | `6a75b78e33efc10f91248b7079e6f8e1b21f971b3ba47d60c994ba5704e5429f` |
| Application inventory SHA-256 | `6b8df28a7e9312f21e1f92d3dcee195ced0b2e4970601ade0b8001c98befec25` | `07d9de4c5a0b5c4b420253cf481e6df43d81b79889a973a510758f3726ca4e3c` |

Fresh actual HTTP audits at 03:04 UTC on 2026-12-02 passed **46/46** for the
compatibility evaluator served without isolation headers and **47/47** for the
threaded evaluator with required isolation. Both used the extracted bundled
Python preview with its explicit `--ux-lab` option, one selected loopback port,
and a ready receipt retaining that origin with only `?web_ux=1` added. All 42
files were compared with their exact local bytes and applicable MIME/framing/
cache contracts; missing-file refusal remained in the audit. Every payload file
hash remained unchanged after the checks, and only the two owned preview
processes were stopped. This is HTTP delivery evidence, not Godot execution,
external-host cache qualification or physical network-disconnection evidence.

The original HTTP report SHA-256 values are
`58dc690fcd1af9a956d235836d95dfa27398dc04602296869e3f5178b6ff5c1d`
(compatibility) and
`440cd7b742b6cd189ed20b99b6c1faf97744b6695548a7d4ec432034c5dffef6`
(threaded). Full commands, ready receipts, logs, original seals, package
verification and compact joins reside under
`../continuation-20261202/hosted/46798541098/`, including
`live-http/{compat,threaded}/` and `c-lane-summary.json`.

The hosted ordinary Windows preview controls passed **26/26** for each profile,
including the explicit UX launch URL/HTML/isolation check. The separate actual
standard-user checks are **failed**: each retained 20 successful checks,
including non-administrator/non-elevated process-token proof, complete PCK/WASM
stream hashes, all seven UX asset MIME/bytes, HEAD, method/Host refusal and idle
connection behavior, then encountered Windows reset 10054 at the original
oversized-header refusal. The failure occurred before the additive UX launch
check and before actual Firefox application execution; it is not reclassified
as a successful refusal. Original application artifacts `15566125685` and
`15565344107` retain both ordinary and standard-user reports, with exact package
identity joins. Any later transport correction requires fresh hosted evidence.

### Narrow Windows refusal correction, awaiting new hosted bytes

The failing header-read/close path originated in the owner's standard-user
TCP preview; its embedded C# was unchanged in `d698dc5d`. After reading the
16,384-byte admission limit, it emitted HTTP 431 and immediately disposed the
connection while the controlled request still had unread tail bytes. The
observed reset is consistent with an abortive close losing the response.
[Microsoft's documented shutdown sequence](https://learn.microsoft.com/en-us/windows/win32/api/winsock2/nf-winsock2-shutdown)
uses Send shutdown and receiving until EOF before close. This is a diagnosis
from retained behavior and source; the original run did not record a packet
capture that establishes the kernel's exact close timing.

The bounded correction changes only that 431 path. It keeps the original header
limit and concurrency cap, emits the original refusal, shuts down sending,
then discards at most another 16,384 bytes for at most one second before the
existing disposal. Those discarded bytes are never parsed or admitted. Normal
file transport, account requirements, bind origin/port and all identity gates
remain unchanged. The original control now requires the complete exact 431 body
and matching Content-Length, followed by a successful ordinary file request.
A reset alone or an incomplete response cannot satisfy the refusal gate; no
retry is added. The original wire helper may finish reading after a reset, but
the new assertion still requires the complete exact response body and length.

Python syntax, whitespace checks and the **24/24** local packaging/delivery
suite pass. Receipt and original log are retained under
`../qualification/2026-12-02/windows-header-refusal-correction-01/`.
The corrected CRLF PowerShell SHA-256 is
`ecdb73ece38975efcfa855409fae4640befcd398c3e2bccc273699656a0ef0f2`;
the strengthened Python helper SHA-256 is
`a68962d41f0cf498dbddefd8275f6f4c8f5505a559f737beda6e8bf21b92e11f`.
No local C# compiler or Windows PowerShell runtime was available. The transport
correction therefore remains pending fresh actual hosted Windows execution.

### Bounded resident-session experiment

[`resident_offline_scenario.mjs`](../../../tools/web/resident_offline_scenario.mjs)
provides a narrower qualification route after the ordinary native Workbench
roundtrip. It compares the complete browser-fetched release identity with the
runner's already verified identity, then requests `context.setOffline(true)`.
A unique same-origin, no-store HTTP request must actually reject, emit an
observed request failure and finish without its timeout firing while the browser
reports offline. This is a browser emulation control; it makes no assertion that
the operating system or every network protocol has been disconnected.

The new native route uses ordinary New blank, trusted mouse paint, Play/Pause
and Download start controls. It requires the observed native generation,
revision, render submission, tick and pause transitions, retains the original
download bytes, and never injects native commands or substitutes a validator.
The exported file is labelled an authored start, not an evolved native
checkpoint or a durable owner-disk save. A `finally` scope restores the context
online even if an operation fails. The passing route must then fetch the same
complete identity and the same response bytes without reloading the session.
It does not qualify a cold offline launch, installed PWA, cache eviction,
physical network disconnection or browser restart.

The deliberate HTTP failure is preserved in the report. Chromium's observed
resource error is classified only with its exact unique probe URL, known
transport-error text, phase and successful failure-control receipt. The ordinary
error gate still rejects any unrelated error. Firefox's helper run returned
`NS_ERROR_OFFLINE` and no console error. The dispatcher must retain console
locations and the exact predicate; a generic offline-error exclusion is not
part of this experiment.

At 03:19 UTC on 2026-12-02, fresh pinned Chromium 141.0.7390.37 and Firefox
142.0.1 helper fixtures each passed **13/13**, with no page exceptions. They used
only owned loopback HTML/JSON and explicitly synthetic Blob bytes. Controls
covered a positive online request, the fresh offline request's absence from the
server, resident fixture editing/download, online identity restoration, changed
served-identity detection and cleanup after an injected callback failure. They
did **not** execute CyberSand, Godot or a native World. The six pure controls also
passed, including entry/restoration failures and exact console classification.

Evidence is retained under `../qualification/2026-12-02/` in
`resident-offline-chromium-01`, `resident-offline-firefox-01` and
`resident-offline-pure-01`. The original browser report SHA-256 values are
`91664f4577cd377d82225babf433ce2f98ae3ecc8e46a34ad97b6dd33a40c2a1`
and `ce1cc298ed23282872da03849cdaf3a0f6890ac1f9f72088c2c27803a91bc9c6`.
The module SHA-256 at these controls is
`5db48448d42a78061e6dc10120fdbadc09adca27671ed376441c1ed9eb14d5fe`,
the browser helper fixture is
`739e54bcba178a83f2a1c6b946f773c3d6026eb4ec6bc15bd557d28ced2386f1`,
and the pure controls are
`97cd6ab1b3ba6aa879c0b520dd4ff72d5527e7cb08bdf021f79892050339f65d`.
Actual native execution and current evaluator identity remain a separate gate.

Independent display-lane review added three native-route guards before its
integration: require a fresh observation after pointer release together with
Workbench readiness; refuse any clipped/non-Fit canvas, open browser tools or
noncanvas topmost hit target; and preserve both causes if an operation and
online restoration fail. The revised helper and pure controls were replayed at
03:25 UTC in fresh `resident-offline-{chromium,firefox,pure}-02` directories:
**13/13** in each browser and **6/6** pure controls. The first-run receipts above
remain bound to their original bytes. The revised module SHA-256 is
`6b62a500fe3b4a105779cbabc0c07e03355f5af2e830925444a54502df1056a2`,
the revised pure controls are
`f751db78c2111ad0559a9b27ec69a440db4dc16d32aa7cd0cc23e36de25e2328`,
and the browser helper fixture is unchanged. These synthetic replays qualify
the helper lifecycle at the revised source; the added native readiness and
canvas preconditions still need the actual application route.
The revised original browser report hashes are
`65e7a24d97251bed11b4e39f9e1149e0b4e5deb197e697d7c499bbdca707b4dc`
(Chromium) and
`f36c7f38da5316b3d3cc00232033803cbc50f0e4e96beda9df090d38c68bb712`
(Firefox).

### Corrected Windows and static delivery at `63bbcf0a`

[Hosted run 46802097684](https://github.com/techrote/cybersand/actions/runs/46802097684)
built fresh evaluators from `63bbcf0a77209a2a411672e87089a99714f04415`,
tree `fcbd8dfa6b038815a7df7c7e6232b40434913c11`, without local changes.
Both archives were independently downloaded, matched to the API's SHA-256 and
size, checked for ZIP CRC/path errors, extracted and passed through the existing
whole-package verifier. Each contains 41 sealed payload files and `SHA256SUMS`.
The application inventory has 1,585 inputs and the native inventory 118; the
profile-specific application and native identities were joined anew rather
than carried forward from `d698dc5d`.

| Identity | Compatibility | Threaded |
| --- | --- | --- |
| Original evaluator artifact | `15567915521` | `15565564618` |
| Original artifact ZIP SHA-256 | `0589d424b237f56688aacc6ba07891a68b14bee9ac3a0c20d79191a7e392191c` | `757f07438c1d11a70ff852cf76a18d14b86ca086f76e70902c35861670bf83a7` |
| Evaluator ZIP SHA-256 | `c9c87ab3bf66637d549857e5076b5ad8026196b7bc16a4e0fa2506f3664ff9f0` | `815fe0176d522438a029fef73785a471c7093cd7d4d52248a96944212977470a` |
| Native module SHA-256 | `586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34` | `c4a52f31c6ad5538aed15d5e4e967a632bcf0dbe5d822ee55befd65c016d9ada` |
| PCK SHA-256 | `259f98eca24a8b15ab3691aa64973b7960a89cb96732e32160acfb05a01dcf1b` | `cafecbf40ab8b6ea95ec2776c428fb58f20783ff163769742d6dd7c4d058fd15` |
| Application inventory SHA-256 | `eb82f5cb837dc74b661ec58878692acf9cf083e3d84a1d525aa3e144d71d73fa` | `cc5c4300aa07976d5112236a40528bbb31ccef6bf48863be1a0d0118cf992c8c` |
| Original build-receipt artifact | `15567571189` | `15566298602` |

The build-receipt archives match SHA-256
`01c071a48192f2b3c54c3c58f898d4f1a80b0800753a3c00c83b36310cecf36a`
and `87f0fa7114232d49a92d56df092084fb885b6a3892340de8b96d64f09539d614`.
One first acquisition of the Threaded build-receipt archive returned HTTP 503;
its failed acquisition record is retained. A fresh temporary download reference
succeeded. No qualification job or test was rerun for that acquisition failure.

At 03:32 UTC, the actual extracted packages passed fresh loopback HTTP audits:
**46/46** Compatibility checks with isolation headers deliberately absent and
**47/47** Threaded checks with its required isolation headers. Each covered all
**42 served files**, including `.mjs` MIME, exact bytes, Content-Length framing,
no-store delivery and missing-file refusal. The bundled Python preview's
explicit UX option selected the same origin/port plus `?web_ux=1`. Every payload
file remained byte-identical afterward, and only the owned preview processes
were stopped. These are HTTP/package checks, not additional native executions.

The hosted Windows originals are in application artifacts `15567004115`
(Compatibility) and `15567386222` (Threaded). Both ordinary previews passed
**27/27** checks; both actual standard-user previews passed **28/28**. All four
reports contain the complete exact 32-byte HTTP 431 body and matching
Content-Length, followed by a successful normal file request. Full streamed
WASM/PCK, all seven UX asset MIME/hash checks, damaged/invalid-package refusal
and the explicit UX launch checks also passed. The strengthened helper and
corrected CRLF launcher hashes match the correction recorded above.

The standard-user reports verify non-elevated, non-administrator process tokens
for the harness, preview and explicit UX preview. Their custody reports confirm
the temporary Users-only account and workspace were removed and no URLACL was
changed. The Windows delivery manifests equal the original evaluator manifests
byte for byte. This qualifies the bounded refusal correction and launcher
transport for these hosted bytes. It does not establish a FIN-only close,
physical owner-machine acceptance or a successful complete application UX run:
the separate Firefox application scenarios later failed at Touch LAB zoom, as
recorded by the display/input lane. The original `d698dc5d` transport failures
remain unchanged evidence.

The complete join is retained at
`../continuation-20261202/hosted/46802097684/c-lane-summary.json`, SHA-256
`be8787049e02ad949028e16ec9db43a0b506aef67d0cb86429409d9f5791e967`.
Its `live-http/{compat,threaded}` companions retain commands, ready receipts,
server logs, auditor output and unchanged-payload checks. The HTTP report hashes
are `8ee5baf86ccc51ba7468660dffecbcf010fac09be407e38cafe270027e5e5260`
and `8f28f9dff926270c8cd4b149658e0d4f28c281fca27e0e419f2163dcbf817243`.
Standard-user preview report hashes are
`89ecef0e2788007a385222442817ab2ddfe885641fb4e0de97ef9d88c0445962`
and `38b372aa1b60cea2301f09d23da81ddeec0ad30e4212d78cb488c6ee08d940ef`.
No external static host, cold offline browser launch, installed PWA or physical
network disconnection was qualified. The no-service-worker distribution remains
the selected baseline.

## Adoption and deployment runbook

This excerpt is for WEB-RENAISSANCE-002 to adopt a coherent experiment or evaluate
an intact LAB package. Disposition remains **Draft/HOLD**. The delivery receipts
above qualify source `63bbcf0a77209a2a411672e87089a99714f04415`;
later source needs its own build, package and browser receipts.

### Start an intact evaluator

Extract the complete evaluator into its own folder. Keep `build-info.json`,
`SHA256SUMS`, the engine/native WASM, PCK, source manifests, guides and launchers
together. Run these commands **from that extracted folder**:

| Environment | Experimental launch | Ordinary launch | Default origin |
| --- | --- | --- | --- |
| Windows PowerShell | `& ".\Open CyberSand UX Lab.cmd"` | `& ".\Open CyberSand.cmd"` | `http://localhost:8000/` |
| Linux/macOS, Python 3.10+ | `python3 serve_web.py --open --ux-lab` | `python3 serve_web.py --open` | `http://127.0.0.1:8000/` |

Double-clicking the corresponding Windows `.cmd` is equivalent. Windows uses
the bundled PowerShell/.NET preview and needs no Python or administrator setup.
The LAB option is accepted only after the original payload verification and
strict seven-asset UX receipt; it adds `?web_ux=1` on that launcher's unchanged
origin/port. Keep the preview window open. If it is already serving this package,
use its printed URL with the LAB query instead of opening a second server.
If another browser opens, copy that printed URL into the chosen browser.
Keep the same hostname and port on return: `localhost` and `127.0.0.1` have
different browser storage, despite reaching the same computer.

Do not launch from inside the ZIP or open `index.html` as a filesystem URL.
Keep downloads, reports and host configuration outside the sealed directory.
A refused checksum or identity is resolved by extracting the complete matching
evaluator again, retaining the refused copy and diagnostics for inspection.

### Publish one complete static version

Publish the unchanged extracted files together under one version directory on
the intended HTTPS host. Review `HOST-FILE-SIZES.json` against that host's
per-file and total limits before upload. The package's
[`HOSTING.md`](../../../tools/web/hosting/HOSTING.md),
[`nginx.conf.example`](../../../tools/web/hosting/nginx.conf.example) and
[`_headers.example`](../../../tools/web/hosting/_headers.example) describe
configuration to place outside the immutable version directory. Do not rename
a sealed example in place or replace missing assets with an HTML fallback.

Threaded delivery requires these headers on the application, assets and error
responses:

```text
Cross-Origin-Opener-Policy: same-origin
Cross-Origin-Embedder-Policy: require-corp
Cross-Origin-Resource-Policy: same-origin
```

Use `application/wasm` for `.wasm`, `application/octet-stream` for `.pck`,
`text/javascript` or `application/javascript` for `.js`/`.mjs`, `text/css` for
CSS and `application/json` for JSON. Retain the examples' no-store behavior for
evaluation. Publish a new complete version directory when bytes change.
Compatibility is a separately built profile that works without isolation;
Threaded must refuse missing isolation. The Compatibility plain-host result
does not qualify an arbitrary third-party host or its cache behavior.

From a matching **source checkout**, audit the selected deployment against its
intact local evaluator. Replace the paths and URL with the selected package and
its directory URL, and use a fresh output filename:

```sh
python3 tools/web/audit_static_deployment.py \
  --directory /absolute/path/CyberSand-Web-compat \
  --url https://example.org/cybersand/complete-version/ \
  --output ../qualification/static-host-compat-01.json \
  --progress
```

The auditor infers required headers from the declared profile, verifies exact
bytes, MIME and response framing, and refuses an existing output file. Ctrl-C
retains a cancelled partial receipt; incomplete checks remain unqualified.
Omitting `--url` performs local structural inventory only. A passed HTTP audit
still needs actual browser launch/input/file/reload qualification.

### Preserve work and cache identity

Before reloading or changing origins, wait for the application's acknowledged
save and retain appropriate exported files. An initiated download does not
establish durable disk storage. Checkpoints require their exact native runtime;
keep the corresponding evaluator ZIP with them. If another tab owns a profile,
return to that tab, use Save & Menu, wait for acknowledgement and then retry.
Do not clear site data to resolve the conflict.

An observed controlling service worker, or an exception inspecting ownership,
causes LAB startup refusal before the engine starts. The application neither
unregisters the worker nor deletes storage. Export available work, then use an
intact evaluator on a clean origin or an appropriate version URL outside that
worker's scope. Absence of a controller is an observation, not proof of all
delivered bytes. No generic PWA/cache installation is offered.

Share links and `.cyview.json` documents contain only the strict presentation
view/scale fields. The document picker is separate from application importers;
review its preview and choose Apply. Unknown values, including `readable` in an
older consumer, must be refused as a complete request rather than partly
applied. Authored worlds and checkpoints use the original application file
workflows and validators.

### Adoption receipts and pending resident-native gate

For the current delivered source, use evaluator artifacts `15567915521`
(Compatibility) and `15565564618` (Threaded) from run `46802097684`, together
with their original manifests and `c-lane-summary.json`. The summary binds
source/tree, application inventory, native/PCK bytes, **46/47** local HTTP checks
over 42 files, and **27/28** ordinary/standard-user Windows preview checks per
profile. Read the separate application UX and recovery dispositions: their
partial failures remain distinct from these delivery passes. All evidence is
cloud evidence.

The resident-offline integration at
`eca3a0c4e7471fba58cc971d1b0b07d353ad448c` adds four native qualification cells:
both profiles in Linux Chromium and headed Windows Firefox. Its helper has
**6/6** pure and **13/13** synthetic fixture checks per browser; acceptance of
the next candidate's four native resident cells is **pending**. The separate
older-application preflight below does not substitute for those cells. The native command used
by the following CI campaign is supported by the source checkout:

```sh
python3 tools/web_browser_smoke.py \
  --directory /absolute/path/CyberSand-Web-compat \
  --browser chromium --scenario resident-offline --ux-lab --skip-native-probe \
  --output ../qualification/resident-compat-01 --timeout-seconds 1800
```

The route retains the ordinary core roundtrip, enters browser offline emulation
only after native startup, retains its unique rejected HTTP probe and authored
download, restores networking in `finally`, compares the complete release
identity, then performs the original F2/reload gates. Windows CI uses
`--browser firefox --headed --windows-preview` with the same scenario. A future
pass would qualify continuity of an already loaded session; it would not
qualify cold offline startup, installed PWA behavior or physical disconnection.
No owner-device or physical tablet acceptance is implied.

### Local resident-native preflight on the unchanged second candidate

One principal-authorized Linux headless Chromium preflight ran on
2026-12-02, 04:05–04:07 UTC, using the intact Compatibility evaluator from
artifact `15567915521`: application source
`63bbcf0a77209a2a411672e87089a99714f04415`, tree
`fcbd8dfa6b038815a7df7c7e6232b40434913c11`, native SHA-256
`586c9f4a5d36bb744a0ba40088a7544bb0767d147dc428b4958dabe900957a34`
and PCK SHA-256
`259f98eca24a8b15ab3691aa64973b7960a89cb96732e32160acfb05a01dcf1b`.
The later qualification harness checkout was
`55e015015ebaf3e4c0cb57c766cc32c6506788f4`; its exact selected source hashes and
dirty checkout status were recorded separately. All 42 evaluator files and the
selected harness sources matched their pre-run hashes afterward. No package
was rebuilt or patched for the run.

Chromium `141.0.7390.37` passed **31/31** checks with the ordinary core roundtrip
enabled. After the explicit offline transition, the unique same-origin
`build-info.json?resident_offline_probe=…` request failed with
`net::ERR_INTERNET_DISCONNECTED`. The native Workbench then created a new blank
world, advancing generation 3 to 4; real pointer painting advanced native
revision 1572 to 2934 while the paused tick remained 0. Play/Pause subsequently
reached tick 32. The original authored-start download completed with 935 bytes,
SHA-256 `481531d4bf0c9b30c7eb8557e9cdfc3f4d469d43ed5949986eefb39410f33958`.
This is an authored start, not an evolved checkpoint or an owner-disk durability
guarantee.

Online restoration succeeded. The complete canonical release identity and the
17,907 raw response bytes matched before and after the offline interval; the
response SHA-256 was
`cdb844bfa60451c6cdc1c09077a7cb2bdd271463236c90c2f25de34786ed3983`.
The original F2 navigation, warm reload, source-identity and restored launch
guidance checks then passed. The raw report retains 10 console logs, one
console error and one request failure. Both error records have the exact unique
probe URL and `resident-offline-http-control` phase; no broader console filter
was used. The recorded page-exception and browser-process-event arrays are
empty.

Original receipts are under
`../continuation-20261202/resident-offline-preflight-63bb-chromium-01/`:

| Receipt | SHA-256 |
| --- | --- |
| `report.json` | `09dcf2b478424a0840b62e5ca2842e9851631f119a0c3c9fc8b8fc80156da083` |
| `preflight-custody.json` | `0d3748567a6e906009df7d40bda4c7076a908e5814dec7ff4c3f758ad698cbf1` |
| `preflight-review.json` | `8a88a4f1fc4d4e82cd766a1b4cd757acec3cdbd07cded1523d0e990cf95fbb73` |

The original command, process/HTTP logs, served identity manifests, copied
harness sources, screenshots and downloaded bytes remain alongside those
receipts. This is a native harness preflight on the older hosted application,
separate from acceptance of a newly built candidate. It qualifies continuity
of that already loaded session under browser offline emulation. It does not
qualify cold offline startup, a PWA, physical network disconnection or a
general network sandbox; the four new-source hosted cells remain required.
