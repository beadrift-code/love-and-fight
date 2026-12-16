"""Replay the twelve paid day-91 handoffs with no freight relief.

python3 tools/verify_fourth_season.py --source /tmp/day91 --out /tmp/fourth --workers 3
Use --audit-only to recheck the receipts and closing saves of a finished run.
"""
import argparse
from concurrent.futures import ThreadPoolExecutor
import hashlib
import json
from pathlib import Path

from verify_third_season import (
    ENGINE_ERROR, FLOWS, FURNITURE, LINES, PRICES, godot_binary, load,
    progressive_tax, run_game, summary, verify_accounts, write_rows,
)


def audit(source, directory, plan, *, legacy=False):
    start = json.loads(load(source))
    end = json.loads(load(directory / "campaign.json"))
    report = json.loads(load(directory / "fourth.json"))
    log = load(directory / "engine.log")
    opening, closing = start["business"], end["business"]
    if (ENGINE_ERROR.search(log) or "SEASON PASS" not in log or start["day"] != 91
            or opening["closed_season"] != 90 or opening.get("arrears")
            or report["market"] != "clock" or report["patron_seed"] != start["patron_seed"]
            or source.stem != f"{report['player']}{report['series']}-{plan}"
            or end["day"] != report["next_day"] or end["gold"] != report["cash"]
            or closing["closed_season"] != 120 or closing.get("arrears", 0) != report["debt"]):
        raise ValueError(f"{directory}: bad handoff, engine log or closing save")
    row = summary(report, bill_day=120, opening=start["gold"], flows=FLOWS + ("salon",))
    days = report["days"]
    due = days[29]
    row["taxable"] = due["taxable"]
    ledger = closing["last_accounts"]
    if ledger != due["accounts"]:
        raise ValueError("Day 120 ledger differs from save")
    verify_accounts(opening.get("accounts", {}), ledger, report, row)
    # Repaying the last arrears before departing ends _day_loop before _sortie.
    # Require every expedition to report both fields, even during grace.
    for d in days:
        paid_before_departure = (d is days[-1] and d["day"] > 120 and d["paid"] < 0
                                 and not d["debt"] and "ok" not in d and "reserve" not in d)
        if not paid_before_departure and not {"credited", "credit"} <= d.keys():
            raise ValueError(f"Day {d['day']} missing expedition credit fields")
    if any(d.get("credited", 0) or d.get("credit", 0) for d in days) or closing.get("freight_credit", 0):
        raise ValueError("Freight credit carried over")
    profit = max(0, int(row["taxable"]))
    # Include the fractional progressive tax before rounding the combined amount.
    if legacy:
        bill = 8500 + progressive_tax(profit)
    else:
        scaled = 15 * profit + 7 * max(0, profit - 5000) + 6 * max(0, profit - 15000)
        bill = 1700 + (scaled + 12 * max(0, profit - 4000)) // 100
    if row["tax"] != bill:
        raise ValueError(f"Expected {bill}, received {row['tax']}")

    before, after = opening.get("salon", {}), closing.get("salon", {})
    works = dict(before.get("works", {}))
    last, meals = before.get("banquet_day", 0), 0
    costs = dict.fromkeys([*LINES.values(), FURNITURE], 0)
    for day in days:
        if not day.get("salon"):
            continue
        key = day["project"]
        if plan != "host" or day["retained"] < day["held"] or -day["salon"] != PRICES[key]:
            raise ValueError("Unexpected spending or short reserve")
        costs[LINES.get(key, FURNITURE)] += day["salon"]
        if key == "supper":
            if day["day"] - last < 7:
                raise ValueError("Banquet cooldown")
            last = day["day"]
            meals += 1
        elif key in works:
            raise ValueError("Duplicate purchase")
        else:
            works[key] = day["day"]
    if (works != after.get("works", {}) or after.get("banquet_day", 0) != last
            or after.get("count", 0) != before.get("count", 0) + meals
            or row["salon"] != sum(costs.values())):
        raise ValueError("Museum, banquet or furniture not persisted")
    for name, amount in costs.items():
        if ledger.get(name, 0) - opening.get("accounts", {}).get(name, 0) != amount:
            raise ValueError("Incorrect spending on " + name)
    return dict(run=source.stem, **row, feasts=meals, furniture=-costs[FURNITURE],
                cash=end["gold"], next_day=end["day"],
                handoff=hashlib.sha256(source.read_bytes()).hexdigest())


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--workers", type=int, choices=range(1, 5), default=1)
    parser.add_argument("--audit-only", action="store_true")
    args = parser.parse_args()
    root = args.out.resolve()
    jobs = [(role, i, plan) for role in ("regular", "expert") for i in range(3)
            for plan in ("keep", "host")]
    if not args.audit_only:
        engine = godot_binary()
        root.mkdir(parents=True, exist_ok=True)
        if any(root.iterdir()):
            parser.error("Choose an empty output folder to preserve earlier saves")

    def run(job):
        role, i, plan = job
        name = f"{role}{i}-{plan}"
        source = args.source.resolve() / (name + ".json")
        if not args.audit_only:
            run_game(engine, root / name, source, role, i, plan, "third_season", fourth=True)
        return audit(source, root / name, plan)

    with ThreadPoolExecutor(max_workers=args.workers) as pool:
        rows = list(pool.map(run, jobs))
    write_rows(root / "fourth.csv", rows)
    passed = sum(r["tax_cleared_day"] == 120 and not r["foreclosed"] for r in rows)
    print(f"Season four: {passed}/{len(rows)} paid on time")
    late = [r for r in rows if r["tax_cleared_day"] > 120 and not r["foreclosed"]]
    for row in late:
        print(f"{row['run']} cleared during grace on day {row['tax_cleared_day']}")
    if passed != len(rows):
        raise SystemExit(1)


if __name__ == "__main__":
    main()
