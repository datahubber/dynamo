#!/usr/bin/env bash
set -euo pipefail
df -Pk . | awk 'END {print "Free KiB:",$4; if($4 < 8000000)exit 1}'
base=612d60020d08783a85ae2e51bbb791c131c2748a
git init -q src
git -C src fetch --depth 1 -q https://github.com/ai-dynamo/dynamo.git "$base"
git -C src checkout --detach FETCH_HEAD
test "$(git -C src rev-parse HEAD)" = "$base"
rustup toolchain install 1.96.1 --profile minimal --component rustfmt,clippy
mkdir -p bundle/cargo
export CARGO_HOME="$PWD/bundle/cargo"
rustdir=$(dirname "$(dirname "$(rustup which --toolchain 1.96.1 rustc)")")
export PATH="$rustdir/bin:$PATH"
rustc -Vv
cargo -V
(cd src && cargo fetch --locked --target x86_64-unknown-linux-gnu &&
 cargo metadata --locked --offline --format-version 1 --filter-platform x86_64-unknown-linux-gnu >/dev/null)
curl -fsSL --retry 3 'https://github.com/protocolbuffers/protobuf/releases/download/v30.2/protoc-30.2-linux-x86_64.zip' -o protobuf.zip
echo '327e9397c6fb3ea2a542513a3221334c6f76f7aa524a7d2561142b67b312a01f  protobuf.zip'|sha256sum -c -
unzip -q protobuf.zip -d bundle/protoc
mkdir bundle/rust
cp -a "$rustdir/bin" "$rustdir/lib" "$rustdir/libexec" bundle/rust/ || test ! -e "$rustdir/libexec"
test -x bundle/rust/bin/rustc
bundle/rust/bin/rustc -V
openssl rand -hex 32 > "$RUNNER_TEMP/k"
openssl pkeyutl -encrypt -pubin -inkey recipient.pem -pkeyopt rsa_padding_mode:oaep -pkeyopt rsa_oaep_md:sha256 -in "$RUNNER_TEMP/k" -out wrapped.bin
tar -C bundle -cf - rust protoc cargo/registry/index cargo/registry/cache | gzip -3 | openssl enc -aes-256-cbc -salt -pbkdf2 -iter 150000 -pass file:"$RUNNER_TEMP/k" -out offline.enc
sha256sum offline.enc wrapped.bin
du -h offline.enc
