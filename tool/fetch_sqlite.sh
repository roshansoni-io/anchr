#!/usr/bin/env bash
#
# Downloads the SQLite amalgamation used by package:sqlite3 and places it in
# .sqlite-amalgamation/ (gitignored, not committed).
#
# The app compiles SQLite from these sources; it never downloads prebuilt
# native libraries. Run this before `flutter build`. F-Droid runs it from the
# recipe's `prebuild:` section, where network access is allowed.
#
# Version must be >= the SQLite version bound by package:sqlite3 (3.51.0 adds
# sqlite3_db_status64, which the package's linker version script requires).
set -euo pipefail

SQLITE_VERSION="3.51.2"
SQLITE_ZIP="sqlite-amalgamation-3510200.zip"
SQLITE_URL="https://sqlite.org/2026/${SQLITE_ZIP}"
SQLITE_SHA256="6e2a845a493026bdbad0618b2b5a0cf48584faab47384480ed9f592d912f23ec"
SQLITE_DIR="${1:-.sqlite-amalgamation}"

if [ -f "$SQLITE_DIR/sqlite3.c" ] && [ -f "$SQLITE_DIR/sqlite3.h" ] \
    && grep -qF "#define SQLITE_VERSION        \"$SQLITE_VERSION\"" "$SQLITE_DIR/sqlite3.h"; then
  echo "SQLite $SQLITE_VERSION already present in $SQLITE_DIR"
  exit 0
fi

tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT

echo "Downloading $SQLITE_URL"
curl -fsSL "$SQLITE_URL" -o "$tmp/$SQLITE_ZIP"

if command -v sha256sum >/dev/null 2>&1; then
  echo "$SQLITE_SHA256  $tmp/$SQLITE_ZIP" | sha256sum -c -
else
  actual="$(shasum -a 256 "$tmp/$SQLITE_ZIP" | awk '{print $1}')"
  if [ "$actual" != "$SQLITE_SHA256" ]; then
    echo "Checksum mismatch: expected $SQLITE_SHA256, got $actual" >&2
    exit 1
  fi
fi

mkdir -p "$SQLITE_DIR"
unzip -q -o -j "$tmp/$SQLITE_ZIP" \
  "sqlite-amalgamation-*/sqlite3.c" \
  "sqlite-amalgamation-*/sqlite3.h" \
  -d "$SQLITE_DIR"

grep -qF "#define SQLITE_VERSION        \"$SQLITE_VERSION\"" "$SQLITE_DIR/sqlite3.h" || {
  echo "Unexpected SQLite version in $SQLITE_DIR/sqlite3.h" >&2
  exit 1
}

echo "SQLite $SQLITE_VERSION ready in $SQLITE_DIR"
