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


def cold_import_diagnostics(output):
    # Godot opens the global theme before importing its fonts and textures.
    startup, marker, importing = output.partition("first_scan_filesystem")
    if not marker or "Error loading custom project theme" not in startup:
        return output
    theme = "res://assets/ui_theme.tres"
    pending = [theme]
    resources = set()
    while pending:
        uri = pending.pop()
        if uri in resources:
            continue
        resources.add(uri)
        path = PROJECT / uri.removeprefix("res://")
        if not path.is_file():
            return output
        if path.suffix == ".tres":
            pending.extend(re.findall(r'path="(res://[^"]+)"', path.read_text()))
        else:
            metadata = Path(str(path) + ".import")
            if metadata.exists():
                resources.update(re.findall(r'"(res://\.godot/imported/[^"]+)"', metadata.read_text()))
    for line in startup.splitlines():
        if not ENGINE_ERROR.search(line):
            continue
        paths = re.findall(r"res://[^' :]+", line)
        if not line.startswith("ERROR:") or not paths or any(uri.rstrip(".") not in resources for uri in paths):
            return output
    return importing


def run(engine, title, arguments, expected, *, first_import=False):
    result = subprocess.run(
        [engine, "--headless", "--path", str(PROJECT), *arguments],
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=360,
    )
    output = result.stdout
    checked_output = cold_import_diagnostics(output) if first_import else output
    if result.returncode or ENGINE_ERROR.search(checked_output) or any(re.search(pattern, output) is None for pattern in expected):
        sys.stderr.write(output)
        raise SystemExit(f"{title}失败")
    print(title, flush=True)
    for line in output.splitlines():
        if any(re.search(pattern, line) for pattern in expected):
            print(line, flush=True)


if __name__ == "__main__":
    engine = godot_binary()
    if not (PROJECT / ".godot/imported").is_dir():
        run(engine, "首次资源导入通过", ["--editor", "--import"], [], first_import=True)
    run(engine, "项目导入通过", ["--editor", "--import"], [])
    run(engine, "首日引导与管家交互通过", ["--fixed-fps", "60", "--quit-after", "1800", "res://tests/first_day_flow.tscn"],
        [r"FIRST DAY: 0 failures"])
    run(engine, "音效资源与混音回归通过", ["--quit-after", "600", "res://tests/audio_rehearsal.tscn"],
        [r"AUDIO REHEARSAL: 0 failures"])
    run(engine, "界面焦点、按压与取消回归通过", ["--quit-after", "600", "res://tests/ui_controls_rehearsal.tscn"],
        [r"UI CONTROLS: 0 failures"])
    run(engine, "主菜单、暂停与设置交互通过", ["--fixed-fps", "30", "--quit-after", "600", "res://tests/system_menu_rehearsal.tscn"],
        [r"SYSTEM MENU: 0 failures"])
    run(engine, "装备、商店、工坊与搜箱交互通过", ["--quit-after", "1200", "res://tests/field_ui_rehearsal.tscn"],
        [r"FIELD UI: 0 failures"])
    run(engine, "头灯朝向与柜台整幅人像通过", ["--fixed-fps", "60", "--quit-after", "1500", "res://tests/headlamp_patron_flow.tscn"],
        [r"HEADLAMP PATRON FLOW .* 0 failures"])
    run(engine, "拍卖定价、盲收与鉴定反馈通过", ["--quit-after", "2600", "res://tests/counter_ui_rehearsal.tscn"],
        [r"COUNTER UI: 0 failures"])
    run(engine, "坏档保护、结算重试与审核问题回归通过", ["--fixed-fps", "60", "--quit-after", "1400", "res://tests/audit_regression.tscn"],
        [r"AUDIT REGRESSION .* 0 failures"])
    run(engine, "庄园门头、矿井搜刮和税季查封通过", ["--fixed-fps", "60", "--quit-after", "2400", "res://tests/estate_mine_tax_flow.tscn"],
        [r"ESTATE MINE TAX FLOW .* 0 failures"])
    run(engine, "完整玩法回归通过", ["--quit-after", "2400", "res://tests/smoke_test.tscn"],
        [r"450 distinct finds .* 0 missing routes", r"\d+ passed, 0 failed"])
    run(engine, "招式、灯光与商人委托回归通过", ["--fixed-fps", "60", "--quit-after", "1000", "res://tests/combat_contract_flow.tscn"],
        [r"COMBAT CONTRACT FLOW .* 0 failures"])
    run(engine, "三件护甲、持握、步幅、配件与按住 Ctrl 交互通过", ["--fixed-fps", "60", "--quit-after", "1000", "res://tests/trade_loadout_flow.tscn"],
        [r"TRADE LOADOUT .* 0 failures"])
    run(engine, "跨场景实战、撤离与读档通过", ["--fixed-fps", "60", "--quit-after", "2400", "res://tests/expedition_flow.tscn"],
        [r"EXPEDITION RESULT .* kills [1-9]\d* .* blocks [1-9]\d* .* corpse \w+", r"EXPEDITION SCENE FLOW .* 0 failures"])
    run(engine, "四首领关卡、战斗与连续矿局通过", ["--fixed-fps", "60", "--quit-after", "6800", "res://tests/boss_arena_flow.tscn"],
        [r"BOSS ARENA FLOW .* 0 failures"])
    run(engine, "整备、矿图与收获反馈通过", ["--fixed-fps", "30", "--quit-after", "1300", "res://tests/expedition_ui_rehearsal.tscn"],
        [r"EXPEDITION SCENE FLOW .* 0 failures"])
    run(engine, "三箱装包复测通过", ["--quit-after", "2400", "--script", "res://tests/packing_benchmark.gd"],
        [r'"locked_vault".*每格估值＋安全箱和胸挂'])
    run(engine, "Estate business regression passed", ["--fixed-fps", "60", "--quit-after", "7500", "res://tests/auction_rehearsal.tscn"],
        [r"ESTATE BUSINESS: 0 failures"])
    run(engine, "领主宅室内回归通过", ["--fixed-fps", "60", "--quit-after", "500", "res://tests/manor_interior_test.tscn"],
        [r"MANOR INTERIOR: 0 failures"])
    run(engine, "Inspection art catalogue passed", ["--quit-after", "1200", "res://tests/inspection_gallery_rehearsal.tscn"],
        [r"INSPECTION ART: 450 catalogue textures loaded, hashes match, cache bounded"])
