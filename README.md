<p align="center">
  <a href="https://github.com/VisionEngine">
    <img src="https://raw.githubusercontent.com/VisionEngine/.github/main/assets/vision-engine.png"
         alt="Vision Engine" width="400">
  </a>
</p>

# cparr

[![CI](https://github.com/Vision940/cparr/actions/workflows/ci.yml/badge.svg)](https://github.com/Vision940/cparr/actions/workflows/ci.yml)

Bash loadable builtin written in Zig to efficiently copy indexed arrays.

`cparr` exposes bash internals with the goal of supplying a fast method to copy an array.

It uses bash internal function `array_copy()` to achieve this, with a bunch of input validation sandwiching it.

Developed to speed up base frame initialization in [gameserver](https://github.com/Vision940/gameserver).

Written in Zig because it's cool and I'm learning.

Compatible with bash 4.4 and up.

## Help Text

```bash
> help cparr
cparr: cparr [-hv] src dest
    Copy an indexed array.
        Deeply copies source array into destination.
        Preserves indices of source array.
        Creates destination if it does not exist.
        Only overwrites existing destination if it is an indexed array.
        Source array can be a nameref, but not destination.

        Options:
          -h/--help       print help
          -v/--version    print cparr version

        Exit Status:
        Returns success unless an invalid option is supplied or an error occurs.
```

## Building

To build, just run `zig build` at project root.

Building with the `-Doptimize` flag set to `fast` (default) or `small` is recommended.

## Running

Once the library is built, follow these steps to use it:

```bash
enable -f "$(bash dev/select-library zig-out cparr)" cparr
help cparr
type cparr
```

The `tests/` directory has some interesting scripts to run to test/compare `cparr` to native bash copying.

For more on enabling loadable builtins, check out the bash [manual](https://www.gnu.org/software/bash/manual/html_node/Bash-Builtins.html#index-enable) or run `help enable` in a bash shell.

