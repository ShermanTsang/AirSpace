#!/usr/bin/env python3
"""Generate Markdown release notes for a tag from conventional commits.

The generated body uses level-2 headings (Features, Improvements, Fixes, ...)
so the Walnut portal can group changelog sections across versions and the
website/app update dialogs can render them.
"""

import argparse
import os
from pathlib import Path
import re
import subprocess
import sys

CATEGORY_ORDER = ["Features", "Improvements", "Fixes", "Maintenance", "Other Changes"]
CATEGORY_BY_TYPE = {
    "feat": "Features",
    "fix": "Fixes",
    "perf": "Improvements",
    "refactor": "Improvements",
    "docs": "Maintenance",
    "test": "Maintenance",
    "tests": "Maintenance",
    "ci": "Maintenance",
    "build": "Maintenance",
    "chore": "Maintenance",
    "style": "Maintenance",
}
CONVENTIONAL_RE = re.compile(r"^([A-Za-z]+)(?:\(([^)]+)\))?(!)?:\s*(.+)$")


def git(*args):
    return subprocess.run(
        ["git", *args],
        check=True,
        text=True,
        stdout=subprocess.PIPE,
        stderr=subprocess.PIPE,
    ).stdout


def previous_tag(target):
    try:
        return git("describe", "--tags", "--abbrev=0", "--match", "v*", f"{target}^").strip()
    except subprocess.CalledProcessError:
        return None


def collect_commits(rev_range):
    output = git(
        "log",
        "--no-merges",
        "--format=%s%x1f%b%x1e",
        rev_range,
    )
    commits = []
    for record in output.split("\x1e"):
        record = record.strip("\n")
        if not record.strip():
            continue
        subject, _, body = record.partition("\x1f")
        commits.append((subject.strip(), body.strip()))
    return commits


def format_entry(subject):
    match = CONVENTIONAL_RE.match(subject)
    if match:
        kind, scope, _breaking, description = match.groups()
        category = CATEGORY_BY_TYPE.get(kind.lower(), "Other Changes")
        text = description.strip()
        if scope:
            text = f"**{scope.strip()}**: {text}"
        return category, text
    return "Other Changes", subject


def build_notes(tag, previous, repository):
    rev_range = f"{previous}..{tag}" if previous else tag
    try:
        commits = collect_commits(rev_range)
    except subprocess.CalledProcessError:
        commits = []
    categorized = {category: [] for category in CATEGORY_ORDER}
    for subject, _body in commits:
        category, text = format_entry(subject)
        if text and text not in categorized[category]:
            categorized[category].append(text)

    parts = []
    for category in CATEGORY_ORDER:
        entries = categorized[category]
        if not entries:
            continue
        lines = [f"## {category}", ""]
        lines.extend(f"- {entry}" for entry in entries)
        parts.append("\n".join(lines))

    if previous:
        compare = f"https://github.com/{repository}/compare/{previous}...{tag}"
        parts.append(f"**Full Changelog**: {compare}")
    if not parts:
        parts.append(f"Release {tag}")
    return "\n\n".join(parts) + "\n"


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--tag", required=True)
    parser.add_argument("--from", dest="previous", default=None)
    parser.add_argument("--output", default=None)
    args = parser.parse_args()

    previous = args.previous or previous_tag(args.tag)
    repository = os.environ.get("GITHUB_REPOSITORY", "ShermanTsang/AirSpace")
    notes = build_notes(args.tag, previous, repository)
    if args.output:
        Path(args.output).write_text(notes, encoding="utf-8")
    else:
        sys.stdout.write(notes)


if __name__ == "__main__":
    main()
