#!/usr/bin/env bash
# Regenerates RetroXR/Tests/fixtures/restella_town/town_golden.json with the reStella View Go exporter itself.
#
#   Tools/gen/gen_restella_town_golden.sh <reStella-View checkout>
#
# Copies the Go client's sources (no build output) to a temp dir, drops restella_town_golden/golden_test.go.txt in as
# internal/town/golden_test.go and runs it on town_fixture.json (town.Build + bsx.Export) and export_fixture.json
# (bsx.Export alone, for what station data cannot produce yet: include chains, shop items). The checkout given is
# only read. Needs `go` and the module cache (or network) for golang.org/x/text.
set -euo pipefail
# The module cache is enough (no network) when the client was built once on this machine.
export GOFLAGS="${GOFLAGS:--mod=mod}"
src="${1:?usage: $0 <reStella-View checkout>}"
here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
fx="$repo/RetroXR/Tests/fixtures/restella_town"
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
(cd "$src/client" && tar cf - --exclude=./build --exclude=./android .) | (cd "$tmp" && tar xf -)
cp "$here/restella_town_golden/golden_test.go.txt" "$tmp/internal/town/golden_test.go"
(cd "$tmp" && FIXTURE="$fx/town_fixture.json" OUT="$fx/town_golden.json" \
	EXPORT_FIXTURE="$fx/export_fixture.json" EXPORT_OUT="$fx/export_golden.json" \
	go test -count=1 -run 'TestGoldenExport' ./internal/town/)
echo "wrote $fx/town_golden.json and $fx/export_golden.json"
