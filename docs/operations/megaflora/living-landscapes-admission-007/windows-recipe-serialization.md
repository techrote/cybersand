# Windows scientific recipe serialization correction

Frozen application and native source: 023fd847a904a1e05d549acd3de6c7178445145a.
Run 47589316245, job 145891694482, artifact 15962396693 (raw archive SHA-256
84ec8f5355c3c05bc0ff781dfffe9532dc7797790a4d8a9460e201db840dbbc6) failed the
historical recipe identity preflight. Retain the failure. Both control and
candidate, one and four workers, completed the historical refusal at 8191,
without executing a cut. All four raw recipes are 3412 bytes, SHA-256
c41d7f55c2335560f8857256840ef43da60e51f7083f1dc5e3d1c3d4be29770b.
Replacing CRLF with LF yields the exact previously registered 3216-byte
recipe SHA-256 e7bc61611d28a096f6f63e08641e9d5c75e1919bb34cc56b78fdaf852f1655fa.
This is text-mode platform serialization, not a changed recipe.
The original C++ executable is untouched. The successor runner and reader
authenticate both exact raw encodings, retain raw bytes, record both hashes,
and reject every other raw digest. No historical failure is reclassified;
neither successor was executed on this failed Windows attempt.

The prior documentation/provenance failure identified five missing
max-parallel matrix caps. Added explicit caps of 2/8/4 and 4/8 without
changing the worker populations or acceptance conditions.
