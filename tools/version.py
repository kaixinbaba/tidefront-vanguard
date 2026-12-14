#!/usr/bin/env python3
"""Regenerate project and export version metadata with a single release number."""

import argparse
import re
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
VERSION = (ROOT / "VERSION").read_text().strip()
if not re.fullmatch(r"(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)", VERSION):
    raise ValueError("Expected MAJOR.MINOR.PATCH without a v prefix")
major, minor, patch = map(int, VERSION.split("."))
if not (1 <= major <= 2000 and minor < 1000 and patch < 1000):
    raise ValueError("Version numbers must fit Android's increasing version code")
CODE = (major * 1000 + minor) * 1000 + patch
ICON = "res://assets/vanguard/flag/1.png"
COMMON = """runnable=true
advanced_options=true
dedicated_server=false
custom_features="roster_preview"
export_filter="all_resources"
include_filter="content/*.json,licenses/*.txt"
exclude_filter="tests/*,tools/*,addons/tideapk/*,docs/*,examples/*,web/*,build/*,dist/*,README.md,LICENSE,CHANGELOG.md,VERSION"
encryption_include_filters=""
encryption_exclude_filters=""
encrypt_pck=false
encrypt_directory=false
script_export_mode=2"""
MAC = f"""export/distribution_type=1
binary_format/architecture="universal"
application/icon="{ICON}"
application/icon_interpolation=0
application/bundle_identifier="io.kaixinbaba.tidefront.roster"
application/signature=""
application/app_category="public.app-category.strategy-games"
application/short_version="{VERSION}"
application/version="{VERSION}"
application/copyright="Tidefront Tactics contributors"
application/min_macos_version_x86_64="10.13"
application/min_macos_version_arm64="11.0"
display/high_res=true
codesign/codesign=1
codesign/identity="-"
codesign/entitlements/app_sandbox/enabled=false
notarization/notarization=0
privacy/microphone_usage_description=""
privacy/camera_usage_description=""
privacy/tracking_enabled=false"""
WEB = """variant/extensions_support=false
variant/thread_support=false
vram_texture_compression/for_desktop=true
vram_texture_compression/for_mobile=true
html/export_icon=true
html/custom_html_shell="res://web/shell.html"
html/head_include=""
html/canvas_resize_policy=0
html/focus_canvas_on_start=true
html/experimental_virtual_keyboard=true
progressive_web_app/enabled=false
progressive_web_app/ensure_cross_origin_isolation_headers=false"""
ANDROID = f"""gradle_build/use_gradle_build=false
architectures/armeabi-v7a=false
architectures/arm64-v8a=true
architectures/x86=false
architectures/x86_64=true
version/code={CODE}
version/name="{VERSION}"
package/unique_name="io.kaixinbaba.tidefront.vanguard"
package/name="群岛战棋"
package/signed=false
package/app_category=0
package/retain_data_on_uninstall=false
package/exclude_from_recents=false
launcher_icons/main_192x192="{ICON}"
graphics/opengl_debug=false
screen/immersive_mode=true
screen/support_small=true
screen/support_normal=true
screen/support_large=true
screen/support_xlarge=true
user_data_backup/allow=false
permissions/internet=false
permissions/read_external_storage=false
permissions/write_external_storage=false
permissions/record_audio=false
permissions/camera=false"""


def presets():
    platforms = [("macOS", "macOS", "macOS/Tidefront.app", MAC)]
    for os_name, arch in [
        ("Windows", "x86_64"),
        ("Linux", "x86_64"),
        ("Linux", "arm64"),
        ("Windows", "arm64"),
    ]:
        ident = f"{os_name}-{arch}"
        is_win = os_name == "Windows"
        suffix = ".exe" if is_win else "." + arch
        options = (
            f'binary_format/architecture="{arch}"\n'
            "binary_format/embed_pck=false\n"
            "debug/export_console_wrapper=0"
        )
        if is_win:
            options += (
                "\napplication/modify_resources=false\ncodesign/enable=false"
                "\napplication/export_angle=2\napplication/export_d3d12=2"
            )
        platforms.append(
            (
                ident,
                "Windows Desktop" if is_win else "Linux",
                f"{ident}/Tidefront{suffix}",
                options,
            )
        )
    platforms.extend(
        [
            ("Web", "Web", "Web/index.html", WEB),
            ("Android", "Android", "Android/Tidefront.apk", ANDROID),
        ]
    )
    sections = []
    for index, (name, platform, path, options) in enumerate(platforms):
        sections.append(
            f'[preset.{index}]\nname="{name}"\nplatform="{platform}"\n{COMMON}\n'
            f'export_path="build/{path}"\n\n[preset.{index}.options]\n{options}\n'
        )
    return "\n".join(sections)


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--check", action="store_true")
    args = parser.parse_args()
    project = ROOT / "project.godot"
    text, count = re.subn(
        r'^config/version="[^"]*"$',
        f'config/version="{VERSION}"',
        project.read_text(encoding="utf-8"),
        flags=re.MULTILINE,
    )
    if count != 1:
        raise ValueError("Missing or repeated application version")
    files = [(ROOT / "export_presets.cfg", presets()), (project, text)]
    for path, contents in files:
        if args.check:
            if not path.exists() or path.read_text(encoding="utf-8") != contents:
                raise SystemExit(f"Out of sync: {path.name}")
        else:
            path.write_text(contents, encoding="utf-8")
    print(f"Tidefront {VERSION} (Android {CODE})")


if __name__ == "__main__":
    main()
