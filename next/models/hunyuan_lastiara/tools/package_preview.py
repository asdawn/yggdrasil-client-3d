"""Package the two offline Lastiara previews, then test the extracted Windows build."""
import argparse
import hashlib
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile
import zipfile

from preview import BASE, HERE, PROJECT

sys.path.insert(0, str(BASE.parents[1] / "tools"))
from pc3d_project import ROOT, stage_project, verify_asset

NAME = "Lastiara-Preview-Windows-x64"
MODES = {"showcase": "01 六动作近景.cmd", "field_preview": "02 草地试装.cmd"}
FIXTURES = ("stall fountain olive cypress smithy lion_pass wagon firebowl io guard miller keeper "
            "table healer smith board mason driver warrior scout alcove stretcher").split()
UNUSED_SURFACES = ("aerial_beach_01_", "aerial_grass_rock_", "cobblestone_floor_03_",
                   "forest_ground_04_", "rocky_terrain_03_", "snow_02_")
GUIDE = """遗迹传说 · 拉丝媞雅拉
请完整解压到可写目录，再双击任一入口。无需安装 Python、引擎或启动游戏服务器。

01 六动作近景
用左侧按钮或数字键 1 至 6 切换待机、步行、奔跑、挥剑、受击、倒地。
按住角色附近拖动或按 A / D 旋转，滚轮缩放。H 切换全身与头肩，W 卸剑或佩剑。
空格暂停或继续。拖动底部进度条定位，方向键左右逐帧。

02 草地试装
数字键 1 至 6 换动作，M 在步行或奔跑时沿平地实走，再按一次回原地。
A / D 转向，实走时环视。滚轮缩放。W 轮换佩剑、宽剑、空手，G 切换强化效果。
Tab 显示同模型的基础装备对照。空格暂停或重播，方向键左右逐帧。

Esc 退出。两种模式均静音、离线，只在同级 profile 目录记录引擎日志与缓存。
Lastiara.glb 是独立的 1.747 米分件试装模型，沿用原角色六套动作的时长。
此预览不接入角色存档，不替换游戏模型。引擎和第三方声明见 GODOT-LICENSE.txt。
"""


def digest(path):
    result = hashlib.sha256()
    with path.open("rb") as f:
        for block in iter(lambda: f.read(1 << 20), b""):
            result.update(block)
    return result.hexdigest()


def launcher(mode):
    reference = " offline" if mode == "field_preview" else ""
    return ('@echo off\nsetlocal DisableDelayedExpansion\n'
            'set "APPDATA=%~dp0profile"\n'
            'if not exist "%APPDATA%" mkdir "%APPDATA%"\n'
            'start "" "%~dp0bin\\Godot.exe" --path "%~dp0src\\client" '
            '--audio-driver Dummy --windowed --resolution 1280x720 '
            f'--script res://{mode}.gd -- "%~dp0Lastiara.glb"{reference}\n')


def stage(folder, model, engine):
    (folder / "bin").mkdir(parents=True)
    project = folder / "src/client"
    stage_project(project)
    # The existing meadow harness hides and disables the game scene at startup.
    # Keep just the resources it loads, without game launchers or server binaries.
    files = ["art/entrance/mycenae.png", "art/ui/hud_bar.png", "art/ui/orb_hp.png",
             "art/ui/orb_mp.png", "art/ui/slot.png", "art/icon/potion_hp.png",
             "art/icon/potion_mp.png", "art/icon/book.png", "doc/art/boards/myth.png",
             "art/pose/hero_idle_s.png", "art/pose_hd/warrior_m_idle_s.png",
             "art/pose_hd/mage_f_idle_s.png", "art/pose_hd/archer_f_idle_s.png"]
    files.extend(f"models/field/{key}.glb" for key in FIXTURES)
    files.extend(f"art/entrance/vocations_{i}.png" for i in (1, 23, 45))
    # The dormant shell preloads interface cues even with playback off.
    cues = ("step hit silk echo loot slash hurt_hero hurt_warrior_m hurt_mage_f hurt_archer_f hurt_beast "
            "pick_armor pick_book pick_boot pick_bow pick_coin pick_life pick_mana pick_pouch pick_ring "
            "pick_rune pick_staff pick_sword").split()
    files.extend(f"art/audio/{key}.wav" for key in cues)
    for rel in files:
        verify_asset(ROOT / rel)
        (folder / rel).parent.mkdir(parents=True, exist_ok=True)
        shutil.copyfile(ROOT / rel, folder / rel)
    settings = PROJECT + """
[display]
window/size/viewport_width=1280
window/size/viewport_height=720
window/stretch/mode="canvas_items"
window/stretch/aspect="keep"
"""
    (project / "project.godot").write_text(settings, encoding="utf8")
    shutil.copyfile(HERE / "preview.gd", project / "lastiara_preview.gd")
    for mode, entry in MODES.items():
        shutil.copyfile(HERE / (mode + ".gd"), project / (mode + ".gd"))
        (folder / entry).write_text(launcher(mode), encoding="ascii", newline="\r\n")
    shutil.copyfile(model, folder / "Lastiara.glb")
    shutil.copyfile(engine, folder / "bin/Godot.exe")
    (folder / "先读我.txt").write_text(GUIDE, encoding="utf-8-sig", newline="\r\n")
    notice = folder / "GODOT-LICENSE.txt"
    subprocess.run([engine, "--headless", "--path", project, "--quit-after", "10",
                    "--script", ROOT / "tools/godot_notices.gd", "--", notice], check=True,
                   env=dict(os.environ, APPDATA=str(folder.parent)), timeout=90)
    if notice.stat().st_size < 10000:
        raise ValueError("Incomplete engine credits")
    with (folder / "SHA256SUMS").open("w", encoding="utf8") as manifest:
        for path in sorted(folder.rglob("*")):
            if path.parent.name == "surfaces" and path.name.startswith(UNUSED_SURFACES):
                continue
            if path.is_file() and path.name != "SHA256SUMS":
                print(digest(path), path.relative_to(folder).as_posix(), sep="  ", file=manifest)


def verify(folder, shots):
    for row in (folder / "SHA256SUMS").read_text(encoding="utf8").splitlines():
        checksum, rel = row.split("  ", 1)
        if digest(folder / rel) != checksum:
            raise ValueError(f"Extracted file differs: {rel}")
    for mode, entry in MODES.items():
        # Use the shipped launch line. Only the disposable test copy adds
        # a frame limit, hidden window, log and capture destination.
        src = (folder / entry).read_text(encoding="ascii")
        if src != launcher(mode):
            raise ValueError(f"Launcher differs: {entry}")
        check = src.replace('start "" ', 'start "" /wait ').replace(
            " --script ", ' --fixed-fps 60 --disable-vsync --position -2400,0'
            ' --quit-after 360 --log-file "%~dp0check.log" --script ')
        check = check.rstrip() + ' "%~dp0captures\\' + mode + '"\n'
        trial = folder / "test.cmd"
        trial.write_text(check, encoding="ascii", newline="\r\n")
        run = subprocess.run(["cmd.exe", "/d", "/c", trial.name], cwd=folder,
                             creationflags=subprocess.CREATE_NO_WINDOW, timeout=420)
        log = (folder / "check.log").read_text(encoding="utf8", errors="replace")
        print(log, flush=True)
        (shots / f"{mode}.log").write_text(log, encoding="utf8")
        marker = "STUDIO PASS" if mode == "showcase" else "PREVIEW PASS"
        if run.returncode or marker not in log or "ERROR:" in log:
            raise RuntimeError(f"Preview failed: {entry}")
        shutil.copytree(folder / "captures" / mode, shots / mode)


def package(model, engine, archive, shots):
    if sys.platform != "win32" or archive.suffix.lower() != ".zip":
        raise ValueError("Use a Windows host and a .zip output")
    for path in (archive, shots):
        if path.exists() or path.is_relative_to(ROOT.parent):
            raise ValueError(f"Choose a new path outside the repository: {path}")
    archive.parent.mkdir(parents=True, exist_ok=True)
    shots.mkdir(parents=True)
    with tempfile.TemporaryDirectory(prefix="lastiara-", dir=archive.parent) as work:
        source = Path(work) / NAME
        stage(source, model, engine)
        bundle = Path(work) / "preview.zip"
        with zipfile.ZipFile(bundle, "w", zipfile.ZIP_DEFLATED, compresslevel=2) as z:
            manifest = source / "SHA256SUMS"
            z.write(manifest, manifest.relative_to(source.parent))
            for row in manifest.read_text(encoding="utf8").splitlines():
                path = source / row.split("  ", 1)[1]
                z.write(path, path.relative_to(source.parent))
        restored = Path(work) / "解压 核验"
        with zipfile.ZipFile(bundle) as z:
            z.extractall(restored)
        verify(restored / NAME, shots)
        bundle.rename(archive)
    print("PACKAGE PASS", archive, archive.stat().st_size, digest(archive))


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for name in ("model", "godot", "out", "shots"):
        parser.add_argument("--" + name, type=Path, required=True)
    args = parser.parse_args()
    package(args.model.resolve(strict=True), args.godot.resolve(strict=True),
            args.out.resolve(), args.shots.resolve())
