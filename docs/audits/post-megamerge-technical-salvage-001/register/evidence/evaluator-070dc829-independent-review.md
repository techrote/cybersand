# Independent review of evaluator salvage PR #1010

**Disposition:** no blocking source or scoped-qualification finding at the reviewed revision. Existing Draft/HOLD and owner review remain in effect.

Final source `070dc829fb4fa6bae57dfb5d0253d571ab306507`, tree `22292b1c1263e6a83f563d77e60a1e2fd2f94312`. [Scoped run 49072430024](https://github.com/techrote/cybersand/actions/runs/49072430024) completed successfully in all six jobs.

## Implementation and current-main compatibility

The optional evaluator observer, early-close fixture and three-session fixture remain exact blobs from donor #939 at `80e6576109731fc978b80e33600b897226ab7a3a`. Current native source, Main, ordinary launcher, navigation and shared Workbench owners are unchanged. The observer follows actual launcher/current-scene ownership, applies the existing ordinary admission route, releases references on return to the launcher, and measures close completion only after admitted scene owners are retired.

The original donor transition fixture expected a navigation callback without arguments. Current main requires the originating scene identity. The revised fixture captures the real pending Main ID, confirms that current navigation refuses it after observer retirement, then separately queues an actual engine launcher admission. That second admission is explicitly an observer-only teardown adversary; it does not represent ordinary navigation authorization. Both entered scenes, their weak references, and the native workers must retire before fixture completion.

## Actual resulting-source execution

| Case | Linux | Windows | What the receipt establishes |
| --- | --- | --- | --- |
| Early close | 4 checks, zero failures | 4 checks, zero failures | Closing before deferred startup admits no scene owner. |
| Three sessions | 41 checks, zero failures; X11 | 41 checks, zero failures; Windows/ANGLE | Three ordinary Workbench admissions, Menu and F2 routes, three retired native workers. |
| Pending replacement close | 27 checks, zero failures; X11 | 27 checks, zero failures; Windows/ANGLE | Real pending Main, refused stale callback, separate late-engine launcher, both scene owners retired. |

All six processes exited naturally with code zero, joined successfully, and recorded no diagnostics. Every case retained its full 3,940-second registered allowance after a separately bounded 1,200-second import. Both transition receipts observed an actually started pending native worker before its retirement. All six repository checks and receipt-control groups passed. Synthetic Menu/F2 routes and the late-scene injection do not qualify physical input.

## Independent evidence checks

The reviewer separately downloaded all six final archives and verified their size, ZIP integrity and SHA-256 against live GitHub artifact metadata. In every archive, 3,075 nonexempt recorded custody-file hashes match the exact Git objects under the tracked checkout line-ending rules; four named platform-runtime paths are separately authenticated. The preserved native manifests account for all 228 native source inputs. Raw import and test log hashes, commit/tree identities, engine hashes, platform runtime pairs, display admission and semantic receipts were checked.

| Platform / case | Artifact | ZIP SHA-256 |
| --- | --- | --- |
| windows / sessions | [16659070098](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16659070098) | `5d0263c62bdc4e6ec7026b217abd592533116ce15f573476792288b38dccd9be` |
| linux / transition_close | [16658801400](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16658801400) | `d3b9beb51ae3fc5f9e9b71eb5959c75b34369b1fb34115ebce27f5457bb0ee29` |
| linux / sessions | [16658643112](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16658643112) | `2636dbc3f5e8eaec67d4df5b4bc1f01baf77f4b63cc2e604549e831629d0308b` |
| linux / early_close | [16658538817](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16658538817) | `bf4be3c1afeb9fdf7e59479c04a0345d1d4a07bebd1b4c998394a18ae8fe37a7` |
| windows / early_close | [16658384390](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16658384390) | `50ec7152a57534b89d689fa05e82d6038217b71ea6d4376a3b37c9f504ea8808` |
| windows / transition_close | [16657689536](https://github.com/techrote/cybersand/actions/runs/49072430024/artifacts/16657689536) | `9079180e6840feb9b682647019fb86868c8213e77e3cf603f12ac11b5cc57030` |

The completion reader refuses absent or duplicate success footers, inherited observer success without fixture completion, nonzero or nonintegral exit codes, malformed/duplicate/nonfinite JSON, wrong counters, missing owner retirement, incomplete navigation routes, and missing or falsely labeled stale-callback/injection evidence. Six local adversarial test groups passed during independent review; these parser controls supplement the actual engine runs.

## Preserved failures and qualification limits

[Initial run 49071634831](https://github.com/techrote/cybersand/actions/runs/49071634831) remains failed. Both original transition fixtures naturally exited with 23 checks and one failure after the obsolete zero-argument callback error. Its other four engine cases passed; their repository gate rejected the newly introduced document because it was not registered in the documentation corpus. The final revision adapts only the transition fixture/receipt contract and folds documentation into the existing canonical Art providers contract. The production observer remains the original donor blob. All six initial archives were independently hash-checked and retained in the initial review report.

This review establishes the narrow source and lifecycle controls above. It does not establish physical input, owner hardware acceptance, live provider service behavior, portable package or installer acceptance, or the remaining broad #939 obligations. No merge, ready promotion or historical HOLD reversal was performed.

## STRATA successor status

[PR #1001](https://github.com/techrote/cybersand/pull/1001) ordinary [documentation/provenance run 49069242668](https://github.com/techrote/cybersand/actions/runs/49069242668) completed successfully at exact head `0311bcabb30d848e7ed0acdf02cd67ec2b477981` on 13 December 2026 at 05:38 UTC, including the material-catalogue shadow-compatibility gate. The PR description and world salvage register now reflect this final result. Its scoped Linux/Windows qualification and architecture checks were already successful; Draft/HOLD and broader owner review remain unchanged.
