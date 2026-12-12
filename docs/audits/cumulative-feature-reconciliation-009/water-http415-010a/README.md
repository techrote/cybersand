# Original Water reference transport correction

The actual Windows execution of cumulative source `f41e27a0725d1a10a8c6f4ef4c9cdcb4a67904a5` in [run 48932778947](https://github.com/techrote/cybersand/actions/runs/48932778947) stopped before the original/current simulation comparison. Its execution artifact `16600610774` is 23,278,405 bytes, SHA-256 `cb7509d8bf5d4bbf5aee235802709f14b2802025bd9a5efaefbd422b962499ed`. The retained `reference-staging.json` reports `HTTP Error 415: Unsupported Media Type`. The candidate package/runtime join and original producer/artifact metadata checks completed. There is no `parity.json`, original checkout, or executed historical trajectory in this attempt.

The staging helper sent `Accept: application/octet-stream` to the GitHub API artifact ZIP endpoint. [GitHub's artifact-download contract](https://docs.github.com/en/rest/actions/artifacts?apiVersion=2022-11-28#download-an-artifact) uses `application/vnd.github+json` at that API endpoint and returns a redirect to the binary archive. The correction changes only that request header. It retains API version `2022-11-28`, HTTPS-only redirects, removal of authorization before a different host, the original failed producer conclusion, exact run/artifact/archive/member identities, all 116 original native input checks, independent original checkout hydration and the current package/runtime join.

A focused transport control reproduces HTTP 415 against the unchanged helper and passes after the header correction. All seven custody controls pass, including the six existing controls whose method ASTs remain unchanged. This is controlled protocol validation; it is not a successful hosted artifact download or Water simulation result. The original external probe and strict comparison wrapper are byte-identical to Q, including full launch/configuration/trajectory equality and before/after source/runtime custody. No native or Godot application source changes.

The next actual Windows comparison must still execute the untouched #922 source and its authenticated runtime. Any full policy-envelope, Water configuration or physical trajectory difference must remain visible in the strict result. A catalogue identity difference must not be silently converted into a comparison pass.

The three captured Windows JSON receipts have explicit CRLF-to-LF audit copies, with both raw archive-member and committed-copy hashes recorded in `failure-source-file-custody.json`. The authenticated original ZIP and raw task-evidence copies preserve the actual Windows bytes.

## Raw log custody

Generated `.log` files named by these observations are retained as exact members
of `cybersand-010a-q3-generated-control-logs.zip`, rather than generated source
checkout files. `ARCHIVED-LOGS.json` records each original path, byte count,
SHA-256 and Git blob, together with the durable archive identity. All 25 members
were independently read back and verified before removal from the checkout.
The original failed and successful observations and their result records remain
unchanged; the raw files also remain retrievable at immutable source commit
`11c2e9c24c565f49def6eb471a8c4f982102ab90`. `FILES.json` binds the remaining
tracked evidence and this archive index.
