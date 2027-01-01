#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing result of PIT.
#
# Reads the XML report of PIT from the standard input, and writes the result to
# the standard output. `_mutation-testing-report.yml` describes the form of the
# result.
# ---------------------------------------------------------------------------

import collections, json, re, sys
import xml.etree.ElementTree as ElementTree

# A mutant with no covering test survives as well, and PIT lists it apart.
MISSED = ("SURVIVED", "NO_COVERAGE")

count = collections.Counter()
missed = []

for mutant in ElementTree.parse(sys.stdin.buffer).getroot():
    count[mutant.get("status")] += 1

    if mutant.get("status") in MISSED:
        name = mutant.findtext("mutatedClass")
        method = mutant.findtext("mutatedMethod") + mutant.findtext("methodDescription")
        package = name.rpartition(".")[0].replace(".", "/")

        missed.append(
            {
                # PIT names no directory, and `src/main/java` is the standard source root of Gradle.
                "file": f"src/main/java/{package}/{mutant.findtext('sourceFile')}",
                "line": int(mutant.findtext("lineNumber")),
                "mutator": mutant.findtext("mutator").rpartition(".")[2],
                # The compiler numbers each lambda and anonymous class, and a new one moves the numbers.
                "change": re.sub(r"\$\d+", "", f"{name.rpartition('.')[2]}.{method}: {mutant.findtext('description')}"),
            }
        )

result = {
    "caught": count["KILLED"],
    "unclear": sum(count.values()) - count["KILLED"] - len(missed),
    "missed": missed,
}

json.dump(result, sys.stdout)
