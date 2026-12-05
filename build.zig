//
// Adapted from https://ziglang.org/learn/build-system/#dynamic-library
//

const std = @import("std");
const zon = @import("build.zig.zon");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});

    const options = b.addOptions();
    options.addOption([]const u8, "version", "v" ++ zon.version);

    const cparr = b.addLibrary(.{
        .name = "cparr",
        .linkage = .dynamic,
        .root_module = b.createModule(.{
            .root_source_file = b.path("src/cparr.zig"),
            .target = target,
            .optimize = optimize,
            .link_libc = true,
            .pic = true,
        }),
    });
    cparr.root_module.addOptions("build_options", options);

    const bash_version = b.option(
        []const u8,
        "bash-version",
        "Target Bash version",
    ) orelse "5.3";

    const names = [_][]const u8{
        "cparr",
        "cparr-" ++ zon.version,
        b.fmt("cparr-bash{s}", .{ bash_version }),
        b.fmt("cparr-{s}-bash{s}", .{ zon.version, bash_version }),
    };

    for (names) |name| {
        const install = b.addInstallLibFile(cparr.getEmittedBin(), name);
        b.getInstallStep().dependOn(&install.step);
    }
}

