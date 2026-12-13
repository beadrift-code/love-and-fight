"""Run two tax seasons in one new save, restarting Godot at transaction boundaries."""
import json
import os
from pathlib import Path
import subprocess
import tempfile

from verify_core_loop import ENGINE_ERROR, PROJECT, godot_binary, run


def run_profile(profile):
    engine = godot_binary()
    with tempfile.TemporaryDirectory(prefix="laf-campaign-") as run_dir:
        env = dict(os.environ, LAF_CAMPAIGN_DIR=run_dir, LAF_CAMPAIGN_PROFILE=profile)
        if profile == "story":
            first = subprocess.run(
                [engine, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
                 "--quit-after", "1800", "res://tests/first_day_flow.tscn"], env=env, text=True,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=240,
            )
            print(first.stdout, end="", flush=True)
            if first.returncode or ENGINE_ERROR.search(first.stdout) or "STORY HANDOFF" not in first.stdout:
                raise SystemExit("首日剧情衔接失败")
        stages = ["gate", "abandon", "foreclosed"] if profile == "light" else ["auction", "gate", "abandon", "receipt", "complete", "verified"]
        for stage in stages:
            result = subprocess.run(
                [engine, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
                 "res://tests/long_campaign.tscn"], env=env, text=True,
                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=480,
            )
            print(result.stdout, end="", flush=True)
            if result.returncode or ENGINE_ERROR.search(result.stdout) or f"CAMPAIGN STOP {stage}" not in result.stdout:
                raise SystemExit(f"两税季长档回归失败（{profile}/{stage}）")
        journal = json.loads((Path(run_dir) / "journal.json").read_text())
        print("LONG CAMPAIGN PASS", profile, json.dumps(journal["stats"], ensure_ascii=False, sort_keys=True))


if __name__ == "__main__":
    if not (PROJECT / ".godot/imported").is_dir():
        run(godot_binary(), "首次资源导入通过", ["--editor", "--import"], [], first_import=True)
    for profile in ["story","cash","grace","credit","light"]:
        run_profile(profile)
