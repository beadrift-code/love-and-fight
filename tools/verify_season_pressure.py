"""Rehearse first-season spending in fresh, isolated Godot saves.

python3 tools/verify_season_pressure.py --series 0 1 2 --out /tmp/first-season
Use --profiles builder to measure warehouse investment, carry to skip unloading
excess supplies, or --no-timeouts to keep only deaths caused by encounters.
"""
import argparse
import csv
import json
import os
from pathlib import Path
import subprocess
import tempfile

from verify_core_loop import ENGINE_ERROR, PROJECT, godot_binary, run

# Signed cash flows. The value of missing goods must never be debited again.
CASH = ("goods", "auction", "counter", "bounty", "invest", "repair", "restock", "entry", "exit", "paid",
        "clock", "restoration", "assess", "rebate")


def summary(report, *, bill_day=30, opening=1597, flows=CASH):
    """Reconcile the full journal, then measure cash when the bill is paid."""
    start = 2 if bill_day == 30 else bill_day - 29
    index = bill_day - start
    days = report["days"]
    cash = opening
    for expected, row in enumerate(days, start):
        if row["day"] != expected or row["open"] != cash:
            raise ValueError(f"Day {expected} did not follow the previous receipt")
        cash += sum(row.get(k, 0) for k in flows)
        if row["close"] != cash or cash < 0:
            raise ValueError(f"Day {expected} cash mismatch")
    if len(days) <= index or cash != report["cash"] or report["debt"] != days[-1]["debt"]:
        raise ValueError("Incomplete season or final wallet mismatch")
    nights, departure = days[:index], days[index]
    if any(d["paid"] or d["debt"] for d in nights) or sum(d["credited"] for d in nights) != departure["credit"]:
        raise ValueError("Premature collection or duplicate freight credit")
    # Bill-day sales, repairs, restock and fare come first. The following night's
    # return, fare and bounty belong to the next season even in a grace run.
    net = {k: sum(d.get(k, 0) for d in nights) for k in flows if k != "paid"}
    for k in net:
        if k not in ("exit", "bounty"):
            net[k] += departure.get(k, 0)
    bill = departure["tax"]
    available = days[0]["open"] + sum(net.values())
    balance = available - bill
    if (departure["target"] != bill or departure["reserve"] + departure["entry"] != available
            or balance != departure["balance"] or -departure["paid"] != min(available, bill)
            or departure["debt"] != max(0, -balance)):
        raise ValueError("Seasonal cash, payment and shortfall do not reconcile")
    for prev, row in zip(days[index:], days[index + 1:]):
        if row["debt"] != prev["debt"] + row["paid"]:
            raise ValueError(f"Day {row['day']} grace payment mismatch")
    cleared = next((d["day"] for d in days[index:] if not d["debt"]), 0)
    return {
        "profile": report["player"], "series": report["series"], "opening": days[0]["open"],
        **net, "net_before_tax": available - days[0]["open"], "freight_credit": departure["credit"],
        "tax": bill, "balance": balance, "pre_fare_balance": departure["reserve"] - bill,
        "tax_cleared_day": cleared, "final_debt": int(report["debt"]), "foreclosed": report["foreclosed"],
        "failures": sum(not d["ok"] for d in nights), "timeouts": sum(d["timeout"] for d in nights),
        "lost_value": sum(d["lost"] for d in nights), "kills": sum(d["kills"] for d in nights),
        "hits": sum(d["hits"] for d in nights), "wear": round(sum(d["wear"] for d in nights), 2),
        "ammo": sum(count for d in nights for k, count in d["used"].items() if k.startswith("ammo_")),
        "medicine": sum(d["used"].get(k, 0) for d in nights for k in ("pot_heal", "med_bandage", "med_splint")),
        "unloaded": sum(d.get("unloaded", 0) for d in days[:index + 1]), "checks": report["checks"],
    }


def run_season(engine, profile, series, no_timeouts=False):
    with tempfile.TemporaryDirectory(prefix="laf-season-") as home:
        return run_first_in(engine, profile, series, no_timeouts, home)


def run_first_in(engine, profile, series, no_timeouts, home):
    """Leave the first-season handoff in a caller-owned temporary directory."""
    env = dict(os.environ, CFFIXED_USER_HOME=home, XDG_DATA_HOME=home,
               LAF_CAMPAIGN_DIR=home, LAF_CAMPAIGN_PROFILE=profile, LAF_SEASON_SERIES=str(series),
               LAF_SEASON_SAFE=str(int(no_timeouts)), LAF_SEASON_LIMIT="35", LAF_REVIEW_DIR="")
    for name, limit, markers in [
        ("first_day_flow", 2400, ("STORY HANDOFF", "FIRST DAY: 0 failures")),
        ("season_pressure", 65000, (f"SEASON PASS {profile} {series} ",)),
    ]:
        proc = subprocess.run(
            [engine, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
             "--quit-after", str(limit), f"res://tests/{name}.tscn"],
            env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=480,
        )
        if proc.returncode or ENGINE_ERROR.search(proc.stdout) or not all(s in proc.stdout for s in markers):
            raise SystemExit(f"{profile}/{series}/{name} failed\n{proc.stdout}")
    result = json.loads((Path(home) / "season.json").read_text(encoding="utf-8"))
    if result["player"] != profile or result["series"] != series:
        raise ValueError("Unexpected season profile")
    return result


def export(out, reports):
    """Export financial receipts only, never save files."""
    rows = []
    for name, report in reports.items():
        rows.append({"run": name, **summary(report)})
        (out / f"{name}.json").write_text(json.dumps(report, indent=2, ensure_ascii=False) + "\n", encoding="utf-8")
    with (out / "summary.csv").open("w", newline="", encoding="utf-8-sig") as stream:
        writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profiles", nargs="+", default=["regular", "expert"],
                        choices=["regular", "expert", "builder", "carry", "small"])
    parser.add_argument("--series", nargs="+", type=int, default=[0])
    parser.add_argument("--no-timeouts", action="store_true")
    parser.add_argument("--out", type=Path, help="New or empty output directory")
    args = parser.parse_args()
    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)
        if any(args.out.iterdir()):
            parser.error("--out must be empty")
    binary = godot_binary()
    if not (PROJECT / ".godot/imported").is_dir():
        run(binary, "首次资源导入通过", ["--editor", "--import"], [], first_import=True)
    reports = {}
    for series in args.series:
        for profile in args.profiles:
            name = f"{profile}-{series}" + ("-no-timeouts" if args.no_timeouts else "")
            result = run_season(binary, profile, series, args.no_timeouts)
            reports[name] = result
            print(name, json.dumps(summary(result)), flush=True)
    if args.out:
        export(args.out, reports)
