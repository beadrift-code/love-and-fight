"""Replay development and the second bill from clean tutorial saves.

python3 tools/verify_second_season.py --series 0 1 2 --plans grow save rush --out /tmp/season-two
Use --plans grow terrace to compare normal development and discretionary investments.
Add --market clock for the local clock route, trade for frequent buyers without a clock,
deep for cross-layer exploration, or usual for the original visit cadence.
Use --timeouts for missed extractions in season two only. Each plan starts
from the exact same day-31 save for its series and player.
"""
import argparse
import csv
import json
import os
from pathlib import Path
import shutil
import subprocess
import tempfile

from verify_core_loop import ENGINE_ERROR, PROJECT, godot_binary, run
from verify_season_pressure import CASH, run_first_in, summary

DEVELOPMENT = ("gear", "insurance", "reforge", "build", "invest", "terrace")
FLOWS = CASH + tuple(k for k in DEVELOPMENT if k not in CASH)
ACCOUNTS = {
    "gear": "商店购货", "insurance": "装备投保", "reforge": "装备重铸",
    "terrace": "露台营造", "build": "领地修缮", "invest": "仓库扩建", "goods": "商人回收",
    "counter": "上门进货", "repair": "护具维修", "restock": "出征补给",
    "entry": "入井维护", "exit": "矿车票", "bounty": "委托赏金",
    "assess": "来货鉴定", "rebate": "鉴定抵扣", "restoration": "藏品修复",
}


TAXABLE = ("拍卖净收", "门票", "开场", "流拍费", "商人回收", "访客求购", "已售货成本", "委托赏金", "来货鉴定", "鉴定抵扣")


def market_summary(first, second):
    """Rebuild both turnovers from individual paid sales, independent of the Godot ledger."""
    # Handoff after selling the tutorial lot and the separate 28-copper purchase.
    gross, principal = 736 + 441, 28
    if first["market"] != second["market"] or first["patron_seed"] != second["patron_seed"]:
        raise ValueError("Changed buyer population or strategy across seasons")
    total = dict(visits=0, orders=0, rivals=0, restored=0, sold_special=0, mail=0,
                 special_margin=0, resale_margin=0, recovered_cost=0)
    for report, cutoff in ((first, 30), (second, 60)):
        sold_cost = 28 if cutoff == 30 else 0
        # A grace payment can be the first action on day 61. Keep the
        # receipt and cost checks on the bill itself, even in that case.
        bill = next(d for d in report["days"] if d["day"] == cutoff)
        for day in report["days"]:
            if day["day"] > cutoff:
                break
            market = day["market"]
            total["visits"] += market["visits"]
            total["rivals"] += market.get("rivals", 0)
            total["orders"] += len(market["orders"])
            total["restored"] += int("restored" in market)
            total["mail"] += int(market.get("mailed", False))
            total["resale_margin"] += day.get("assess", 0) + day.get("rebate", 0)
            if sum(o["paid"] for o in market["orders"]) != -day["counter"]:
                raise ValueError(f"Day {day['day']} purchase outlay mismatch")
            if market["pending_fees"]:
                raise ValueError("Unexpected auction borrowing in solvent replay")
            for sale in market["sales"]:
                net, basis = sale["cash"], sale["basis"]
                if sale["sold"]:
                    if sale["auction"]:
                        rate = sale.get("rate", 5)
                        fee = sale["fee"]
                        if rate not in (5, 15) or (sale["special"] and rate != 5):
                            raise ValueError(f"Day {day['day']} invalid consignment rate")
                        if fee != ((net + fee) * rate + 99) // 100:
                            raise ValueError(f"Day {day['day']} commission differs from hammer price")
                    gross += net
                    principal += min(net, basis)
                    sold_cost += basis
                if sale["special"]:
                    total["sold_special"] += int(sale["sold"])
                    total["special_margin"] += net - basis
                elif basis:
                    total["resale_margin"] += net - basis
            if gross != market["receipts"] or gross - principal != market["progress"]:
                raise ValueError(f"Day {day['day']} principal / revenue mismatch")
        book = bill["accounts"]
        if -book.get("已售货成本", 0) != sold_cost:
            raise ValueError(f"Day {cutoff} cost was not carried exactly once")
        if cutoff == 30:
            tax_base = sum(book.get(k, 0) for k in TAXABLE)
            if tax_base != bill["taxable"] or 1500 + progressive_tax(tax_base) - bill["credit"] != bill["tax"]:
                raise ValueError("First-season ledger does not match tax")
        elif book != second["closed_accounts"]:
            raise ValueError("Closing the second season changed the ledger")
    total["recovered_cost"] = principal
    return total


def progressive_tax(profit):
    profit = max(0, profit)
    return (min(profit, 5000) * 15 + min(max(0, profit - 5000), 10000) * 22
            + max(0, profit - 15000) * 28) // 100


def second_summary(first, report):
    summary(first)
    if first["next_day"] != 31 or first["debt"] or first["foreclosed"]:
        raise ValueError("Expected a solvent day-31 handoff")
    if any(report[k] != first[k] for k in ("player", "series")):
        raise ValueError("Second season belongs to a different save")
    row = summary(report, bill_day=60, opening=first["cash"], flows=FLOWS)
    days = report["days"]
    due = days[29]
    progressive = progressive_tax(due["taxable"])
    credit = 0
    for night in days[:29]:
        earned = night["credited"]
        if (night["credit"] != credit or earned not in (0, 40, 80, 120)
                or (earned and not night["ok"])):
            raise ValueError(f"Day {night['day']} freight mismatch")
        credit += earned
    first_book = next(day["accounts"] for day in first["days"] if day["day"] == 30)
    net = sum(first_book.get(k, 0) for k in ("商人回收", "访客求购", "拍卖净收", "已售货成本"))
    cap = max(0, 3000 - max(0, net - 3000) // 60 * 40)
    if credit > cap or 3500 + progressive - credit != row["tax"] or due["credited"]:
        raise ValueError("Incorrect day-60 bill or credit rollover")
    if row["tax_cleared_day"]:
        if row["tax_cleared_day"] != days[-1]["day"] or report["foreclosed"] or report["debt"]:
            raise ValueError("Invalid grace settlement")
    elif not report["foreclosed"] or report["next_day"] != 66:
        raise ValueError("Simulation stopped before the end of grace")
    return {
        **row, "taxable": due["taxable"], "development": -sum(row[k] for k in DEVELOPMENT),
        "upgrades": sum("upgrade" in day for day in days[:30]),
        "reforges": sum("rolled" in day for day in days[:30]),
        "builds": sum("facility" in day for day in days[:30]),
        "last_cash": report["cash"],
    }


def verify_accounts(open_book, closed_book, report, row):
    # The game closes its ledger immediately before the day-60 fare, whereas
    # available player cash already reserves it. Day-30 night fees/rewards are
    # present in the opening book and in the starting wallet.
    # The trade ledger is after commission and includes fees on unsold lots.
    if sum(closed_book.get(k, 0) for k in TAXABLE) != row["taxable"]:
        raise ValueError("Taxable profit differs from the closed trade ledger")
    for field, label in ACCOUNTS.items():
        delta = closed_book.get(label, 0) - open_book.get(label, 0)
        expected = row[field] - (report["days"][29]["entry"] if field == "entry" else 0)
        if delta != expected:
            raise ValueError(f"{label}: ledger {delta} != receipts {expected}")


def read_book(home, name):
    return json.loads((Path(home) / "campaign.json").read_text(encoding="utf-8"))["business"].get(name, {})


def replay(engine, first_dir, first, plan, timeouts, *, checkpoint_out=None):
    profile, series = first["player"], first["series"]
    with tempfile.TemporaryDirectory(prefix="laf-second-") as home:
        for name in ("campaign.json", "season.json"):
            shutil.copy2(Path(first_dir) / name, Path(home) / name)
        env = dict(os.environ, CFFIXED_USER_HOME=home, XDG_DATA_HOME=home,
                   LAF_CAMPAIGN_DIR=home, LAF_CAMPAIGN_PROFILE=profile, LAF_SEASON_SERIES=str(series),
                   LAF_SEASON_SAFE=str(int(not timeouts)), LAF_SECOND_PLAN=plan,
                   LAF_SEASON_LIMIT="65", LAF_REVIEW_DIR="")
        proc = subprocess.run(
            [engine, "--headless", "--path", str(PROJECT), "--fixed-fps", "60",
             "--quit-after", "76000", "res://tests/second_season.tscn"],
            env=env, text=True, stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=480,
        )
        if proc.returncode or ENGINE_ERROR.search(proc.stdout) or f"SEASON PASS {profile} {series} " not in proc.stdout:
            raise SystemExit(f"{profile}/{series}/{plan} failed\n{proc.stdout}")
        report = json.loads((Path(home) / "second.json").read_text(encoding="utf-8"))
        row = second_summary(first, report)
        opened = read_book(first_dir, "accounts")
        closed = read_book(home, "last_accounts")
        verify_accounts(opened, closed, report, row)
        report.update(plan=plan, timeouts_enabled=timeouts, opening_accounts=opened, closed_accounts=closed)
        if first.get("market") in ("trade", "clock", "deep"):
            row.update(market_summary(first, report))
        projects = [d["project"] for d in report["days"] if "project" in d]
        if len(set(projects)) != len(projects) or (projects and plan != "terrace"):
            raise ValueError("Duplicate or unsolicited commission")
        costs = {"garden": 1200, "cabinet": 1800, "orrery": 2400}
        if -row["terrace"] != sum(costs[k] for k in projects):
            raise ValueError("Commission charge mismatch")
        row["projects"] = len(projects)
        checkpoint = Path(home) / "terrace_entry.json"
        if checkpoint.is_file():
            shutil.copy2(checkpoint, Path(first_dir) / "terrace_entry.json")
        if checkpoint_out is not None:
            shutil.copy2(Path(home) / "campaign.json", checkpoint_out)
        return row, report


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profiles", nargs="+", default=["regular", "expert"], choices=["regular", "expert"])
    parser.add_argument("--series", nargs="+", type=int, default=[0])
    parser.add_argument("--plans", nargs="+", default=["grow"], choices=["save", "grow", "rush", "terrace"])
    parser.add_argument("--market", choices=("usual", "trade", "clock", "deep"),
                        help="Use paired visit seeds across the selected routes")
    parser.add_argument("--timeouts", action="store_true")
    parser.add_argument("--save-handoffs", action="store_true", help="Also keep the final game save per route")
    parser.add_argument("--terrace-capture", action="store_true",
                        help="Also keep the expert grow replay's day-57 save for the terrace film")
    parser.add_argument("--out", type=Path, help="New or empty directory for journals only")
    args = parser.parse_args()
    if args.save_handoffs and not args.out:
        parser.error("--save-handoffs needs --out")
    if args.terrace_capture:
        if not args.out or "grow" not in args.plans or "expert" not in args.profiles:
            parser.error("--terrace-capture needs --out and the expert grow route")
        os.environ["LAF_TERRACE_CAPTURE"] = "1"
    if args.out:
        args.out.mkdir(parents=True, exist_ok=True)
        if any(args.out.iterdir()):
            parser.error("--out must be empty")
    engine = godot_binary()
    if not (PROJECT / ".godot/imported").is_dir():
        run(engine, "首次资源导入通过", ["--editor", "--import"], [], first_import=True)
    rows = []
    for series in args.series:
        if args.market:
            os.environ.update(LAF_MARKET_ROUTE=args.market, LAF_COUNTER_SERIES=str(1 + series))
        for profile in args.profiles:
            with tempfile.TemporaryDirectory(prefix="laf-first-") as home:
                first = run_first_in(engine, profile, series, True, home)
                for plan in args.plans:
                    name = f"{profile}-{series}-{plan}" + ("-timeouts" if args.timeouts else "")
                    target = args.out / f"{name}-save.json" if args.save_handoffs else None
                    row, report = replay(engine, home, first, plan, args.timeouts, checkpoint_out=target)
                    rows.append({"run": name, **row})
                    print(name, json.dumps(row), flush=True)
                    if args.out:
                        if args.terrace_capture and profile == "expert" and plan == "grow":
                            shutil.copy2(Path(home) / "terrace_entry.json", args.out / f"entry-{series}.json")
                        data = json.dumps({"first": first, "second": report}, indent=2, ensure_ascii=False)
                        (args.out / f"{name}.json").write_text(data + "\n", encoding="utf-8")
    if args.out:
        with (args.out / "summary.csv").open("w", newline="", encoding="utf-8-sig") as stream:
            writer = csv.DictWriter(stream, fieldnames=list(rows[0]))
            writer.writeheader()
            writer.writerows(rows)


if __name__ == "__main__":
    main()
