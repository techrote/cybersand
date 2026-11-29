#!/usr/bin/env python3
"""Admit this explicitly activated, Draft/HOLD presentation-only CI campaign."""
from __future__ import annotations
import json
import os
import urllib.request
import common as c


def main():
    request = json.loads((c.ROOT / ".github/wb-ergonomics-netgraph-run.json").read_bytes())
    c.need(request == {"schema": "wb-ergonomics-run-v1", "mission": c.MISSION, "accepted_main": c.BASE,
                       "pull_request": 796, "phase": "qualify-and-package", "run_epoch": request.get("run_epoch"),
                       "physical_owner_evaluation": "HOLD", "native_changes": False}, "Unrecognized campaign request")
    c.need(type(request["run_epoch"]) is int and 1 <= request["run_epoch"] <= 20, "Invalid bounded run epoch")
    who = c.identity()
    c.git(c.ROOT, "merge-base", "--is-ancestor", c.BASE, who["source_commit"])
    c.need(not c.git(c.ROOT, "diff", "--name-only", "HEAD").strip(), "Dirty tracked source")
    if os.environ.get("GITHUB_ACTIONS") == "true":
        c.need(os.environ.get("GITHUB_EVENT_NAME") == "push"
               and os.environ.get("GITHUB_REF") == "refs/heads/" + c.BRANCH
               and os.environ.get("GITHUB_SHA") == who["source_commit"], "Foreign event/branch/source")
        headers = {"Accept": "application/vnd.github+json", "Authorization": "Bearer " + os.environ["GITHUB_TOKEN"],
                   "X-GitHub-Api-Version": "2022-11-28"}
        def get(path):
            req = urllib.request.Request("https://api.github.com/repos/techrote/cybersand/" + path, headers=headers)
            with urllib.request.urlopen(req, timeout=60) as response:
                return json.load(response)
        pr = get("pulls/796")
        c.need(pr["state"] == "open" and pr["draft"] is True and pr["head"]["ref"] == c.BRANCH
               and pr["head"]["sha"] == who["source_commit"] and pr["base"]["ref"] == "main",
               "Keep this exact integration PR open and Draft/HOLD")
        c.need(all(get("pulls/" + str(number)).get("merged") is True for number in (767, 785)),
               "Prerequisite integration is not merged")
    print(json.dumps({**request, **who, "admitted": True}), flush=True)


if __name__ == "__main__":
    main()
