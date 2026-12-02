# Windows preview refusal and exit-gate qualification

Date: 2026-11-30. Disposition: **Draft/HOLD**.

The Windows evaluator preview server is delivered in each self-contained ZIP. Browser execution is a separate test from serving the exported files.

## Failure and correction

The old traversal fixture expected HTTP 400 or 404. The actual Windows server correctly rejected an encoded parent path with HTTP 403. This made the preview probe fail after its index/header and WASM checks had passed.

Earlier workflow steps ran several native commands inside one PowerShell block without checking every intermediate `$LASTEXITCODE`. A later successful browser command could therefore replace the failed preview command's exit status. Those earlier outer green jobs do not establish that the preview probe passed. Their separately recorded actual browser reports remain evidence for their own assertions.

Source `ddc922c0e771a58eb7ce468d9fbd1d4df324aed7` added explicit exit guards. This exposed the fixture failure in the subsequent clean995 Windows core jobs. The workflow did not continue into those jobs' browser checks after the failed preview command.

Source `7af9430f925d0c099c788f2d65ba1b9cc2b56705` corrects `tools/web/test_windows_preview.py` while retaining the strict exit guards:

- Create an owned, existing sibling sentinel outside the served export root.
- Request its encoded parent traversal and accept only HTTP 400, 403 or 404.
- Verify the sentinel bytes are never returned.
- Separately request a missing in-root path and require HTTP 404.
- Continue requiring exact index bytes, COOP/COEP/CORP headers, and WASM MIME type and length.
- Remove the owned sentinel after the check.

No access refusal was weakened. An expected 403 response is a successful refusal assertion, not successful retrieval.

## Hosted evidence

In [run 46435598230](https://github.com/techrote/cybersand/actions/runs/46435598230), both exact-source Windows core jobs passed all four preview checks and the subsequent actual Firefox application routes. Their logs explicitly report the expected 403 outside-root refusal.

| Profile | Job | Result |
| --- | --- | --- |
| Compatibility | [141909115435](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115435) | Four preview checks and actual browser routes passed |
| Threaded | [141909115668](https://github.com/techrote/cybersand/actions/runs/46435598230/job/141909115668) | Four preview checks and actual browser routes passed |

Original artifacts are `15389315225` (compatibility) and `15388096027` (threaded). They contain preview JSON independently of browser reports and screenshots. Earlier failed995 artifacts `15385770882` and `15385536175` retain the original 403 fixture failure.

## Reproduce

Extract the matching evaluator ZIP first, then run on Windows:

```powershell
python tools/web/test_windows_preview.py --directory extracted/CyberSand-Web-compat --output evidence/windows-preview-compat.json
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
```

Repeat with the threaded directory. The test starts and stops the included PowerShell preview server. The standard browser smoke command in [the Web operations guide](../../operations/web-threading.md) must also pass: HTTP availability alone is not browser qualification.
