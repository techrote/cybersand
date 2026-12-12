"""Recover the immutable original CP05 packet for the actual migration test."""

import base64
import hashlib
import json
from pathlib import Path
import zlib

CASE = "test_pixelboats_voyage_migration"
FIXTURE = "godot/tests/fixtures/pixelboats_cp05_voyage.json"
ORIGINAL_BYTES = 10_072_880
ORIGINAL_SHA256 = "cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e"


def decode(document):
    if (document.get("schema") != "cybersand.historical-voyage-fixture.v1"
            or document.get("encoding") != "zlib+base64"
            or document.get("original_bytes") != ORIGINAL_BYTES
            or document.get("original_sha256") != ORIGINAL_SHA256):
        raise ValueError("Historical CP05 source identity differs")
    compressed = base64.b64decode(document["payload"], validate=True)
    if hashlib.sha256(compressed).hexdigest() != document.get("compressed_sha256"):
        raise ValueError("Historical CP05 compressed custody differs")
    decoder = zlib.decompressobj()
    packet = decoder.decompress(compressed, ORIGINAL_BYTES + 1)
    if (len(packet) != ORIGINAL_BYTES or not decoder.eof or decoder.unconsumed_tail
            or decoder.unused_data or hashlib.sha256(packet).hexdigest() != ORIGINAL_SHA256):
        raise ValueError("Historical CP05 bounded packet custody differs")
    return packet


def prepare(name, env, output, root):
    if name != CASE:
        return None
    source = Path(root) / FIXTURE
    document = json.loads(source.read_text(encoding="utf-8"))
    packet = decode(document)
    evidence = Path(output) / (name + "-artifacts") / "historical-input"
    evidence.mkdir(parents=True, exist_ok=False)
    target = (evidence / "original-cp05.voyage").resolve()
    target.write_bytes(packet)
    receipt = {"schema": "cybersand.historical-voyage-input.v1", "fixture": FIXTURE,
               "fixture_sha256": hashlib.sha256(source.read_bytes()).hexdigest(),
               "packet_bytes": len(packet), "packet_sha256": ORIGINAL_SHA256,
               "provenance": document["provenance"], "generated_packet": False}
    (evidence / "receipt.json").write_text(json.dumps(receipt, indent=2) + "\n", encoding="utf-8")
    env["CYBERSAND_CP05_VOYAGE"] = str(target)
    return receipt
