# Chronological native-contact correction

This is an independently qualified correction to the recorded Tower84/335
interval. The complete actual Tower route is still **unresolved** at85/339.
The later receipt is retained intact in both headless and graphical JSON.

The coordinator previously visited native claims in row order. At84/335 the
carrier at183,168 touches first, at fraction0.169537. The lower-x carrier
at182,168 touches later, at0.934148. Visiting the later carrier first creates
a reservation that blocks the earlier carrier's otherwise clear leftward chain.
The correction measures every bounded contact once, then plans ascending time
of impact. It does not increase physical speed, claim, chain or probe limits.

The reduced regression is `m5_contact_claim_order_follows_the_physical_sweep`
in `native/tests/test_object_shard_native_contact.inc`, invoked by the original
full coordinator executable. It retains the actual recorded compact pose but
uses a small value-world fixture and explicitly synthetic physical receipts.
It checks the clear two-cell chain, a blocked negative control, material census,
original native identity, reciprocal energy bounds and the ordinary ACK.

`old-code-counterexample.txt` was produced by linking the same new fixture
against the coordinator object from4626d42c6 and its matching header. The
expected exit is1: the clear control refuses33,28 after one prior relocation.
`counterexample-main-executed.txt` is the exact small local entry point, including
its original absolute include path. For reproduction in another checkout,
change only that include path to the same coordinator test source. The old
header must accompany the old object because the new derived cache changes
the Coordinator object layout. `coordinator-after.txt` is the complete new
563,100-check suite with a clean0 exit and no failures.

The actual graphical after image shows last accepted native85/physical336. Its
HOLD notice explicitly reports the later failed physical339. The image is not
a claimed rendering of an uncommitted physical frontier. Before screenshots
and the previous84/335 receipt are also retained by the neighbouring Tower
quantization and presentation evidence directories.

Both actual replays use the original16full/1compact/49native populations and
recorded Cut2→compact, Cut6→native inputs. They run as observation evidence;
no Tower correction PASS gate is introduced. The runtime hashes and exact
prototype patch are in `manifest.json`. Local GCC14 development evidence
remains separate from the pinned Linux/Windows publication qualification.
