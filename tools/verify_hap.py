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
        version_code = app.get("versionCode", 0)
        if not isinstance(version_code, int) or version_code < 1007000:
            print(f"FAIL: unexpected versionCode: {version_code} (expected >= 1007000)", file=sys.stderr)
            return 1
        if module.get("name") != "entry":
            print(f"FAIL: unexpected module name: {module.get('name')}", file=sys.stderr)
            return 1

        perms = {p.get("name") for p in module.get("requestPermissions", [])}
        required_perms = {
            "ohos.permission.CAMERA",
            "ohos.permission.KEEP_BACKGROUND_RUNNING",
            "ohos.permission.PUBLISH_AGENT_REMINDER",
            "ohos.permission.READ_CALENDAR",
            "ohos.permission.WRITE_CALENDAR",
            "ohos.permission.INTERNET",
        }
        missing_perms = sorted(required_perms - perms)
        if missing_perms:
            print(f"FAIL: missing required permissions in module.json: {missing_perms} (got {sorted(perms)})", file=sys.stderr)
            return 1

        # 3. Ensure sanitized legal docs do not leak personal info
        for legal_file in ("resources/rawfile/legal/privacy.md", "resources/rawfile/legal/terms.md"):
            text = zf.read(legal_file).decode("utf-8")
            if "gmail.com" in text.lower() or "雒远" in text:
                print(f"FAIL: personal info leaked in {legal_file}", file=sys.stderr)
                return 1

        print(
            f"OK: verified {hap_path.name} ({hap_path.stat().st_size:,} bytes, "
            f"{len(names)} entries, bundle={app.get('bundleName')}, "
            f"version={app.get('versionName')} ({version_code}), perms={sorted(perms)})"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
