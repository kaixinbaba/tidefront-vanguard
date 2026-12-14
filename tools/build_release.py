#!/usr/bin/env python3
"""Build versioned local game packages. Publishing and APK signing are separate."""

import argparse
import os
import re
import shutil
import subprocess
import sys
import tarfile
import tempfile
import zipfile
from pathlib import Path

from version import ROOT, VERSION

ENGINE = os.getenv("GODOT", "godot")
TARGETS = {
    "macOS": "Tidefront.app",
    "Linux-x86_64": "Tidefront.x86_64",
    "Linux-arm64": "Tidefront.arm64",
    "Windows-x86_64": "Tidefront.exe",
    "Windows-arm64": "Tidefront.exe",
    "Web": "index.html",
    "Android": "Tidefront-unsigned.apk",
    "Workshop": None,
}
PREFIX = f"Tidefront-v{VERSION}-"
IGNORES = shutil.ignore_patterns(
    ".godot",
    ".git",
    ".github",
    "build",
    "dist",
    ".DS_Store",
    ".env*",
    "*.p12",
    "*.jks",
    "*.keystore",
    "__pycache__",
)


def run(folder, log, *args, env=None, marker=None):
    print(log.stem, flush=True)
    with log.open("wb") as out:
        result = subprocess.run(
            [ENGINE, "--headless", "--path", str(folder), *args],
            stdout=out,
            stderr=subprocess.STDOUT,
            env=env,
            cwd=folder,
            check=False,
        )
    text = re.sub(r"\x1b\[[0-9;]*m", "", log.read_text("utf-8", errors="replace"))
    if (
        result.returncode
        or re.search(r"(?m)^(SCRIPT ERROR|ERROR:|FAIL )", text)
        or (marker and marker not in text)
    ):
        raise SystemExit(
            f"Export failed. See {log}\n" + "\n".join(text.splitlines()[-12:])
        )


def with_template(dest, logs):
    # The official prebuilt single APK template needs neither Gradle nor adb.
    # Keep all editor plug-in changes in a disposable copy of the project.
    with tempfile.TemporaryDirectory(prefix="tidefront-template-") as temp:
        copy = Path(temp) / "game"
        shutil.copytree(ROOT, copy, ignore=IGNORES)
        run(copy, logs / "android-import.log", "--import", "--quit")
        addon = copy / "addons/tideapk"
        addon.mkdir(parents=True)
        shutil.copyfile(ROOT / "tools/template.gd.txt", addon / "template.gd")
        (addon / "plugin.cfg").write_text(
            '[plugin]\nname="Tidefront Android release"\ndescription="Local template export"\n'
            'author="Tidefront"\nversion="1.0"\nscript="template.gd"\n',
            encoding="utf-8",
        )
        with (copy / "project.godot").open("a", encoding="utf-8") as f:
            f.write(
                '\n[editor_plugins]\n\nenabled=PackedStringArray("res://addons/tideapk/plugin.cfg")\n'
            )
        run(
            copy,
            logs / "Android.log",
            "--editor",
            "--quit-after",
            "2400",
            env={**os.environ, "TIDE_APK_FILE": str(dest)},
            marker="TEMPLATE OK",
        )


def verify_apk(path):
    with zipfile.ZipFile(path) as apk:
        names = set(apk.namelist())
        expected = {
            "lib/arm64-v8a/libgodot_android.so",
            "lib/x86_64/libgodot_android.so",
            "assets/project.binary",
            "assets/content/vanguard.json",
            "assets/content/archipelago.json",
        }
        expected.update(
            "assets/licenses/" + f.name for f in (ROOT / "licenses").glob("*.txt")
        )
        if not names.issuperset(expected) or apk.testzip():
            raise SystemExit("Invalid or incomplete APK")
        if any(
            n.startswith(("assets/addons/", "assets/tests/", "assets/tools/"))
            for n in names
        ):
            raise SystemExit("Unexpected developer files in APK")


def check_layout(target, folder):
    if target == "macOS":
        app = folder / "Tidefront.app"
        subprocess.run(["codesign", "--verify", "--deep", "--strict", app], check=True)
        (exe,) = (app / "Contents/MacOS").iterdir()
        subprocess.run(["lipo", exe, "-verify_arch", "x86_64", "arm64"], check=True)
        (pck,) = (app / "Contents/Resources").glob("*.pck")
    elif target == "Web":
        for name in ("index.wasm", "index.js", "index.html", "cover.png"):
            if not (folder / name).is_file():
                raise SystemExit(f"Missing {name}")
        pck = folder / "index.pck"
    elif target == "Android":
        return verify_apk(folder / TARGETS[target])
    elif target == "Workshop":
        if (
            len(list(folder.glob("*.json"))) != 2
            or len(list(folder.glob("*.csv"))) != 7
        ):
            raise SystemExit("Incomplete workshop kit")
        return
    else:
        pck = folder / "Tidefront.pck"
        if not (folder / TARGETS[target]).is_file():
            raise SystemExit("Missing executable")
    with pck.open("rb") as file:
        if file.read(4) != b"GDPC":
            raise SystemExit(f"Invalid resource pack in {target}")


def pack(target, folder, artifacts):
    name = PREFIX + ("macOS-universal" if target == "macOS" else target)
    archive = artifacts / (name + (".tar.gz" if target.startswith("Linux") else ".zip"))
    members = sorted(folder.rglob("*"))
    if any(f.is_symlink() or f.name == ".DS_Store" for f in members):
        raise SystemExit(f"Unexpected links or metadata in {target}")
    if archive.name.endswith(".tar.gz"):
        with tarfile.open(archive, "x:gz", format=tarfile.GNU_FORMAT) as tar:
            for f in members:
                entry = tar.gettarinfo(
                    str(f), arcname=name + "/" + f.relative_to(folder).as_posix()
                )
                entry.uid = entry.gid = 0
                entry.uname = entry.gname = ""
                entry.mode = 0o755 if f.is_dir() or f.name == TARGETS[target] else 0o644
                if entry.isfile():
                    with f.open("rb") as data:
                        tar.addfile(entry, data)
                else:
                    tar.addfile(entry)
    else:
        with zipfile.ZipFile(archive, "x", compression=zipfile.ZIP_DEFLATED) as z:
            for f in members:
                arc = f.relative_to(folder).as_posix()
                z.write(f, arc if target == "Web" else name + "/" + arc)
    print(archive.name, flush=True)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("targets", choices=tuple(TARGETS), nargs="+")
    parser.add_argument("--output", type=Path, default=ROOT / "build" / ("v" + VERSION))
    parser.add_argument(
        "--android-sdk",
        action="store_true",
        help="Use Godot's configured local Android SDK instead of the prebuilt-template helper",
    )
    args = parser.parse_args()
    if len(set(args.targets)) != len(args.targets):
        parser.error("Repeated target")
    if "macOS" in args.targets and sys.platform != "darwin":
        parser.error("Sign and validate the universal .app on a Mac")
    subprocess.run(
        [sys.executable, str(ROOT / "tools/version.py"), "--check"], check=True
    )
    engine_version = subprocess.check_output([ENGINE, "--version"], text=True).strip()
    if not engine_version.startswith("4.8.stable"):
        parser.error(f"Expected Godot 4.8 stable, got {engine_version}")
    output = args.output.resolve()
    if output.exists():
        parser.error("Use a new output directory to keep prior builds intact")
    if output.is_relative_to(ROOT) and not output.is_relative_to(ROOT / "build"):
        parser.error("Output must be outside the project or inside build/")
    artifacts = output / "artifacts"
    logs = output / "logs"
    artifacts.mkdir(parents=True)
    logs.mkdir()
    (output / ".gdignore").touch()
    run(ROOT, logs / "import.log", "--import", "--quit")
    run(
        ROOT,
        logs / "public.log",
        "--script",
        "tests/public_build.gd",
        "--",
        "--qa",
        marker="PUBLIC BUILD OK",
    )
    for target in args.targets:
        folder = output / target
        if target == "Workshop":
            run(
                ROOT,
                logs / "Workshop.log",
                "--script",
                "tools/export_edition.gd",
                "--",
                "--kit",
                str(folder),
                marker="VANGUARD KIT OK",
            )
        else:
            folder.mkdir()
            dest = folder / TARGETS[target]
            if target == "Android" and not args.android_sdk:
                with_template(dest, logs)
            else:
                run(
                    ROOT,
                    logs / (target + ".log"),
                    "--export-release",
                    target,
                    str(dest),
                )
            if target == "Web":
                shutil.copyfile(ROOT / "assets/coast.png", folder / "cover.png")
        check_layout(target, folder)
        if target == "Android":
            print(
                "Unsigned APK only. Sign locally before installing:", dest, flush=True
            )
            continue
        for name in ("LICENSE", "COPYRIGHT.md", "PLAY.txt", "VERSION"):
            shutil.copyfile(ROOT / name, folder / name)
        shutil.copytree(ROOT / "licenses", folder / "licenses")
        if target == "Workshop":
            shutil.copyfile(ROOT / "docs/WORKSHOP.md", folder / "WORKSHOP.md")
        pack(target, folder, artifacts)
    print("Packages:", artifacts)


if __name__ == "__main__":
    main()
