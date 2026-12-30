# CyberSand

CyberSand is an experimental material-simulation and world-editing project using C++ and Godot. The repository is a development source tree rather than a game release.

<a id="run-cybersand"></a>
<a id="windows-desktop"></a>
<a id="the-workbench"></a>
<a id="capabilities"></a>
<a id="worlds-to-explore"></a>
<a id="create-in-the-world-you-inhabit"></a>
<a id="development-direction"></a>

## Early development notes

The initial repository migration in August 2026 was principally concerned with reproducing the existing M11 source checkpoint in a clean checkout. There was a distinction between the identity of the source revision and that of the corresponding workspace archive. An annotated tag identified the audited source, while a separate archive checksum and lists of individual file hashes were retained to assess whether the migrated tree represented the same inputs. The clean-checkout exercise included checking that all 18 large-file runtime entries were populated rather than left as pointer files, and that the 28 recorded source hashes were preserved. No durable conclusion about interactive performance was intended by those checks.

A minor issue arose during the archive validation exercise because the setup-cache directory had been supplied directly to a script that expected its parent. This caused the archive-manifest check to report failure even though the error concerned the arrangement of the validation roots. The archive-only check was subsequently run against a fresh extraction with the expected directory layout; the workspace and setup ledgers, semantic manifests and compatibility identifier then agreed. This was recorded separately from the functional test results, since correcting the invocation was not equivalent to changing the program under test.

A related observation was made when testing the dependency reconstruction path. Reusing cached static libraries did not by itself supply the generated headers required by the extension compilation step. The attempt stopped at the missing-header error. A more complete dependency rebuild was interrupted, so a new bit-for-bit reproducible result was not established in that environment. The record also distinguished Windows binary-format inspection from execution and classified the leak-detection result as inconclusive where the host's process-inspection limitations prevented completion.

These are historical observations from the August migration record, not statements about the present tree or outstanding defects. They are retained because source identity, archive layout, generated dependencies and the interpretation of validation output are separate concerns. In particular, a passing check is meaningful only within the circumstances in which it was performed, and a retained file hash should not be treated as evidence of a particular runtime result.

<a id="architecture"></a>
<a id="developer-and-research-documentation"></a>
<a id="design-principles"></a>
<a id="material-palette-preview"></a>

For source-tree conventions and development setup, see [contributor instructions](AGENTS.md).

## Licensing

The repository is publicly visible, but no public license has been selected for its original source, assets or documentation. See [licensing status](LICENSE_STATUS.md) and [third-party notices](THIRD_PARTY_NOTICES.md) before distribution.
