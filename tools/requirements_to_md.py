"""Regenerate docs/requirements/requirements.md from the master workbook.

The .xlsx register is the source of truth (PN-DEV-010). This Markdown mirror
exists so that people and coding agents can read and diff requirements without
opening Excel. Never edit requirements.md by hand: change the workbook, then run

    pip install openpyxl
    python tools/requirements_to_md.py docs/requirements/Personal_Notebook_Requirements_Register_v1.0.xlsx docs/requirements/requirements.md

The output always uses LF line endings, so the result is identical on Windows,
Linux and macOS.
"""

import sys
from collections import Counter, OrderedDict

import openpyxl


def cell(value):
    return "" if value is None else str(value).strip()


def main(src, dst):
    wb = openpyxl.load_workbook(src, data_only=True)
    out = []
    w = out.append

    readme = wb["Read Me"]
    meta = OrderedDict()
    rules = []
    for row in readme.iter_rows(values_only=True):
        key, value = cell(row[0]), cell(row[1])
        if key[:2] in {f"{i}." for i in range(1, 10)}:
            rules.append(key.split(".", 1)[1].strip())
        elif key and value and len(meta) < 9 and not key.startswith("PERSONAL"):
            meta[key] = value

    title = f"{meta.get('Product', 'Personal Notebook')} — Requirements Register"
    w(f"# {title} ({meta.get('Document ID', '')} v{meta.get('Version', '')})")
    w("")
    w("> Generated from `Personal_Notebook_Requirements_Register_v1.0.xlsx` by")
    w("> `tools/requirements_to_md.py`. The workbook is the source of truth; do not")
    w("> edit this file by hand.")
    w("")
    w("## Baseline")
    w("")
    for key, value in meta.items():
        w(f"- **{key}:** {value}")
    w("")
    w("## Workbook rules")
    w("")
    for i, rule in enumerate(rules, 1):
        w(f"{i}. {rule}")
    w("")

    reqs = [r for r in wb["Requirements"].iter_rows(min_row=2, values_only=True) if r[0]]
    counts = Counter(cell(r[3]) for r in reqs)
    w("Priority counts: " + ", ".join(f"{k} {v}" for k, v in counts.most_common()) + ".")
    w("")

    w("## Development phases")
    w("")
    w("| Phase | Scope | Status |")
    w("|---|---|---|")
    for r in wb["Development Phases"].iter_rows(min_row=2, values_only=True):
        if r[0]:
            w(f"| {cell(r[0])} | {cell(r[1])} | {cell(r[2])} |")
    w("")

    w("## Requirements")
    modules = OrderedDict()
    for r in reqs:
        modules.setdefault(cell(r[1]), []).append(r)
    for module, rows in modules.items():
        w("")
        w(f"### {module}")
        w("")
        for r in rows:
            line = f"- **{cell(r[0])}** [{cell(r[3])}] {cell(r[2])}"
            status = cell(r[4])
            if status and status != "Not Started":
                line += f" _(Implementation: {status}; Verification: {cell(r[9])})_"
            w(line)
    w("")

    w("## Open decisions")
    w("")
    w("| ID | Decision required | Proposed direction | Status | Resolution |")
    w("|---|---|---|---|---|")
    for r in wb["Open Decisions"].iter_rows(min_row=2, values_only=True):
        if r[0]:
            w(f"| {cell(r[0])} | {cell(r[1])} | {cell(r[2])} | {cell(r[3])} | {cell(r[4])} |")
    w("")

    w("## Acceptance tests")
    w("")
    w("| ID | Scenario | Related requirements | Status |")
    w("|---|---|---|---|")
    for r in wb["Acceptance Tests"].iter_rows(min_row=2, values_only=True):
        if r[0]:
            w(f"| {cell(r[0])} | {cell(r[1])} | {cell(r[2])} | {cell(r[4])} |")
    w("")

    # newline="\n": on Windows, text mode would otherwise write CRLF.
    with open(dst, "w", encoding="utf-8", newline="\n") as f:
        f.write("\n".join(out))
    print(f"{len(reqs)} requirements written to {dst}")


if __name__ == "__main__":
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    main(sys.argv[1], sys.argv[2])
