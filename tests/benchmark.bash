#!/usr/bin/env bash

[[ ! -f dev/select-library ]] && {
  echo Please run from repo top level
  exit 1
}

library="$(bash dev/select-library zig-out cparr)" || exit 1
enable -f "$library" cparr || {
  echo "Have you run \`zig build\`?"
  exit 1
}

_test=({1..1000000})
echo bash:
time _testbash=(${_test[@]})
echo

echo cparr:
time cparr _test _testcparr
echo

[[ "${_testbash[*]}" == "${_testcparr[*]}" ]]

