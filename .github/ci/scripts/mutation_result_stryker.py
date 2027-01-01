#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing result of StrykerJS.
#
# Reads the JSON report of StrykerJS from the standard input, and writes the
# result to the standard output. `_mutation-testing-report.yml` describes the
# form of the result.
# ---------------------------------------------------------------------------

import collections, json, sys


def original(source, location):
    """Return the source text that a mutant replaces. Lines and columns start at 1."""
    lines = source.split("\n")[location["start"]["line"] - 1 : location["end"]["line"]]
    lines[-1] = lines[-1][: location["end"]["column"] - 1]
    lines[0] = lines[0][location["start"]["column"] - 1 :]

    return " ".join("\n".join(lines).split())


report = json.load(sys.stdin)
count = collections.Counter()
missed = []

for path, file in sorted(report["files"].items()):
    for mutant in file["mutants"]:
        count[mutant["status"]] += 1
        # A mutant with no covering test survives as well, and StrykerJS lists it apart.
        if mutant["status"] in ("Survived", "NoCoverage"):
            missed.append(
                {
                    "file": path,
                    "line": mutant["location"]["start"]["line"],
                    "mutator": mutant["mutatorName"],
                    "change": f"{original(file['source'], mutant['location'])} -> {mutant.get('replacement', '')}",
                }
            )

result = {
    "caught": count["Killed"],
    "unclear": count["Timeout"] + count["RuntimeError"] + count["CompileError"],
    "missed": missed,
}

json.dump(result, sys.stdout)
