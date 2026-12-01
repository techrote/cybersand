---
title: Web UX offline, static-hosting and presentation-sharing experiments
status: Current
document-kind: research
scope: Opt-in browser presentation transport, static package audit and no-service-worker decision; no simulation, persistence or production hosting ownership
canonical-for: []
last-reviewed: 2026-12-01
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
| Tiny downloadable view document | CANDIDATE | Actual browser download tested; it contains only presentation settings, with no World/replay claim. |
| Static host versus exact local seal audit | PROMOTE tooling | Detects stale/mixed bytes, wrong MIME, missing isolation, redirects and SPA rewrites. It does not qualify runtime behavior. |
| Existing complete evaluator plus local preview | CANDIDATE offline route | Reuses the existing verified launcher and closed payload; the local server must remain running. |
| Observed service-worker control notice | PROMOTE contract | A live controller makes cache identity unknown. The panel never clears storage or unregisters workers. |
| Generic PWA export toggle or cache-first fallback | REJECT | It supplies no qualified whole-version admission or invalidation contract for this application. |
| Immutable, fully verified PWA installation | LAB proposal only | No installer, manifest, service worker or offline browser cache is shipped by this experiment. |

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

`ux_view` accepts `standard`, `focus` or `exhibition`; `ux_scale` accepts `fit`
or `integer`. The version is explicit. Missing, duplicate, unsupported or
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
  --output validation/web-ux/static-deployed.json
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
