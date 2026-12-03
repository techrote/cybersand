# Original largest-forest literal archives

These are the exact two original hosted ZIPs from run [47020868305](https://github.com/techrote/cybersand/actions/runs/47020868305), attempt 1. Each archive is split into five consecutive segments of at most 5,000,000 bytes. No archive was repacked or recompressed. The source and build receipts, executable bytes, complete checkpoint streams, and process outputs remain inside the original ZIPs.

| Role | Source | Artifact | Bytes | SHA-256 |
| --- | --- | ---: | ---: | --- |
| Control | `867b31fcb3bee9a7b092e74641e30053fe1bb27a` | 15681261683 | 21,756,574 | `22a82898cc9e94ac19d5a07bedbb0c772be89fcd7a6f57d31afdcddc6b380bfa` |
| Candidate | `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b` | 15679112176 | 21,768,210 | `35bc517ffff2fdf0ebcf172387ead0838379a18a319fef5c300fbbccbb614cbe` |

## Reconstruction

Check out this complete directory, then run the standard-library-only script from any working directory:

```sh
python3 /absolute/path/to/reconstruct.py --output "/absolute/path/new reconstructed artifacts"
```

The output directory must not already exist. The script authenticates every segment before writing either archive, checks the concatenated original SHA-256 values, and emits `reconstruction.json`. It does not extract or execute archive contents. `parts.json` binds segment order, offsets, sizes, individual hashes, original artifacts, source commits, observer commit, run, and attempt. The two ZIP inventory files describe the original central-directory entries; the complete archive hashes protect all original member bytes.

## Qualification scope

The separate [largest-literal receipt](../largest-literal/README.md) and `../largest-literal/independent-stream-review.json` retain the complete independent comparison. The original 8192 by 1024, one-worker, 32,768-tick forest completed in both sources. All 13 Empty-inclusive dense tuple checkpoints and all 13 complete CYPS snapshots matched byte-for-byte, along with all 32,768 semantic-work rows, native hashes, and applicable censuses. The 26 literal pairs represent 1,312,594,694 logical bytes per role. The final population is 812,661 botanical cells.

This is a functional exactness witness. Its independent functional wall watchdog does not change or satisfy the original 600-native-second performance requirement. Observer-bearing wall times are not throughput measurements. No native run was repeated for this archival publication. The cumulative application source remains frozen at `6571e79cfa9ff9ef5f3cad9bcda21b7aa28f318b`; this evidence does not grant production admission, runtime publication, or physical owner acceptance.

## Fresh public reconstruction

`public-reconstruction.json` records a fresh, isolated Git retrieval of commit `c534fab42cdbb04a87e869379af69c1cdd213314`, followed by reconstruction from its actual downloaded segments. All 16 public files matched their Git object identities; both reconstructed ZIPs matched the authenticated original SHA-256 values and a direct 43,524,784-byte comparison against the retained original downloads. All 550 original ZIP inventory entries were also checked. The verification used a new output directory containing spaces and an unrelated working directory. The only changed root subtree relative to frozen `6571` is `docs`; all 20 other root entries are identical.
