#!/usr/bin/env bash

_test=({1..1000000})
echo bash:
time _testbash=(${_test[@]})
echo

toplevel="$(git rev-parse --show-toplevel 2>/dev/null)"
enable -f "${toplevel}/zig-out/lib/cparr" cparr || {
  echo "Have you run \`zig build\`?"
  exit 1
}

echo cparr:
time cparr _test _testcparr
echo

[[ "${_testbash[*]}" == "${_testcparr[*]}" ]]

