#!/usr/bin/env python3
"""Check trusted, published packages on an isolated native runner."""

import hashlib
import os
import platform
import re
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path
from urllib.request import urlopen

from version import VERSION

TAG = f"v{VERSION}"
BASE = f"https://github.com/kaixinbaba/tidefront-vanguard/releases/download/{TAG}/"
CERT = "971194f48040d45b95873c7de71fad3b0c74173dcd4b277a489bddbe57234fd7"


def sha256(path):
    with path.open("rb") as f:
        digest = hashlib.sha256()
        while block := f.read(1024 * 1024):
            digest.update(block)
        return digest.hexdigest()


def download(name, folder):
    path = folder / name
    with urlopen(BASE + name, timeout=150) as response, path.open("xb") as dest:
        while data := response.read(1024 * 1024):
            dest.write(data)
    return path


def require(value, message):
    if not value:
        raise SystemExit(message)


def check_desktop(target, archive, folder):
    release = folder / "native"
    release.mkdir()
    if target.startswith("Linux"):
        with tarfile.open(archive) as tf:
            tf.extractall(release, filter="data")
        (executable,) = release.glob("*/Tidefront." + target.split("-")[1])
    elif target.startswith("macOS"):
        subprocess.run(["ditto", "-x", "-k", archive, release], check=True)
        (app,) = release.glob("*/Tidefront.app")
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        subprocess.run(
            [
                "lipo",
                next((app / "Contents/MacOS").iterdir()),
                "-verify_arch",
                "arm64",
                "x86_64",
            ],
            check=True,
        )
        (executable,) = app.glob("Contents/MacOS/*")
    else:
        with zipfile.ZipFile(archive) as z:
            z.extractall(release)
        (executable,) = release.glob("*/Tidefront.exe")
    (version,) = release.glob("*/VERSION")
    require(version.read_text().strip() == VERSION, "Wrong bundled version")
    print(platform.system(), platform.machine(), executable.name, flush=True)
    for name, flags in (("start", []), ("campaign", ["--campaign"])):
        log = folder / (name + ".log")
        proc = subprocess.run(
            [
                executable,
                "--headless",
                "--log-file",
                log,
                "--",
                "--qa",
                *flags,
                "--check-window",
            ],
            cwd=executable.parent,
            timeout=60,
            capture_output=True,
            check=False,
        )
        output = proc.stdout + proc.stderr + (log.read_bytes() if log.exists() else b"")
        text = output.decode("utf-8", errors="replace")
        print(text[-1200:])
        require(
            proc.returncode == 0
            and f"WINDOW CHECK {name} " in text
            and "ERROR:" not in text
            and "SCRIPT ERROR" not in text,
            f"Startup failed: {name}",
        )


def check_android(archive, folder):
    sdk = Path(os.environ["ANDROID_HOME"])
    tools = sdk / "build-tools/36.1.0"
    apk = subprocess.check_output(
        [tools / "apksigner", "verify", "--verbose", "--print-certs", archive],
        text=True,
    )
    print(apk)
    require(
        f"certificate SHA-256 digest: {CERT}" in apk,
        "Unexpected Android signing certificate",
    )
    info = subprocess.check_output(
        [tools / "aapt", "dump", "badging", archive], text=True
    )
    for line in info.splitlines():
        if line.startswith(
            ("package:", "native-code:", "sdkVersion", "launchable-activity:")
        ):
            print(line)
    require(
        f"versionName='{VERSION}'" in info
        and "io.kaixinbaba.tidefront.vanguard" in info,
        "Android metadata differs from the release",
    )
    require("'arm64-v8a'" in info and "'x86_64'" in info, "Android ABI missing")
    require("android.permission.INTERNET" not in info, "Unexpected network permission")
    subprocess.run(
        ["bash", "tools/test_android.sh", str(archive), str(folder)], check=True
    )


def main():
    target, digest = sys.argv[1:]
    require(
        re.fullmatch("[0-9a-f]{64}", digest),
        "Supply a trusted SHA-256 of SHA256SUMS.txt",
    )
    require(
        target
        in {
            "macOS-universal",
            "Windows-x86_64",
            "Windows-arm64",
            "Linux-arm64",
            "Linux-x86_64",
            "Android",
        },
        "Unknown platform",
    )
    suffix = (
        ".tar.gz"
        if target.startswith("Linux")
        else ".apk"
        if target == "Android"
        else ".zip"
    )
    filename = f"Tidefront-{TAG}-{target}{suffix}"
    with tempfile.TemporaryDirectory(prefix="tidefront-release-") as scratch:
        folder = Path(scratch)
        manifest = download("SHA256SUMS.txt", folder)
        require(sha256(manifest) == digest, "Manifest hash mismatch")
        records = [
            line.split("  ", 1) for line in manifest.read_text("ascii").splitlines()
        ]
        (expected,) = [h for h, path in records if path == filename]
        package = download(filename, folder)
        require(sha256(package) == expected, f"Invalid SHA-256 for {filename}")
        print("SHA256 OK", filename, expected, flush=True)
        if target == "Android":
            check_android(package, folder)
        else:
            check_desktop(target, package, folder)
    print("NATIVE PASS", target)


if __name__ == "__main__":
    main()
