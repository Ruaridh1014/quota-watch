# Shared by build.command and test.command. No downloads or package registry required.
export PATH="$PATH:$HOME/.cargo/bin"
if ! command -v cargo >/dev/null || ! command -v rustc >/dev/null; then
  echo "编译需要 Apple 芯片版 Rust 和 Cargo。已编译的应用可以直接打开。" >&2
  exit 1
fi
export CARGO_TARGET_DIR="$PWD/build/Rust"
export CARGO_HOME="$PWD/build/CargoHome"
export MACOSX_DEPLOYMENT_TARGET=13.0
cargo build --release --offline --locked --manifest-path Core/Cargo.toml
rustflags=(-import-objc-header "$PWD/Core/Calendar.h" "$CARGO_TARGET_DIR/release/libreset_calendar_core.a" -Xlinker -dead_strip)
