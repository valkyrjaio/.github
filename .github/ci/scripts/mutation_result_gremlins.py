#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Mutation testing results of Gremlins.
#
# Gremlins tests the whole port in one run. This script reads its JSON report
# from the standard input, and writes `mutation-results/<component>/mutation.json`
# for each component. `_mutation-testing-report.yml` describes the form of that
# file. Reads the component list COMPONENTS from the environment.
# ---------------------------------------------------------------------------

import json, os, pathlib, sys

report = json.load(sys.stdin)

for component in json.loads(os.environ["COMPONENTS"]):
    result = {"caught": 0, "unclear": 0, "missed": []}

    for file in report["files"]:
        if not file["file_name"].startswith(f"{component}/"):
            continue

        for mutant in file["mutations"]:
            if mutant["status"] == "KILLED":
                result["caught"] += 1
            # A mutant with no covering test lives as well, and Gremlins lists it apart.
            elif mutant["status"] in ("LIVED", "NOT COVERED"):
                original, mutated = (" ".join(mutant.get(key, "").split()) for key in ("original", "mutated"))
                result["missed"].append(
                    {
                        "file": file["file_name"],
                        "line": mutant["line"],
                        "mutator": mutant["type"],
                        "change": f"{mutant['function']}: {original} -> {mutated}",
                    }
                )
            else:
                result["unclear"] += 1

    directory = pathlib.Path("mutation-results") / component
    directory.mkdir(parents=True)
    (directory / "mutation.json").write_text(json.dumps(result))
