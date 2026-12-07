#
# This file is part of the Valkyrja GitHub package.
#
# Copyright (c) 2016-present Melech Mizrachi
#
# Released under the MIT License. See LICENSE.md for details.
#
# ---------------------------------------------------------------------------
# Resolved version comparison for the Python outdated check.
#
# Reads two lock files and reports each package the second resolves to a
# different version, which is the equivalent of npm's `wanted` vs `latest`.
#
# Takes the project name and both lock files' paths as arguments. Prints the
# verdict, and exits 1 when a package moved and 0 when none did.
# ---------------------------------------------------------------------------

import sys, tomllib

def resolved(path):
    with open(path, "rb") as handle:
        return {
            package["name"]: package.get("version", "")
            for package in tomllib.load(handle).get("package", [])
        }

name = sys.argv[1]
current, unbounded = resolved(sys.argv[2]), resolved(sys.argv[3])
moved = sorted(
    (package, current[package], unbounded[package])
    for package in current
    if package in unbounded and current[package] != unbounded[package]
)

for package, was, now in moved:
    print(f"  {package}: {was} -> {now}")

if moved:
    print("Python dependencies (including major versions) must be updated before creating a major version branch.")
    sys.exit(1)

print(f"All {name} dependencies are at their latest, including majors.")
sys.exit(0)
