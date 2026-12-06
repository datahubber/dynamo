#!/usr/bin/env bash
# Run on a remote CPU builder with rustup, protoc, libclang, libzmq and pkg-config.
set -euo pipefail
src=${1:?Pass the path to a clean ai-dynamo/dynamo checkout}
patch="$(cd "$(dirname "$0")" && pwd)/request-trailers.patch"
cd "$src"
test "$(git rev-parse HEAD)" = 612d60020d08783a85ae2e51bbb791c131c2748a
test -z "$(git status --porcelain)"
git apply --check "$patch"
red="${patch%/*}/regression.patch"
git apply "$red"
log=$(mktemp)
trap 'rm -f "$log"' EXIT
if cargo test --locked -p dynamo-ext-proc --lib test_request_trailers_complete_buffered_body > "$log" 2>&1; then
    echo "Expected the regression test to fail on the baseline" >&2
    exit 1
fi
tail -25 "$log"
grep -Eq 'test .*test_request_trailers_complete_buffered_body \.\.\. FAILED' "$log"
git apply -R --check "$red"
git apply -R "$red"
git apply "$patch"
cargo fmt -p dynamo-ext-proc
git diff --check
cargo test --locked -p dynamo-ext-proc --lib test_request_trailers_complete_buffered_body
cargo test --locked -p dynamo-ext-proc --lib
cargo clippy --locked -p dynamo-ext-proc --lib --tests -- -D warnings
