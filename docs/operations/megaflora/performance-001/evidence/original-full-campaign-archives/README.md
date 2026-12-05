# Complete original failed botanical campaigns

These are the exact three independently downloaded original Actions ZIP archives, with the advertised GitHub digests preserved in `archive-identities.json`. They supplement the already retained original receipts and phase data. Their full 1,293 decoded members, including original native binaries, object files, captured source, complete and incomplete raw windows and refused-cut logs, were independently verified before retention. No original failure is relabelled.

See [the full recovery ledger](../independent-first/historical-complete-recovery.json) and [historical analysis](../../independent-qualification.md). The ZIP files have now been explicitly added to Git; checking local file presence alone is insufficient for delivery custody.

## Multipart publication custody

Large logical archive names may be represented by `<archive>.parts.json` and fixed 4 MiB `.part-NNNN` files because the publication transport rejected larger single blobs. Concatenating the authenticated parts reconstructs the exact original archive, including its original SHA-256 and size. No native observation or ZIP member is recompressed or changed. `archive_io.py` is the exact shared evidence-archive helper retained with this standalone packet. When a manifest exists, it requires every part and never falls back to a complete local ZIP. Missing or corrupt parts fail verification, including after a fresh Git export. The older archive-retention receipts describe the earlier local Git checkpoint; the multipart correction records the final transport form.
