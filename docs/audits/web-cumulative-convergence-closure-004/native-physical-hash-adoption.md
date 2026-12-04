# 004 native increment B: exact physical hash batching

Parent 8b24031b68609792791a204c763e42f911ba6176; exact donor 9c80df0d4db2a2ce9b74885b5ee097030e82531f; exact fnv_zero_run.hpp blob c1abe7bda2c5ba55cca4d322a644dcf06f44e17d.

The canonical stream in 003 and the frozen 895 donor was compared line by line. Its body differs only in removal of the local accumulator initial value, templating of the quantity sink, an all-zero Wave cell shortcut (4 + 4 + 1 bytes), and flushing the accumulator before return. No physical fields, projection domains or ordering change. Import the donor wrappers, helpers and header, retaining 003 World lifecycle, all material/plant laws and pressure implementation outside the hash section. No ObjectShard or Rapier adoption.

The standalone World probe now builds every target with CYBERSAND_PHYSICAL_HASH_ORACLE, which aborts on ANY difference with the original byte-at-a-time implementation. It retains all previous rows and adds a 24-tick actual Wave fixture with a mandatory nonzero-flux witness and two canonical rows. It records oracle checks on stderr. This is a source-matched regression control, not production throughput evidence. Qualification pending.

Ordinary production builds use the donor fast accumulator without running the diagnostic oracle. No claim of improvement until matched measurement.
