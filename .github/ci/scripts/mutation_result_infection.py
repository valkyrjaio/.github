#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing result of Infection.
#
# Reads the JSON report of Infection from the standard input, and writes the
# result to the standard output. `_mutation-testing-report.yml` describes the
# form of the result.
# ---------------------------------------------------------------------------

import json, re, sys


def changed_lines(diff):
    return "\n".join(
        re.sub(r"\s+", " ", line)
        for line in diff.splitlines()
        if line[:1] in ("+", "-") and line[:3] not in ("+++", "---")
    )


report = json.load(sys.stdin)

result = {
    "caught": len(report["killed"]) + len(report.get("killedByStaticAnalysis", [])),
    "unclear": len(report["timeouted"]) + len(report["errored"]) + len(report.get("syntaxErrors", [])),
    "missed": [
        {
            "file": "src/" + mutant["mutator"]["originalFilePath"].rsplit("/src/", 1)[-1],
            "line": mutant["mutator"]["originalStartLine"],
            "mutator": mutant["mutator"]["mutatorName"],
            "change": changed_lines(mutant["diff"]),
        }
        # A mutant with no covering test escapes as well, and Infection lists it apart.
        for mutant in report["escaped"] + report.get("uncovered", [])
    ],
}

json.dump(result, sys.stdout)
