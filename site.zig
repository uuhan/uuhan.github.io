const std = @import("std");
const zite = @import("zite");

const blog_title = "数字人生";
const author = "MinHui, Xu";
const email = "xuminhui_jia@126.com";

pub fn main(init: std.process.Init) !void {
    try zite.runWithDeploy(init, build, deploy);
}

fn deploy(release: zite.Deploy) !void {
    try release.site.write(".nojekyll", "");
    try release.git(.{ .remote = "origin", .branch = "gh-pages" });
}

pub fn build(site: *zite.Site) !void {
    site.layout = "templates/default.html";
    site.fields = &.{
        .{ "siteTitle", "凝聚层的上同调" },
        .{ "blogTitle", blog_title },
        .{ "authorName", author },
        .{ "authorEmail", email },
    };
    try site.copyTree("assets");
    try site.copyFile("favicon.ico");

    const blog = try site.loadBlog("posts", postRoute, "tags/{s}/index.html");
    for (blog.posts) |post| {
        try site.render(post.path, "templates/post.html", post.context);
    }

    const about = try site.document("pages/about.md");
    try site.render("about.html", "templates/page.html", .{
        .title = about.get("title") orelse return error.MissingTitle,
        .body = about.body,
    });
    try site.render("ball-wasm-lite.html", "templates/page.html", .{
        .title = "ball wasm-lite 测试",
        .body = try site.read("pages/ball-wasm-lite.html"),
    });

    const cloud = try zite.tagCloud(site.arena, blog.tags, 80, 200);
    for (blog.tags) |tag| {
        try site.render(tag.path, "templates/tag.html", .{
            .title = try std.fmt.allocPrint(site.arena, "文章分类: {s}", .{tag.name}),
            .posts = tag.posts,
        });
    }
    try site.render("tags/index.html", "templates/tags.html", .{ .title = "分类", .tagcloud = cloud });
    try site.render("archive.html", "templates/archive.html", .{ .title = "归档", .posts = blog.posts });
    try site.render("index.html", "templates/index.html", .{ .title = "主页", .posts = blog.posts, .tagcloud = cloud });
    try site.renderAtom("atom.xml", blog.posts[0..@min(blog.posts.len, 10)], .{
        .root = "https://blog.uuhan.me",
        .title = blog_title,
        .description = "This is uuhan's post on his blog.",
        .author = author,
        .email = email,
        // Keep published entry IDs stable for existing feed readers.
        .id_prefix = "../../../",
    });
}

fn postRoute(arena: std.mem.Allocator, stem: []const u8) ![]const u8 {
    var parts = std.mem.splitScalar(u8, stem, '-');
    const year = parts.first();
    if (parts.next()) |month| {
        if (parts.next()) |day| {
            const slug = parts.rest();
            if (slug.len != 0) return std.fmt.allocPrint(arena, "{s}/{s}/{s}/{s}.html", .{ year, month, day, slug });
        }
    }
    return std.fmt.allocPrint(arena, "{s}.html", .{stem});
}

test "post routes preserve hyphens in the slug and allow undated filenames" {
    var pool = std.heap.ArenaAllocator.init(std.testing.allocator);
    defer pool.deinit();
    const a = pool.allocator();
    try std.testing.expectEqualStrings("2026/05/25/ball-wasm-lite.html", try postRoute(a, "2026-05-25-ball-wasm-lite"));
    try std.testing.expectEqualStrings("intro.html", try postRoute(a, "intro"));
}
