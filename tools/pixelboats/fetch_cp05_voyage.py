#!/usr/bin/env python3
"""Authenticate the original CP05 artifact and extract its migration voyage."""
import argparse
import hashlib
import io
import json
import os
from pathlib import Path
import urllib.error
import urllib.request
import zipfile

SOURCE = "49bbb4b5eeeb67257dc59544782b0ff0c9004b36"
RUN, ARTIFACT = 47553140215, 15947889932
ARCHIVE_BYTES = 17074122
ARCHIVE_SHA = "775171f658d88380b4a089d144fc5c311608edcf7a6700947faf4b3f741db38f"
MEMBER = "linux/test_pixelboats_voyage_create-data/wet-voyage.cyboat"
VOYAGE_BYTES = 10072880
VOYAGE_SHA = "cefb35d809926460c9e4c5a518e4160d842e13a96cd98e6cdc771174f585632e"
API = "https://api.github.com/repos/techrote/cybersand/actions/artifacts/" + str(ARTIFACT)


class NoRedirect(urllib.request.HTTPRedirectHandler):
    def redirect_request(self, req, fp, code, msg, headers, newurl):
        return None


def download():
    token = os.environ.get("GH_TOKEN", os.environ.get("GITHUB_TOKEN", ""))
    if not token:
        raise ValueError("CP05 acquisition requires the workflow actions-read token")
    headers = {"Authorization": "Bearer " + token, "Accept": "application/vnd.github+json",
               "X-GitHub-Api-Version": "2022-11-28", "User-Agent": "cybersand-migration"}
    with urllib.request.urlopen(urllib.request.Request(API, headers=headers), timeout=60) as response:
        metadata = json.load(response)
    if metadata.get("id") != ARTIFACT or metadata.get("expired") is not False \
            or metadata.get("size_in_bytes") != ARCHIVE_BYTES or metadata.get("digest") != "sha256:" + ARCHIVE_SHA \
            or metadata.get("workflow_run", {}).get("id") != RUN \
            or metadata.get("workflow_run", {}).get("head_sha") != SOURCE:
        raise ValueError("Historical artifact identity differs from authenticated CP05")
    try:
        urllib.request.build_opener(NoRedirect).open(urllib.request.Request(API+"/zip", headers=headers), timeout=60)
        raise ValueError("Expected a signed artifact storage redirect")
    except urllib.error.HTTPError as error:
        if error.code not in (301,302,303,307,308):
            raise
        location = error.headers.get("Location", "")
    if not location.startswith("https://"):
        raise ValueError("Artifact storage must use HTTPS")
    # The repository token is never sent to the storage redirect.
    with urllib.request.urlopen(location, timeout=60) as response:
        return response.read(ARCHIVE_BYTES+1)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--output", type=Path)
    parser.add_argument("--archive", type=Path, help="Original downloaded ZIP; all digest checks remain mandatory")
    parser.add_argument("--github-env", action="store_true")
    args = parser.parse_args()
    output = (args.output or Path(os.environ["RUNNER_TEMP"])/"pixelboats-cp05-wet-voyage.cyboat").resolve()
    data = args.archive.read_bytes() if args.archive else download()
    if len(data) != ARCHIVE_BYTES or hashlib.sha256(data).hexdigest() != ARCHIVE_SHA:
        raise ValueError("Historical archive bytes differ from CP05")
    with zipfile.ZipFile(io.BytesIO(data)) as bundle:
        if bundle.getinfo(MEMBER).file_size != VOYAGE_BYTES:
            raise ValueError("Historical voyage size differs from CP05")
        voyage = bundle.read(MEMBER)
    if hashlib.sha256(voyage).hexdigest() != VOYAGE_SHA:
        raise ValueError("Historical voyage digest differs from CP05")
    output.parent.mkdir(parents=True,exist_ok=True)
    output.write_bytes(voyage)
    receipt = {"source_commit":SOURCE,"workflow_run":RUN,"artifact_id":ARTIFACT,
               "archive_sha256":ARCHIVE_SHA,"member":MEMBER,
               "voyage_bytes":VOYAGE_BYTES,"voyage_sha256":VOYAGE_SHA}
    output.with_suffix(".origin.json").write_text(json.dumps(receipt,indent=2)+"\n",encoding="utf-8")
    if args.github_env:
        with open(os.environ["GITHUB_ENV"],"a",encoding="utf-8") as target:
            target.write("CYBERSAND_CP05_VOYAGE="+str(output)+"\n")
    print(json.dumps(receipt,sort_keys=True))


if __name__ == "__main__":
    main()
