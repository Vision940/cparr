#!/usr/bin/env bash

echo Testing cparr nameref handling...

src=([0]=hello [5]=world)
dest=()

declare -n src_ref=src
declare -n nested_ref=src_ref
declare -n dest_ref=dest
declare -n missing_ref=nonexistent
declare -n element_ref='src[0]'

toplevel="$(git rev-parse --show-toplevel 2>/dev/null)"
enable -f "${toplevel}/zig-out/lib/cparr" cparr || {
  echo "Have you run \`zig build\`?"
  exit 1
}

cparr src_ref dest || exit 1
cparr nested_ref dest || exit 1
cparr src_ref src || exit 1

cparr src dest_ref && exit 1
cparr missing_ref dest && exit 1
cparr element_ref dest && exit 1

echo Success!
exit 0

