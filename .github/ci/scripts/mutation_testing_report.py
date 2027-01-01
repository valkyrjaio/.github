#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing report.
#
# Writes the text of the weekly issue, and of the comment that a worse result
# needs. An empty comment file means that there is nothing to say.
#
# The issue ends in a hidden line that holds the results of each component. The
# next run reads that line to find what is new, and to keep the row of a
# component that did not finish. It also holds the results that this run compared
# with, so a rerun of the failed jobs compares with the same ones.
#
# Takes the reports directory, the previous issue body, and the paths of the new
# body and comment as arguments. Reads COMPONENTS, REF, SHA and RUN_URL from the
# environment.
# ---------------------------------------------------------------------------

import collections, datetime, hashlib, json, os, pathlib, re, sys

STATE = re.compile(r"^<!-- mutation-state: (.*) -->$", re.MULTILINE)
# GitHub refuses a longer body.
BODY_LIMIT = 65536
NEW_LIMIT = 20


def read_state(body):
    match = STATE.search(body.replace("\r\n", "\n"))

    return json.loads(match.group(1)) if match else {"run": "", "before": {}, "after": {}}


def fingerprint(mutant):
    """Name a mutant without its line number, so an edit above it does not make it new."""
    mutator = mutant["mutator"]
    changed = [
        re.sub(r"\s+", " ", line)
        for line in mutant["diff"].splitlines()
        if line[:1] in ("+", "-") and line[:3] not in ("+++", "---")
    ]
    text = "\n".join([relative(mutator["originalFilePath"]), mutator["mutatorName"], *changed])

    return hashlib.sha256(text.encode()).hexdigest()[:8]


def relative(path):
    return "src/" + path.rsplit("/src/", 1)[-1]


def read_component(path):
    report = json.loads(path.read_text())
    escaped = report["escaped"]
    # A mutant with no covering test escapes as well, and Infection lists it apart.
    missed = escaped + report.get("uncovered", [])
    caught = len(report["killed"]) + len(report.get("killedByStaticAnalysis", []))
    unclear = len(report["timeouted"]) + len(report["errored"]) + len(report.get("syntaxErrors", []))

    return {"caught": caught, "unclear": unclear, "missed": missed}


def main():
    reports, previous, body_path, comment_path = map(pathlib.Path, sys.argv[1:5])
    state = read_state(previous.read_text())
    rerun = state["run"] == os.environ["RUN_URL"]
    before = state["before"] if rerun else state["after"]
    # A rerun comments only on a component that had no result the first time.
    after, new, worse, stopped, unfinished = {}, [], [], [], []

    for component in json.loads(os.environ["COMPONENTS"]):
        old = before.get(component)
        path = reports / component / "infection.json"

        if not path.is_file():
            unfinished.append(component)
            if not rerun and (old is None or old["finished"]):
                stopped.append(component)
            after[component] = {**(old or {"caught": 0, "unclear": 0, "escaped": []}), "finished": False, "change": 0}
            continue

        result = read_component(path)
        escaped = sorted(fingerprint(mutant) for mutant in result["missed"])
        change = len(escaped) - len(old["escaped"]) if old and (old["escaped"] or old["caught"]) else None

        if change is not None:
            unseen = collections.Counter(old["escaped"])
            for mutant in result["missed"]:
                key = fingerprint(mutant)
                if unseen[key]:
                    unseen[key] -= 1
                    continue
                mutator = mutant["mutator"]
                new.append(f"- `{relative(mutator['originalFilePath'])}:{mutator['originalStartLine']}`, `{mutator['mutatorName']}`")
            if change > 0 and not (rerun and state["after"][component]["finished"]):
                worse.append(f"{component} has {change} more")

        after[component] = {
            "caught": result["caught"],
            "unclear": result["unclear"],
            "escaped": escaped,
            "finished": True,
            "change": change,
        }

    body = render(before, after, new, unfinished)
    if len(body) > BODY_LIMIT:
        # Only a rerun reads the earlier results, so they are the part to leave out.
        body = render({}, after, new, unfinished)
    if len(body) > BODY_LIMIT:
        sys.exit(f"The issue needs {len(body)} characters, and GitHub accepts {BODY_LIMIT}. Keep the state elsewhere.")
    body_path.write_text(body)
    # The first run has nothing to compare with.
    comment_path.write_text(render_comment(worse, stopped) if before else "")


def render(before, after, new, unfinished):
    state = {"run": os.environ["RUN_URL"], "before": before, "after": after}
    caught = sum(row["caught"] for row in after.values())
    missed = sum(len(row["escaped"]) for row in after.values())
    total = caught + missed + sum(row["unclear"] for row in after.values())
    lines = [
        f"**Last run:** {datetime.date.today()}, `{os.environ['REF']}` at `{os.environ['SHA'][:9]}`. [Open the run]({os.environ['RUN_URL']})",
        "",
        f"The tests caught **{caught:,} of {total:,}** wrong changes. **{missed:,}** went unnoticed.",
        "",
    ]

    if unfinished:
        lines += [f"**Did not finish: {', '.join(unfinished)}.** The table shows the last result of each one.", ""]

    if new:
        lines += ["### New this week", "", *new[:NEW_LIMIT]]
        if len(new) > NEW_LIMIT:
            lines.append(f"- and {len(new) - NEW_LIMIT} more, in the files of the run")
        lines.append("")

    lines += [
        "### Components",
        "",
        "| Component | Changes tried | Unnoticed | Since last week | Unclear | Caught |",
        "| --- | --- | --- | --- | --- | --- |",
    ]

    for component, row in sorted(after.items(), key=lambda item: -len(item[1]["escaped"])):
        tried = row["caught"] + row["unclear"] + len(row["escaped"])
        change = "did not finish" if not row["finished"] else "first run" if row["change"] is None else f"{row['change']:+}" if row["change"] else "0"
        score = f"{100 * row['caught'] / tried:.0f} %" if tried else "none"
        lines.append(f"| {component} | {tried:,} | {len(row['escaped'])} | {change} | {row['unclear']} | {score} |")

    lines += [
        "",
        "An unclear change caused a timeout or a fatal error. It is not a gap by itself.",
        "",
        "The full list, with the diff of each change, is in the files of the run.",
        "",
        f"<!-- mutation-state: {json.dumps(state, separators=(',', ':'))} -->",
        "",
    ]

    return "\n".join(lines)


def render_comment(worse, stopped):
    parts = []

    if worse:
        parts.append(f"{', '.join(worse)} wrong changes that no test notices.")

    if stopped:
        parts.append(f"{', '.join(stopped)} did not finish.")

    return " ".join([*parts, "The issue above has the details."]) + "\n" if parts else ""


main()
