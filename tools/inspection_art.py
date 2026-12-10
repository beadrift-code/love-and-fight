"""Import individually generated inspection art and audit the production manifest."""
import argparse
import fcntl
import hashlib
import json
from pathlib import Path
import shutil
import subprocess

from PIL import Image

ROOT = Path(__file__).resolve().parents[1]
MASTERS = ROOT / "tools/pixel_art/masters/inspection"
MANIFEST = MASTERS / "catalogue.json"
EXPORTS = ROOT / "assets/sprites/items/inspection"


def ingest(item_id, source):
    with MANIFEST.with_suffix(".lock").open("w") as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        _ingest_locked(item_id, source)


def _ingest_locked(item_id, source):
    entries = json.loads(MANIFEST.read_text())
    entry = next(row for row in entries if row["id"] == item_id)
    if entry["status"] == "preserved":
        raise ValueError("The approved counter illustration is protected")
    image = Image.open(source)
    if image.mode != "RGBA" or image.getextrema()[3][0] != 0:
        raise ValueError("Inspection artwork needs transparent alpha")
    master = MASTERS / (item_id + ".png")
    subprocess.run(["sips", "-Z", "512", str(source), "--out", str(master)],
                   check=True, stdout=subprocess.DEVNULL)
    shutil.copyfile(master, EXPORTS / master.name)
    entry["status"] = "generated"
    entry["review"] = "pending"
    entry["sha256"] = hashlib.sha256(master.read_bytes()).hexdigest()
    entry["generator"] = "built-in imagegen"
    entry["source_file"] = str(source)
    pending = MANIFEST.with_suffix(".tmp")
    pending.write_text(json.dumps(entries, ensure_ascii=False, indent=2) + "\n")
    pending.replace(MANIFEST)


def audit():
    entries = json.loads(MANIFEST.read_text())
    totals = {}
    for entry in entries:
        status = entry["status"]
        totals[status] = totals.get(status, 0) + 1
        if status == "pending":
            continue
        master = MASTERS / (entry["id"] + ".png")
        assert hashlib.sha256(master.read_bytes()).hexdigest() == entry["sha256"], entry["id"]
        assert master.read_bytes() == (EXPORTS / master.name).read_bytes(), entry["id"]
    print(json.dumps(totals))
    return totals


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--id")
    parser.add_argument("--source", type=Path)
    options = parser.parse_args()
    if options.id:
        if not options.source:
            parser.error("--source is required with --id")
        ingest(options.id, options.source)
    audit()
