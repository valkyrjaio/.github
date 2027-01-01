#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing result of mutmut.
#
# Reads `results.txt` and `unnoticed.diff` of one component from the working
# directory, and writes the result file of `_mutation-testing-report.yml` to the
# standard output. mutmut gives no name to the kind of a change, so the function
# that holds the change takes its place. Reads SOURCE_ROOT, the checkout that the
# paths in the diffs start from, from the environment.
# ---------------------------------------------------------------------------

import json, os, pathlib, re, sys

CAUGHT = ("killed", "caught by type check")
MISSED = ("survived", "no tests")

statuses = [line.rpartition(": ")[2] for line in pathlib.Path("results.txt").read_text().splitlines()]


def function_of(key):
    """Names the function of a mutant, such as `Container.get` of `xǁContainerǁget__mutmut_1`."""
    name = key.rpartition(".")[2].rpartition("__mutmut_")[0]

    return ".".join(name.split("ǁ")[1:]) if "ǁ" in name else name.removeprefix("x_")


def line_of(file, function, before, offset):
    """Finds the changed line in the source, because a diff of mutmut counts from the function."""
    *classes, method = function.split(".")
    lines = (pathlib.Path(os.environ["SOURCE_ROOT"]) / file).read_text().splitlines()
    line = 0

    # mutmut changes only the functions of a module and the methods of its classes
    indent = " " * 4 if classes else ""

    for pattern in [rf"class {name}\b" for name in classes] + [rf"{indent}(async )?def {method}\b"]:
        line = next((n for n in range(line, len(lines)) if re.match(pattern, lines[n])), line)

    # The count starts at the first comment or decorator above the function
    start = line
    while start and re.match(r"\s*([#@]|$)", lines[start - 1]):
        start -= 1
    while not lines[start].strip():
        start += 1

    # One function can hold the same line twice
    same = [n for n in range(line, len(lines)) if before and lines[n].strip() == before[0]]

    return min(same, key=lambda n: abs(n - start - offset), default=line) + 1


missed = []

for entry in re.split(r"^# (?=.+: (?:survived|no tests)$)", pathlib.Path("unnoticed.diff").read_text(), flags=re.M)[1:]:
    header, old, _, *body = entry.splitlines()
    function = function_of(header.rpartition(": ")[0])
    file = old.removeprefix("--- ")
    hunk = next(n for n, line in enumerate(body) if line.startswith("@@"))
    changed = next(n for n, line in enumerate(body) if n > hunk and line[:1] in ("-", "+"))
    offset = int(re.match(r"@@ -(\d+)", body[hunk])[1]) - 1 + changed - hunk - 1
    before, after = ([line[1:].strip() for line in body if line.startswith(sign)] for sign in "-+")

    missed.append(
        {
            "file": file,
            "line": line_of(file, function, before, offset),
            "mutator": function,
            "change": f"{' '.join(before)} -> {' '.join(after)}",
        }
    )

json.dump(
    {
        "caught": sum(status in CAUGHT for status in statuses),
        "unclear": sum(status not in CAUGHT + MISSED for status in statuses),
        "missed": missed,
    },
    sys.stdout,
)
