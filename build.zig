const std = @import("std");
const zite = @import("zite");

pub fn build(b: *std.Build) void {
    const dep = b.dependency("zite", .{
        .target = b.standardTargetOptions(.{}),
        .optimize = b.standardOptimizeOption(.{}),
    });
    const site = zite.addSite(b, dep.module("zite"), b.path("."));

    const tests = b.addTest(.{ .root_module = site.root_module });
    b.step("test", "Test site rules").dependOn(&b.addRunArtifact(tests).step);
}
