#!/bin/sh
# Copy the conformance files into the client repositories that are checked out beside this one.
# Then run each client's tests, and commit there.
set -e
cd "$(dirname "$0")"
version=uncommitted
if git rev-parse HEAD >/dev/null 2>&1; then
    [ -z "$(git status --porcelain conformance)" ] || { echo "commit conformance/ first" >&2; exit 1; }
    version=$(git log -1 --format=%H -- conformance)
fi
for to in ../4d-orda-python/tests/spec ../4d-orda-php/tests/spec ../4d-orda-go/testdata/spec ../4d-orda-rust/tests/spec \
          ../4d-orda-c/tests/spec ../4d-orda-swift/Tests/OrdaTests/spec ../4d-orda-dotnet/tests/Orda.Tests/spec; do
    [ -d "$to" ] || { echo "skipped $to: not found" >&2; continue; }
    cp conformance/vectors.json conformance/mock4d.py conformance/drop.py "$to/"
    echo "$version" > "$to/VERSION"
    echo "updated $to"
done
