"""Check player text, literal keys, substitutions and currency glyphs without running Godot."""

import ast
from collections import Counter
import json
from pathlib import Path
import re
import sys

ROOT = Path(__file__).resolve().parents[1]
LANGUAGES = ("en", "ja", "zh_tw")
HAN = re.compile(r"[\u3400-\u9fff\uf900-\ufaff]")
STRING = re.compile(r""""(?:\\.|[^"\\])*"|'(?:\\.|[^'\\])*'|#[^\n]*""")
SPEC = re.compile(r"%(?:%|[-+0-9.]*[sdfx])")
COINS = re.compile(r"[\ued01-\ued03]")
TAGS = re.compile(r"\[/?(?:color|b|i|u|center|font_size)(?:=[^\]]*)?\]")
NATIVE_NAMES = {"简体中文", "繁體中文", "日本語"}


def literals():
    """Include scene previews and metadata. Locale regexes and language names are internal."""
    locations = {}
    files = [ROOT / "project.godot", ROOT / "default_bus_layout.tres"]
    for folder in ("scripts", "scenes", "assets"):
        files.extend(sorted((ROOT / folder).rglob("*")))
    for path in files:
        if path.suffix not in {".gd", ".gdshader", ".gdshaderinc", ".tscn", ".tres", ".json", ".svg", ".godot"}:
            continue
        relative = path.relative_to(ROOT).as_posix()
        if relative.startswith("assets/loc/"):
            continue
        decode = json.loads if path.suffix == ".json" else ast.literal_eval
        for number, line in enumerate(path.read_text(encoding="utf-8").splitlines(), 1):
            if line.lstrip().startswith(";") or (not HAN.search(line) and "\\u" not in line):
                continue
            for match in STRING.finditer(line):
                literal = match.group()
                if literal.startswith("#") or (not HAN.search(literal) and "\\u" not in literal):
                    continue
                value = decode(literal)
                if relative == "scripts/autoload/loc.gd" and (value.startswith("^") or "$" in value or value in {"鴉巢", "鴉の巣"}):
                    continue
                if HAN.search(value):
                    locations.setdefault(value, f"{relative}:{number}")
    return locations


def main():
    errors = []
    sources = literals()
    required = set(sources)
    tables = {}
    for lang in LANGUAGES:
        raw = (ROOT / "assets" / "loc" / f"{lang}.json").read_text(encoding="utf-8")
        pairs = json.loads(raw, object_pairs_hook=list)
        table = tables[lang] = dict(pairs)
        required.update(table)
        for key, count in Counter(k for k, _ in pairs).items():
            if count > 1:
                errors.append(f"{lang} duplicate key {key!r}")
        for key, value in table.items():
            if not isinstance(value, str) or not value.strip():
                errors.append(f"{lang} empty translation {key!r}")
                continue
            if SPEC.findall(key) != SPEC.findall(value):
                errors.append(f"{lang} mismatched format {key!r} -> {value!r}")
            if Counter(COINS.findall(key)) != Counter(COINS.findall(value)):
                errors.append(f"{lang} mismatched coins {key!r} -> {value!r}")
            if key.count("\n") != value.count("\n") or TAGS.findall(key) != TAGS.findall(value):
                errors.append(f"{lang} mismatched line breaks or tags {key!r} -> {value!r}")
            if lang == "en" and HAN.search(value) and key not in NATIVE_NAMES:
                errors.append(f"{lang} untranslated text {key!r} -> {value!r}")
    for lang, table in tables.items():
        for key in sorted(required - table.keys()):
            origin = sources.get(key, "other language tables")
            errors.append(f"{origin} missing {lang} {key!r}")
    for error in errors:
        print(error, file=sys.stderr)
    print(f"LOCALIZATION: {len(sources)} source strings, {len(required)} keys, "
          f"{len(tables)} translations, {len(errors)} errors")
    return int(bool(errors))


if __name__ == "__main__":
    sys.exit(main())
