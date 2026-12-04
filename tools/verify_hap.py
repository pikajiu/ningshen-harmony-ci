#!/usr/bin/env python3
"""Verify built HarmonyOS HAP package structure, manifest, and bundled assets."""

import json
import sys
import zipfile
from pathlib import Path


def main() -> int:
    if len(sys.argv) != 2:
        print(f"Usage: {sys.argv[0]} <path-to-hap>", file=sys.stderr)
        return 2

    hap_path = Path(sys.argv[1])
    if not hap_path.is_file():
        print(f"FAIL: HAP not found: {hap_path}", file=sys.stderr)
        return 1

    with zipfile.ZipFile(hap_path, "r") as zf:
        names = set(zf.namelist())

        # 1. Required bytecode and metadata files
        required_files = [
            "module.json",
            "ets/modules.abc",
            "resources/rawfile/sounds/chime.mp3",
            "resources/rawfile/sounds/ambient_rain.wav",
            "resources/rawfile/sounds/ambient_wind.wav",
            "resources/rawfile/sounds/ambient_stream.wav",
            "resources/rawfile/sounds/ambient_ocean.wav",
            "resources/rawfile/sounds/ambient_fire.wav",
            "resources/rawfile/sounds/ambient_brown.wav",
            "resources/rawfile/legal/privacy.md",
            "resources/rawfile/legal/terms.md",
        ]
        for rel in required_files:
            if rel not in names:
                print(f"FAIL: missing required entry in HAP: {rel}", file=sys.stderr)
                return 1
            info = zf.getinfo(rel)
            if info.file_size <= 0:
                print(f"FAIL: empty entry in HAP: {rel}", file=sys.stderr)
                return 1

        # 2. Validate module.json content
        manifest = json.loads(zf.read("module.json").decode("utf-8"))
        app = manifest.get("app", {})
        module = manifest.get("module", {})

        if app.get("bundleName") != "com.ningshen.app":
            print(f"FAIL: unexpected bundleName: {app.get('bundleName')}", file=sys.stderr)
            return 1
        if module.get("name") != "entry":
            print(f"FAIL: unexpected module name: {module.get('name')}", file=sys.stderr)
            return 1

        perms = {p.get("name") for p in module.get("requestPermissions", [])}
        if "ohos.permission.CAMERA" not in perms:
            print(f"FAIL: CAMERA permission missing in module.json: {perms}", file=sys.stderr)
            return 1

        # 3. Ensure sanitized legal docs do not leak personal info
        for legal_file in ("resources/rawfile/legal/privacy.md", "resources/rawfile/legal/terms.md"):
            text = zf.read(legal_file).decode("utf-8")
            if "gmail.com" in text.lower():
                print(f"FAIL: personal email leaked in {legal_file}", file=sys.stderr)
                return 1

        print(
            f"OK: verified {hap_path.name} ({hap_path.stat().st_size:,} bytes, "
            f"{len(names)} entries, bundle={app.get('bundleName')}, perms={sorted(perms)})"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
