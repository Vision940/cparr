#!/usr/bin/env bash

echo Testing cparr nameref handling...

[[ ! -f dev/select-library ]] && {
  echo Please run from repo top level
  exit 1
}

library="$(bash dev/select-library zig-out cparr)" || exit 1
enable -f "$library" cparr || {
  echo "Have you run \`zig build\`?"
  exit 1
}

src=([0]=hello [5]=world)
dest=()

declare -n src_ref=src
declare -n nested_ref=src_ref
declare -n dest_ref=dest
declare -n missing_ref=nonexistent
declare -n element_ref='src[0]'

cparr src_ref dest || exit 1
cparr nested_ref dest || exit 1
cparr src_ref src || exit 1

cparr src dest_ref && exit 1
cparr missing_ref dest && exit 1
cparr element_ref dest && exit 1

echo Success!
exit 0

