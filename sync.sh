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
for to in ../orda-python/tests/spec ../orda-php/tests/spec ../orda-go/testdata/spec ../orda-rust/tests/spec \
          ../orda-c/tests/spec ../orda-swift/Tests/OrdaTests/spec ../orda-dotnet/tests/Orda.Tests/spec; do
    [ -d "$to" ] || continue
    cp conformance/vectors.json conformance/mock4d.py "$to/"
    echo "$version" > "$to/VERSION"
    echo "updated $to"
done
