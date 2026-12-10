"""Run the Godot core-loop regressions, including engine errors outside test assertions."""

import os
from pathlib import Path
import re
import shutil
import subprocess
import sys


PROJECT = Path(__file__).resolve().parents[1]
ENGINE_ERROR = re.compile(r"^\s*(SCRIPT ERROR:|ERROR:|.*ObjectDB instances were leaked at exit)", re.MULTILINE)


def godot_binary():
    candidates = (
        os.environ.get("GODOT_BIN"),
        shutil.which("godot"),
        shutil.which("godot4"),
        Path.home() / "Applications/Godot.app/Contents/MacOS/Godot",
        Path("/Applications/Godot.app/Contents/MacOS/Godot"),
    )
    for path in candidates:
        if path and os.access(path, os.X_OK):
            return str(path)
    raise SystemExit("请用 GODOT_BIN 指定项目使用的 Godot 可执行文件。")


def run(engine, title, arguments, expected):
    result = subprocess.run(
        [engine, "--headless", "--path", str(PROJECT), *arguments],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=360,
    )
    output = result.stdout
    if result.returncode or ENGINE_ERROR.search(output) or any(re.search(pattern, output) is None for pattern in expected):
        sys.stderr.write(output)
        raise SystemExit(f"{title}失败")
    print(title, flush=True)
    for line in output.splitlines():
        if any(re.search(pattern, line) for pattern in expected):
            print(line, flush=True)


if __name__ == "__main__":
    engine = godot_binary()
    run(engine, "项目导入通过", ["--editor", "--import"], [])
    run(engine, "音效资源与混音回归通过", ["--quit-after", "600", "res://tests/audio_rehearsal.tscn"],
        [r"AUDIO REHEARSAL: 0 failures"])
    run(engine, "界面焦点、按压与取消回归通过", ["--quit-after", "600", "res://tests/ui_controls_rehearsal.tscn"],
        [r"UI CONTROLS: 0 failures"])
    run(engine, "完整玩法回归通过", ["--quit-after", "2400", "res://tests/smoke_test.tscn"],
        [r"450 distinct finds .* 0 missing routes", r"\d+ passed, 0 failed"])
    run(engine, "跨场景实战、撤离与读档通过", ["--fixed-fps", "60", "--quit-after", "2400", "res://tests/expedition_flow.tscn"],
        [r"EXPEDITION RESULT .* kills [1-9]\d* .* blocks [1-9]\d* .* corpse \w+", r"EXPEDITION SCENE FLOW .* 0 failures"])
    run(engine, "三箱装包复测通过", ["--quit-after", "2400", "--script", "res://tests/packing_benchmark.gd"],
        [r'"locked_vault".*每格估值＋安全箱和胸挂'])
    run(engine, "Estate business regression passed", ["--fixed-fps", "60", "--quit-after", "5000", "res://tests/auction_rehearsal.tscn"],
        [r"ESTATE BUSINESS: 0 failures"])
    run(engine, "领主宅室内回归通过", ["--fixed-fps", "60", "--quit-after", "500", "res://tests/manor_interior_test.tscn"],
        [r"MANOR INTERIOR: 0 failures"])
    run(engine, "Inspection art catalogue passed", ["--quit-after", "1200", "res://tests/inspection_gallery_rehearsal.tscn"],
        [r"INSPECTION ART: 450 catalogue textures loaded, hashes match, cache bounded"])
