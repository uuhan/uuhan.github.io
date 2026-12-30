const std = @import("std");

pub fn build(b: *std.Build) void {
    const target = b.standardTargetOptions(.{});
    const optimize = b.standardOptimizeOption(.{});
    const zite = b.dependency("zite", .{ .target = target, .optimize = optimize });
    const site = b.createModule(.{
        .root_source_file = b.path("site.zig"),
        .target = target,
        .optimize = optimize,
        .imports = &.{.{ .name = "zite", .module = zite.module("zite") }},
    });
    const exe = b.addExecutable(.{ .name = "site", .root_module = site });
    b.installArtifact(exe);

    const generate = b.step("site", "Generate the website in _site");
    const run = b.addRunArtifact(exe);
    run.setCwd(b.path("."));
    generate.dependOn(&run.step);
    b.default_step = generate;

    const tests = b.addTest(.{ .root_module = site });
    b.step("test", "Test site rules").dependOn(&b.addRunArtifact(tests).step);
}
