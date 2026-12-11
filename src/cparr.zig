//!
//! cparr is a loadable bash builtin that deeply and quickly copies indexed arrays
//!
//! running `cparr src dest` after enabling the shared object
//!   will copy all indexes/elements of src to dest
//
// This is largely an exercise in learning zig / bash loadable builtins
// However, it has an ulterior motive of speeding up fps in the gameserver
//
// SPDX-License-Identifier: GPL-3.0-or-later
//
// /* Copyright (C) 2026 Daniel Tucker <github.com/Vision940>
//
//    This file is part of cparr.
//
//    This program is free software: you can redistribute it and/or modify
//    it under the terms of the GNU General Public License as published by
//    the Free Software Foundation, either version 3 of the License, or
//    (at your option) any later version.
//
//    This program is distributed in the hope that it will be useful,
//    but WITHOUT ANY WARRANTY; without even the implied warranty of
//    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
//    GNU General Public License for more details.
//
//    You should have received a copy of the GNU General Public License
//    along with this program. If not, see <http://www.gnu.org/licenses/>.
// */
//
// Want to make a bash builtin?
// Take a look at bash/examples/loadables/template.c
// This zig file was started from `zig translate-c template.c`
//

const std = @import("std");

const arr = @import("array.zig");
const bash = @import("bash.zig");
const bltin = @import("builtin.zig");

const build_opts = @import("build_options");


fn printVersion() c_int {
    const version_text = std.fmt.comptimePrint(
        \\cparr {s}
        \\Copyright (C) 2026 Daniel Tucker <github.com/Vision940>
        \\
        \\License GPL-3.0 or later
    , .{build_opts.version});

    const rc = std.c.printf("%s\n", version_text.ptr);
    return bltin.sh_chkwrite(
        if (rc < 0) bltin.EXECUTION_FAILURE
        else bltin.EXECUTION_SUCCESS,
    );
}

export fn cparr_builtin(list: [*c]bltin.WORD_LIST) c_int {
    if (list != null) {
        const arg = std.mem.span(list.*.word.*.word);
        if (std.mem.eql(u8, arg, "--version")) {
            return printVersion();
        }
    }

    bltin.reset_internal_getopt();

    while (true) {
        switch (bltin.internal_getopt(list, @constCast("hv"))) {
            -1 => break,
            bltin.GETOPT_HELP, 'h' => {
                bltin.builtin_help();
                return bltin.EX_USAGE;
            },
            'v' => {
                return printVersion();
            },
            else => {
                bltin.builtin_usage();
                return bltin.EX_USAGE;
            },
        }
    }

    const args = bltin.loptend;
    var iter = args;
    var arg_count: usize = 0;

    while (iter != null) : (iter = iter.*.next)
        arg_count += 1;

    // Enforce 2 args
    if (arg_count != 2) {
        bltin.builtin_usage();
        return bltin.EX_BADUSAGE;
    }

    const src_name = args.*.word.*.word;
    const dest_name = args.*.next.*.word.*.word;

    // Using legal_identifier and not valid_identifier for compat
    if (arr.legal_identifier(src_name) == 0) {
        bltin.builtin_error("%s: invalid variable name", src_name);
        return bltin.EXECUTION_FAILURE;
    }

    if (arr.legal_identifier(dest_name) == 0) {
        bltin.builtin_error("%s: invalid variable name", dest_name);
        return bltin.EXECUTION_FAILURE;
    }

    // Find src array in env
    const src = arr.find_variable(src_name) orelse {
        bltin.builtin_error("%s: variable not found", src_name);
        return bltin.EXECUTION_FAILURE;
    };

    // Source array must be indexed array
    if (!arr.array_p(src)) {
        bltin.builtin_error("%s: not an indexed array", src_name);
        return bltin.EXECUTION_FAILURE;
    }

    // Check flags on src array, don't care about readonly/namerefs
    if (src.*.dynamic_value != null or
        src.*.assign_func != null or
        (src.*.attributes & arr.att_special) != 0)
    {
        bltin.builtin_error("%s: unsupported source array", src_name);
        return bltin.EXECUTION_FAILURE;
    }

    // array_cell macro is (ARRAY *)((var)->value) in bash/variables.h
    const src_arr = arr.array_cell(src) orelse
        return bltin.EXECUTION_FAILURE;

    // Create or validate dest array variable
    const allowed_attrs = arr.att_array | arr.att_local | arr.att_invisible;
    const dest = blk: {
        if (arr.find_variable_noref(dest_name)) |existing| {
            // Exit if dest is a nameref
            if (arr.nameref_p(existing)) {
                bltin.builtin_error("%s: destination namerefs are not supported", dest_name);
                return bltin.EXECUTION_FAILURE;
            }

            // Only allow existing arrays to be overwritten
            if (!arr.array_p(existing)) {
                bltin.builtin_error("%s: destination exists and is not an indexed array", dest_name);
                return bltin.EXECUTION_FAILURE;
            }

            // Check for unsupported attributes
            if ((existing.*.attributes & ~allowed_attrs) != 0 or
                existing.*.assign_func != null or
                existing.*.dynamic_value != null or
                existing.*.exportstr != null)
            {
                bltin.builtin_error("%s: unsupported array attributes", dest_name);
                return bltin.EXECUTION_FAILURE;
            }

            // Return existing dest array (zig is awesome)
            break :blk existing;
        }

        // from bash/arrayfunc.c:
        // /* Find the array variable corresponding to NAME.  If there is no variable,
        //    create a new array variable.  If the variable exists but is not an array,
        //    convert it to an indexed array.  If FLAGS&1 is non-zero, an existing
        //    variable is checked for the readonly or noassign attribute in preparation
        //    for assignment (e.g., by the `read' builtin).  If FLAGS&2 is non-zero, we
        //    create an associative array. If FLAGS&4 is non-zero, we return noassign
        //    variables instead of NULL because the caller wants to handle them. */
        // Only needed the checks/whatnot in earlier versions of cparr, but still works
        //  to create a new indexed array if dest is non-existant
        break :blk arr.find_or_make_array_variable(dest_name, 0b1) orelse
            return bltin.EXECUTION_FAILURE;
    };

    // We better have an indexed array by now
    if (!arr.array_p(dest)) {
        bltin.builtin_error("%s: not an indexed array", dest_name);
        return bltin.EXECUTION_FAILURE;
    }

    // No-op
    if (src == dest)
        return bltin.EXECUTION_SUCCESS;

    // Get old array values for dest
    const old_arr = arr.array_cell(dest) orelse
        return bltin.EXECUTION_FAILURE;

    // Get deep copy of array
    const new_arr = arr.array_copy(src_arr) orelse
        return bltin.EXECUTION_FAILURE;

    // Set value of dest array to new array
    dest.*.value = @ptrCast(new_arr);

    // Dest array is set
    dest.*.attributes &= ~arr.att_invisible;

    // Dispose of old unused array memory
    arr.array_dispose(old_arr);

    return bltin.EXECUTION_SUCCESS;
}

export fn cparr_builtin_load(_: [*c]u8) c_int {
    if (!bash.bashVersionRange("4.4", "5.3")) {
        bltin.builtin_error("incompatible bash version");
        return 0;
    }
    return 1;
}

export fn cparr_builtin_unload(_: [*c]u8) void {}

export var cparr_doc = [_][*c]u8{
    @constCast("Copy an indexed array."),
    @constCast("    Deeply copies source array into destination."),
    @constCast("    Preserves indices of source array."),
    @constCast("    Creates destination if it does not exist."),
    @constCast("    Only overwrites existing destination if it is an indexed array."),
    @constCast("    Source array can be a nameref, but not destination."),
    @constCast(""),
    @constCast("    Options:"),
    @constCast("      -h, --help       print help"),
    @constCast("      -v, --version    print cparr version"),
    @constCast(""),
    @constCast("    Exit Status:"),
    @constCast("    Returns success unless an invalid option is supplied or an error occurs."),
    null,
};

export var cparr_struct: bltin.struct_builtin = .{
    .name = @constCast("cparr"),
    .function = cparr_builtin,
    .flags = bltin.BUILTIN_ENABLED,
    .long_doc = &cparr_doc,
    .short_doc = "cparr [-hv] src dest",
    .handle = null,
};

