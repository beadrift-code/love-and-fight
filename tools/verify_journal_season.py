"""Compare day-91 saves with and without active leads under the same market rules.

python3 tools/verify_journal_season.py --source /tmp/day91 --out /tmp/journal
Use --audit-only to audit both sets of final ledgers again without replaying.
"""
import argparse
import csv
import json
from pathlib import Path

from verify_fourth_season import audit
from verify_third_season import godot_binary, run_game


def compare(source, dest, role, series, engine):
    checkpoint = source / f"{role}{series}-host.json"
    for mode, scene in (("usual", "third_season"), ("tracked", "journal_season")):
        folder = dest / f"{role}{series}-{mode}"
        if engine:
            run_game(engine, folder, checkpoint, role, series, "host", scene, fourth=True)
        summary = audit(checkpoint, folder, "host")
        ledger = json.loads((folder / "fourth.json").read_text())
        journal = json.loads((folder / "campaign.json").read_text())["journal"]
        chapters = sum(map(int, journal["steps"].values()))
        if bool(chapters) != (mode == "tracked"):
            raise ValueError(f"{folder} wrong journal strategy")
        if ledger["debt"] or ledger["foreclosed"]:
            raise ValueError(f"{folder} unresolved tax bill")
        yield dict(player=role, series=series, mode=mode, next_day=summary["next_day"],
                   cash=summary["cash"], tax=ledger["days"][29]["tax"],
                   taxable=summary["taxable"], arrears=ledger["debt"],
                   boxes=sum(day["boxes"] for day in ledger["days"]),
                   chapters=chapters, surveys=len(journal["sites"]),
                   events=int(journal["festivals"]), checks=ledger["checks"],
                   source_sha256=summary["handoff"])


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--source", type=Path, required=True)
    parser.add_argument("--out", type=Path, required=True)
    parser.add_argument("--series", type=int, nargs="+", default=[0, 1])
    parser.add_argument("--audit-only", action="store_true")
    args = parser.parse_args()
    engine = None if args.audit_only else godot_binary()
    args.out.mkdir(parents=True, exist_ok=True)
    rows = []
    for role in ("regular", "expert"):
        for series in args.series:
            rows.extend(compare(args.source.resolve(), args.out.resolve(), role, series, engine))
    with (args.out / "journal-season.csv").open("w", newline="", encoding="utf-8-sig") as f:
        writer = csv.DictWriter(f, list(rows[0]))
        writer.writeheader()
        writer.writerows(rows)
    print(f"JOURNAL SEASON | {len(rows)} runs | {sum(r['checks'] for r in rows)} checks")


if __name__ == "__main__":
    main()
