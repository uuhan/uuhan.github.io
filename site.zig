const std = @import("std");
const zite = @import("zite");

const Papers = @import("papers.zig").Papers;

const origin = "https://blog.uuhan.me";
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
        .root = origin,
        .title = blog_title,
        .description = "This is uuhan's post on his blog.",
        .author = author,
        .email = email,
        // Keep published entry IDs stable for existing feed readers.
        .id_prefix = "../../../",
    });

    try buildScholar(site, "studies");
}

fn buildScholar(site: *zite.Site, directory: []const u8) !void {
    const arena = site.arena;
    const options = site.markdown_options;
    defer site.markdown_options = options;
    site.markdown_options = .{ .math = true, .toc = true, .footnotes = true };
    const works = try site.readCollection(directory, .{
        .recursive = true,
        .bundles = true,
        .sort = .source,
        .bibliography = .{ .path = try std.fs.path.join(arena, &.{ directory, "references.bib" }), .heading = "参考文献" },
        .statements = .{ .definition = "定义", .proposition = "命题", .theorem = "定理", .lemma = "引理", .axiom = "公理", .corollary = "推论", .proof = "证明。" },
    });

    const layout = site.layout;
    defer site.layout = layout;
    site.layout = "templates/academic.html";
    var notes: std.ArrayList(zite.Context) = .empty;
    var papers: std.ArrayList(zite.Context) = .empty;
    var versions: Papers = .{};
    for (works.posts) |*post| {
        const ctx = &post.context;
        const doc: zite.Document = .{ .fields = ctx.fields, .body = ctx.body };
        const meta = doc.metadata(struct { kind: ?enum { note, paper } = null, draft: bool = false }) catch |err| {
            std.log.err("{s}: invalid academic metadata", .{ctx.source.?});
            return err;
        };
        if (ctx.series.len != 0 and meta.kind != null) {
            std.log.err("{s}: use either series for a chapter or kind for a standalone work", .{ctx.source.?});
            return error.AmbiguousPublication;
        }
        const is_paper = meta.kind == .paper;
        ctx.fields = try std.mem.concat(arena, zite.Field, &.{ &.{
            .{ "category", if (ctx.series.len != 0) ctx.series else if (is_paper) "正式文章" else "学术札记" },
            .{ "paper", if (is_paper) "yes" else "" },
            .{ "edition", "" },
            .{ "unpublished", if (meta.draft) "yes" else "" },
        }, ctx.fields });
        if (is_paper and doc.get("version") != null) {
            try versions.add(arena, post.*, meta.draft);
            continue;
        }
        try site.copyBundleAssets(directory, post.*);
        if (ctx.series.len != 0) continue;
        const list = if (is_paper) &papers else &notes;
        try list.append(arena, ctx.*);
        try site.render(post.path, "templates/study.html", ctx.*);
    }

    try versions.render(site, directory, origin, &papers);
    const books = try works.series(arena);
    const contents = try arena.alloc(zite.Context, books.len);
    for (books, contents) |book, *entry| {
        entry.* = .{ .title = book.name, .posts = book.posts };
        try renderChapters(site, book.posts);
    }
    try site.render("studies/index.html", "templates/studies.html", .{
        .title = "研习与文章",
        .lists = &.{
            .{ .name = "books", .items = contents },
            .{ .name = "notes", .items = notes.items },
            .{ .name = "papers", .items = papers.items },
        },
    });
}

fn renderChapters(site: *zite.Site, chapters: []const zite.Post) !void {
    for (chapters, 0..) |chapter, i| {
        const previous: zite.Context = if (i == 0) .{} else chapters[i - 1].context;
        const next: zite.Context = if (i + 1 == chapters.len) .{} else chapters[i + 1].context;
        var ctx = chapter.context;
        ctx.posts = chapters;
        ctx.fields = try std.mem.concat(site.arena, zite.Field, &.{ &.{
            .{ "chapter", try std.fmt.allocPrint(site.arena, "{d}", .{i + 1}) },
            .{ "previous", previous.url },
            .{ "previousTitle", previous.title },
            .{ "next", next.url },
            .{ "nextTitle", next.title },
        }, ctx.fields });
        try site.render(chapter.path, "templates/study.html", ctx);
    }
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

test "study chapters use source order and stable links; drafts never leak into the reader or index" {
    const testing = std.testing;
    const io = testing.io;
    var pool = std.heap.ArenaAllocator.init(testing.allocator);
    defer pool.deinit();
    const a = pool.allocator();
    var tmp = testing.tmpDir(.{});
    defer tmp.cleanup();
    // Deliberately put the slugs in the opposite order to the chapter folders.
    const files = .{
        .{ "book/references.bib", "@book{source, title={Example}} @book{other, title={Draft only}}" },
        .{ "book/01/index.md", "---\ntitle: First\nseries: Topology\nslug: notes/z\n---\n## Covers\n\n::: lemma finite Cover\n$x < y$ @cite(source, §1)\n:::\n" },
        .{ "book/02/index.md", "---\ntitle: Second\nseries: Topology\nslug: notes/a\n---\nSee @ref(finite)." },
        .{ "book/03/index.md", "---\ntitle: Unpublished\nseries: Topology\nslug: notes/private\ndraft: true\n---\n[Sketch](sketch.svg) @cite(other)" },
        .{ "book/03/sketch.svg", "<svg/>" },
        .{ "book/notes/index.md", "---\ntitle: Observation\nkind: note\nslug: notes/item\n---\n::: lemma finite\nNote\n:::" },
        .{ "book/papers/index.md", "---\ntitle: Article\nkind: paper\nslug: papers/item\nabstract: A & B\nkeywords: Topology\n---\n::: lemma finite\nArticle\n:::" },
    };
    inline for (files) |file| {
        try tmp.dir.createDirPath(io, std.fs.path.dirname(file[0]).?);
        try tmp.dir.writeFile(io, .{ .sub_path = file[0], .data = file[1] });
    }
    const directory = try tmp.dir.realPathFileAlloc(io, "book", a);
    const root = try tmp.dir.realPathFileAlloc(io, ".", a);
    for ([_]bool{ false, true }) |preview| {
        var site: zite.Site = .{
            .io = io,
            .arena = a,
            .output = try std.fs.path.join(a, &.{ root, if (preview) "preview" else "release" }),
            .fields = &.{.{ "blogTitle", blog_title }},
            .include_drafts = preview,
        };
        try buildScholar(&site, directory);
        const first = try site.read(try std.fs.path.join(a, &.{ site.output, "notes/z/index.html" }));
        try testing.expect(std.mem.find(u8, first, "<x-equation>x &lt; y</x-equation>") != null);
        try testing.expect(std.mem.find(u8, first, "rel=\"next\" href=\"../../notes/a/index.html\"") != null);
        try testing.expect(std.mem.find(u8, first, "[1, §1]</a>") != null);
        try testing.expect(std.mem.find(u8, first, "<h2>参考文献</h2>") != null);
        try testing.expect(std.mem.find(u8, first, "<cite>Example</cite>") != null);
        try testing.expect(std.mem.find(u8, first, "Draft only") == null);
        try testing.expect(!site.outputs.contains("studies/references.bib"));
        try testing.expectEqual(preview, std.mem.find(u8, first, "Unpublished") != null);
        try testing.expectEqual(preview, site.outputs.contains("notes/private/index.html"));
        try testing.expectEqual(preview, site.outputs.contains("notes/private/sketch.svg"));
        const second = try site.read(try std.fs.path.join(a, &.{ site.output, "notes/a/index.html" }));
        try testing.expect(std.mem.find(u8, second, "href=\"../../notes/z/index.html#finite\">引理 1.1") != null);
        try testing.expect(std.mem.find(u8, second, "参考文献") == null);
        const index = try site.read(try std.fs.path.join(a, &.{ site.output, "studies/index.html" }));
        try testing.expectEqual(preview, std.mem.find(u8, index, "Unpublished") != null);
        for ([_][]const u8{ "notes/item/index.html", "papers/item/index.html" }) |path| {
            try testing.expect(std.mem.find(u8, index, path) != null);
            const page = try site.read(try std.fs.path.join(a, &.{ site.output, path }));
            try testing.expect(std.mem.find(u8, page, "<strong>引理 1</strong>") != null);
            try testing.expectEqual(std.mem.startsWith(u8, path, "papers/"), std.mem.find(u8, page, "A &amp; B") != null);
        }
    }
}

fn readOutput(site: *const zite.Site, path: []const u8) ![]const u8 {
    return site.read(try std.fs.path.join(site.arena, &.{ site.output, path }));
}

test "each paper edition owns its text, citations, PDF and assets; only the latest visible edition is listed" {
    const t = std.testing;
    var pool = std.heap.ArenaAllocator.init(t.allocator);
    defer pool.deinit();
    const a = pool.allocator();
    var tmp = t.tmpDir(.{});
    defer tmp.cleanup();
    const header = "---\nkind: paper\nslug: papers/result\nauthor: A & B\n";
    const proof_data =
        \\{"slug":"papers/result","version":2,"nodes":[{"id":"same","dependsOn":[],"proof":"a & b </template><b> $x$"}]}
    ;
    const proof = "\n---\n::: theorem same\nStatement\n:::\n\nSee @ref(same) and [data](data/a.txt).";
    const files = .{
        .{ "papers/references.bib", "" },
        .{ "papers/z/index.md", header ++ "title: The {old} 100% result\nversion: 1\ndate: 2024-01-01" ++ proof },
        .{ "papers/z/paper.pdf", "%PDF-v1" },
        .{ "papers/z/data/a.txt", "one" },
        .{ "papers/a/index.md", header ++ "title: Next\nversion: 2\ndate: 2025-02-02" ++ proof },
        .{ "papers/a/data/a.txt", "two" },
        .{ "papers/a/proofs.json", proof_data },
        .{ "papers/b/index.md", header ++ "title: Future\nversion: 3\ndraft: true\ndate: 2026-03-03" ++ proof },
        .{ "papers/b/data/a.txt", "three" },
        .{ "papers/b/proofs.json", "draft-only" },
        .{ "papers/b/paper.pdf", "%PDF-draft" },
        .{ "papers/b/.private", "never copy" },
        .{ "reader/reader.md", "---\ntitle: Cite the original\n---\nSee @cite(papers:result:v1)." },
    };
    inline for (files) |file| {
        try tmp.dir.createDirPath(t.io, std.fs.path.dirname(file[0]).?);
        try tmp.dir.writeFile(t.io, .{ .sub_path = file[0], .data = file[1] });
    }
    const root = try tmp.dir.realPathFileAlloc(t.io, ".", a);
    const source = try tmp.dir.realPathFileAlloc(t.io, "papers", a);
    for ([_]bool{ false, true }) |preview| {
        var site: zite.Site = .{
            .arena = a,
            .io = t.io,
            .output = try std.fs.path.join(a, &.{ root, if (preview) "preview" else "site" }),
            .include_drafts = preview,
            .fields = &.{.{ "blogTitle", blog_title }},
        };
        try buildScholar(&site, source);
        const latest = try readOutput(&site, "papers/result/index.html");
        const v1 = try readOutput(&site, "papers/result/v1/index.html");
        const v2 = try readOutput(&site, "papers/result/v2/index.html");
        const list = try readOutput(&site, "studies/index.html");
        const title = if (preview) "Future" else "Next";
        try t.expectEqual(1, std.mem.count(u8, list, "papers/result/"));
        try t.expect(std.mem.find(u8, list, title) != null);
        try t.expect(std.mem.find(u8, latest, title) != null);
        try t.expect(std.mem.find(u8, latest, if (preview) "/v3/cite.bib" else "/v2/cite.bib") != null);
        try t.expect(std.mem.find(u8, v1, "查看最新版") != null);
        try t.expect(std.mem.find(u8, v1, "v1/paper.pdf") != null);
        try t.expect(std.mem.find(u8, v2, "paper.pdf") == null);
        try t.expect(std.mem.find(u8, v2, "首发 <time datetime=\"2024-01-01\"") != null);
        try t.expect(std.mem.find(u8, v2, "修订 <time datetime=\"2025-02-02\"") != null);
        try t.expect(std.mem.find(u8, v2, "href=\"#same\">定理 1</a>") != null);
        try t.expectEqualStrings("one", try readOutput(&site, "papers/result/v1/data/a.txt"));
        try t.expectEqualStrings("two", try readOutput(&site, "papers/result/v2/data/a.txt"));
        try t.expect(std.mem.find(u8, v1, "proofs.js") == null);
        try t.expect(std.mem.find(u8, v1, "data-paper-proofs") == null);
        try t.expect(std.mem.find(u8, v2, "proofs.js") != null);
        try t.expect(std.mem.find(u8, v2, "data-paper-proofs data-slug=\"papers/result\" data-version=\"2\"") != null);
        try t.expect(std.mem.find(u8, v2, "a &amp; b &lt;/template&gt;&lt;b&gt; $x$") != null);
        try t.expect(std.mem.find(u8, v2, "draft-only") == null);
        try t.expectEqual(preview, std.mem.find(u8, latest, "draft-only") != null);
        try t.expectEqual(!preview, std.mem.find(u8, latest, "a &amp; b") != null);
        try t.expectEqualStrings(proof_data, try readOutput(&site, "papers/result/v2/proofs.json"));
        try t.expectEqualStrings(if (preview) "draft-only" else proof_data, try readOutput(&site, "papers/result/proofs.json"));
        try t.expectEqualStrings(if (preview) "three" else "two", try readOutput(&site, "papers/result/data/a.txt"));
        try t.expectEqualStrings("%PDF-v1", try readOutput(&site, "papers/result/v1/paper.pdf"));
        for ([_][]const u8{ "index.html", "cite.bib", "data/a.txt", "paper.pdf", "proofs.json" }) |name| {
            try t.expectEqual(preview, site.outputs.contains(try std.mem.concat(a, u8, &.{ "papers/result/v3/", name })));
        }
        try t.expect(!site.outputs.contains("papers/result/v3/.private"));
        try t.expectEqual(preview, site.outputs.contains("papers/result/paper.pdf"));
        try t.expectEqual(preview, std.mem.find(u8, v1, "v3/") != null);
        try t.expectEqual(preview, std.mem.find(u8, latest, "草稿预览") != null);
        const bib = try readOutput(&site, "papers/result/v2/cite.bib");
        try t.expect(std.mem.find(u8, bib, "year = {2025}") != null);
        try t.expect(std.mem.find(u8, bib, "url = {https://blog.uuhan.me/papers/result/v2/}") != null);
        // A downloadable entry can itself be cited in another collection.
        const reader = try site.readCollection(try tmp.dir.realPathFileAlloc(t.io, "reader", a), .{
            .bibliography = .{ .path = try std.fs.path.join(a, &.{ site.output, "papers/result/v1/cite.bib" }) },
        });
        try t.expect(std.mem.find(u8, reader.posts[0].context.body, "A &amp; B. <cite>The {old} 100% result</cite>") != null);
    }
}

test "versioned papers require valid, consecutive editions and chronological dates" {
    const t = std.testing;
    var pool = std.heap.ArenaAllocator.init(t.allocator);
    defer pool.deinit();
    const a = pool.allocator();
    var tmp = t.tmpDir(.{});
    defer tmp.cleanup();
    const root = try tmp.dir.realPathFileAlloc(t.io, ".", a);
    var site: zite.Site = .{ .arena = a, .io = t.io, .output = try std.fs.path.join(a, &.{ root, "out" }) };
    try tmp.dir.writeFile(t.io, .{ .sub_path = "references.bib", .data = "" });
    try tmp.dir.createDirPath(t.io, "one");
    try tmp.dir.createDirPath(t.io, "two");
    const header = "---\ntitle: Test\nkind: paper\nslug: papers/a\n";
    const body = "\n---\nHello";
    try tmp.dir.writeFile(t.io, .{ .sub_path = "one/index.md", .data = header ++ "author: A\ndate: 2026-01-01\nversion: 1" ++ body });
    const cases = .{
        .{ "version: 1\nauthor: B\ndate: 2026-01-02", error.DuplicatePaperVersion },
        .{ "version: 3\nauthor: B\ndate: 2026-01-02", error.MissingPaperVersion },
        .{ "version: 2\nauthor: B\ndate: 2025-12-31", error.PaperDateOutOfOrder },
        .{ "version: 02\nauthor: B\ndate: 2026-01-02", error.InvalidPaperVersion },
        .{ "version: 0\nauthor: B\ndate: 2026-01-02", error.InvalidPaperVersion },
        .{ "version: 2\ndate: 2026-01-02", error.MissingPaperAuthor },
        .{ "version: 2\nauthor: B", error.MissingPaperDate },
    };
    inline for (cases) |case| {
        try tmp.dir.writeFile(t.io, .{ .sub_path = "two/index.md", .data = header ++ case[0] ++ body });
        try t.expectError(case[1], buildScholar(&site, root));
        try t.expectEqual(0, site.outputs.count());
    }
}
