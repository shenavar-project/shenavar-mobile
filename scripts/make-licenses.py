#!/usr/bin/env python3
"""The Rust crates the phone's core is built from, with their licenses, for «مجوزها» (About).

    python3 -I scripts/make-licenses.py core assets/licenses/rust.json

Reads `cargo metadata` (offline, from the core's lockfile) and keeps what `mobile-ffi` pulls in as
normal dependencies on the phone's targets, the workspace's own crates left out (they are Shenavar itself).
Flutter's packages come from Flutter's license registry at run time; the font's license is registered by
`main.dart`.
"""

import json
import subprocess
import sys
from pathlib import Path

PHONE_TARGETS = ("aarch64-linux-android", "aarch64-apple-ios")


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    desktop, out = Path(sys.argv[1]), Path(sys.argv[2])
    seen = {}
    for target in PHONE_TARGETS:
        meta = json.loads(
            subprocess.run(
                ["cargo", "metadata", "--format-version", "1", "--offline", "--filter-platform", target],
                cwd=desktop,
                check=True,
                capture_output=True,
                text=True,
            ).stdout
        )
        pkgs = {p["id"]: p for p in meta["packages"]}
        nodes = {n["id"]: n for n in meta["resolve"]["nodes"]}
        root = next(p["id"] for p in meta["packages"] if p["name"] == "mobile-ffi")
        stack, reach = [root], set()
        while stack:
            pid = stack.pop()
            if pid in reach:
                continue
            reach.add(pid)
            for d in nodes[pid]["deps"]:
                if any(k["kind"] is None for k in d["dep_kinds"]):
                    stack.append(d["pkg"])
        for pid in reach:
            p = pkgs[pid]
            if p["source"] is None:  # the workspace's own crates
                continue
            seen[(p["name"], p["version"])] = {
                "name": p["name"],
                "version": p["version"],
                "license": p.get("license") or (p.get("license_file") and "see its license file") or "unknown",
                "repository": p.get("repository") or "",
            }
    rows = sorted(seen.values(), key=lambda r: (r["name"].lower(), r["version"]))
    out.parent.mkdir(parents=True, exist_ok=True)
    out.write_text(json.dumps(rows, ensure_ascii=False, indent=1) + "\n")
    print(f"{len(rows)} crates → {out}")


if __name__ == "__main__":
    main()
