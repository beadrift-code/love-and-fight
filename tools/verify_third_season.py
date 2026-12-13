"""Run paired day-61 saves through the third bill. No live user data is opened.

python3 tools/verify_third_season.py --source /tmp/season2 --out /tmp/season3
Inputs: regular-0-terrace-save.json etc from verify_second_season --save-handoffs,
or explicit regular0.json ... expert2.json as in the archived day-61 folder.
An archived expert entry-0.json (day 57, after morning sales) also works.
"""
import argparse
import csv
import hashlib
import json
import os
from pathlib import Path
import shutil
import subprocess

from verify_core_loop import ENGINE_ERROR, PROJECT, godot_binary
from verify_season_pressure import summary
from verify_second_season import FLOWS, progressive_tax, verify_accounts

PRICES = {"museum": 1200, "supper": 350, "furn_lark_cage": 600,
          "furn_glacier_tree": 800, "furn_glass_keep": 1000}
LINES = {"museum": "私人博物馆", "supper": "庄园宴会"}
FURNITURE = "稀有家具"


def load(path):
    return path.read_text(encoding="utf-8")


def run_game(engine, directory, source, role, series, plan, scene, *, fourth=False):
    directory.mkdir()
    shutil.copy2(source, directory / "campaign.json")
    env = dict(os.environ, CFFIXED_USER_HOME=str(directory), XDG_DATA_HOME=str(directory),
               LAF_CAMPAIGN_DIR=str(directory), LAF_CAMPAIGN_PROFILE=role, LAF_SEASON_SERIES=str(series),
               LAF_THIRD_PLAN=plan, LAF_CONTINUE_FOURTH=str(int(fourth)), LAF_SEASON_SAFE="1", LAF_SEASON_LIMIT="0", LAF_REVIEW_DIR="",
               LAF_MARKET_ROUTE="clock", LAF_COUNTER_SERIES=str(1 + series))
    result = subprocess.run(
        [engine, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
         "--quit-after", "86000", f"res://tests/{scene}.tscn"], env=env,
        stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True, timeout=720)
    (directory / "engine.log").write_text(result.stdout, encoding="utf-8")
    if result.returncode or ENGINE_ERROR.search(result.stdout) or f"SEASON PASS {role} {series} " not in result.stdout:
        raise RuntimeError(f"{directory} failed. See engine.log")
    return directory / "campaign.json"


def audit(source, directory, plan, *, legacy=False):
    start = json.loads(load(source))
    report = json.loads(load(directory / "third.json"))
    end = json.loads(load(directory / "campaign.json"))
    output = load(directory / "engine.log")
    if ENGINE_ERROR.search(output) or "SEASON PASS" not in output:
        raise ValueError("Engine error in " + str(directory))
    if (start["day"] != 61 or start["business"]["closed_season"] != 60 or start["business"].get("arrears")
            or report["patron_seed"] != start["patron_seed"] or report["market"] != "clock"
            or end["day"] != report["next_day"] or end["gold"] != report["cash"]):
        raise ValueError("Incorrect handoff or closing balance")
    row = summary(report, bill_day=90, opening=start["gold"], flows=FLOWS + ("salon",))
    days = report["days"]
    prior = start["business"]["last_accounts"]
    opening = start["business"].get("accounts", {})
    final = end["business"]["last_accounts"]
    due = days[29]
    if due["accounts"] != final or end["business"]["closed_season"] != 90:
        raise ValueError("Ledger moved during the closing")
    row["taxable"] = due["taxable"]
    verify_accounts(opening, final, report, row)
    net = sum(prior.get(k, 0) for k in ("商人回收", "访客求购", "拍卖净收", "已售货成本"))
    income = int(max(0, net) + prior.get("委托赏金", 0))
    cap = 0 if legacy else max(0, min(4000, (11000 - income) * 2 // 3))
    credit = 0
    last_meal = 0
    bills = dict.fromkeys([*LINES.values(), FURNITURE], 0)
    seen = set()
    for d in days[:30]:
        units = min(2, len(set(d["goods_ids"]))) if d["ok"] and d["day"] < 90 else 0
        stamp = min(cap - credit, units * 80)
        if d["credit"] != credit or d["credited"] != stamp:
            raise ValueError(f"Bad freight receipt on day {d['day']}")
        credit += stamp
        if not d.get("salon"):
            continue
        key = d["project"]
        if plan != "host" or -d["salon"] != PRICES[key] or d["retained"] < d["held"]:
            raise ValueError("Unsolicited order or short reserve")
        bills[LINES.get(key, FURNITURE)] += d["salon"]
        if key == "supper":
            if d["day"] - last_meal < 7:
                raise ValueError("Two feasts in one week")
            last_meal = d["day"]
        elif key in seen:
            raise ValueError("Duplicate commission")
        else:
            seen.add(key)
    book = end["business"].get("salon", {})
    if set(book.get("works", {})) != seen or book.get("count", 0) * 350 != -bills["庄园宴会"]:
        raise ValueError("Unpersisted work or attendance")
    for name, signed in bills.items():
        if final.get(name, 0) - opening.get(name, 0) != signed:
            raise ValueError("Ledger mismatch for " + name)
    if (row["tax"] != 6000 + progressive_tax(row["taxable"]) - credit or
            row["salon"] != sum(bills.values()) or end["business"].get("freight_credit", 0)):
        raise ValueError("Third tax, commission charges or rollover mismatch")
    return dict(run=directory.name, **row, previous_income=income, cap=cap,
                sales=sum(d["lots"] - d["unsold"] for d in days[:30]),
                feasts=int(book.get("count", 0)), museum=int("museum" in seen),
                furniture=len(seen - {"museum"}), handoff=hashlib.sha256(source.read_bytes()).hexdigest())


def write_rows(path, rows):
    with path.open("w", encoding="utf-8-sig", newline="") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--profiles", nargs="+", choices=["regular", "expert"], default=["regular", "expert"])
    parser.add_argument("--series", type=int, nargs="+", default=[0, 1, 2])
    args = parser.parse_args()
    out = args.out.resolve()
    out.mkdir(exist_ok=True, parents=True)
    if any(out.iterdir()):
        parser.error("--out must be empty")
    engine = godot_binary()
    rows = []
    for i in args.series:
        for role in args.profiles:
            name = role + str(i)
            options = [args.source / f"{name}.json", args.source / f"{role}-{i}-terrace-save.json"]
            if role == "expert":
                options.append(args.source / f"entry-{i}.json")
            source = next((p for p in options if p.is_file()), None)
            if not source:
                parser.error("Missing checkpoint for " + name)
            if json.loads(load(source))["day"] == 57:
                source = run_game(engine, out / (name + "-resume"), source, role, i, "keep", "resume_terrace")
            for plan in ("keep", "host"):
                directory = out / f"{name}-{plan}"
                run_game(engine, directory, source, role, i, plan, "third_season")
                rows.append(audit(source, directory, plan))
                print(directory.name, rows[-1]["balance"], rows[-1]["tax_cleared_day"], flush=True)
                write_rows(out / "summary.csv", rows)


if __name__ == "__main__":
    main()
