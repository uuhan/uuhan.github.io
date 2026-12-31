//! Publication policy for the blog. Each source bundle is one edition;
//! neither the previous output directory nor Git history is an input.
const std = @import("std");
const zite = @import("zite");
const String = []const u8;
const Allocator = std.mem.Allocator;
const fmt = std.fmt.allocPrint;

const Edition = struct {
    post: zite.Post,
    number: u32,
    author: String,
    draft: bool,
    // The original post keeps the unversioned route for the latest edition.
    directory: String,
    url: String,

    fn before(_: void, a: Edition, b: Edition) bool {
        return a.number < b.number;
    }
};

pub const Papers = struct {
    groups: std.array_hash_map.String(std.ArrayList(Edition)) = .empty,

    pub fn add(self: *Papers, arena: Allocator, post: zite.Post, draft: bool) !void {
        const ctx = post.context;
        errdefer |err| report(ctx.source.?, err);
        const doc: zite.Document = .{ .fields = ctx.fields, .body = ctx.body };
        const slug = doc.get("slug") orelse return error.MissingPaperSlug;
        if (!std.mem.eql(u8, std.fs.path.basename(ctx.source.?), "index.md") or
            post.path.len != slug.len + "/index.html".len) return error.ExpectedPaperBundle;
        if (ctx.title.len == 0) return error.MissingPaperTitle;
        const author = doc.get("author") orelse return error.MissingPaperAuthor;
        if (author.len == 0) return error.MissingPaperAuthor;
        if (post.iso_date.len == 0 or doc.get("date") == null) return error.MissingPaperDate;
        const raw = doc.get("version") orelse return error.MissingPaperVersion;
        if (raw.len == 0 or raw[0] == '0') return error.InvalidPaperVersion;
        for (raw) |c| if (!std.ascii.isDigit(c)) return error.InvalidPaperVersion;
        const number = std.fmt.parseInt(u32, raw, 10) catch return error.InvalidPaperVersion;
        const entry = try self.groups.getOrPut(arena, slug);
        if (!entry.found_existing) entry.value_ptr.* = .empty;
        try entry.value_ptr.append(arena, .{
            .post = post,
            .number = number,
            .author = author,
            .draft = draft,
            .directory = try fmt(arena, "{s}/v{d}/", .{ slug, number }),
            .url = try fmt(arena, "{s}v{d}/", .{ ctx.url[0 .. ctx.url.len - "index.html".len], number }),
        });
    }

    pub fn render(self: Papers, site: *zite.Site, source_dir: String, origin: String, catalog: *std.ArrayList(zite.Context)) !void {
        for (self.groups.keys(), self.groups.values()) |slug, group| {
            const editions = group.items;
            std.mem.sort(Edition, editions, {}, Edition.before);
            for (editions, 0..) |edition, i| {
                errdefer |err| report(edition.post.context.source.?, err);
                if (i > 0 and editions[i - 1].number == edition.number) return error.DuplicatePaperVersion;
                if (edition.number != i + 1) return error.MissingPaperVersion;
                if (i > 0 and std.mem.lessThan(u8, edition.post.iso_date, editions[i - 1].post.iso_date))
                    return error.PaperDateOutOfOrder;
            }
            for (editions) |edition| {
                const ctx = try renderEdition(site, source_dir, origin, slug, editions, edition);
                if (edition.number == editions.len) {
                    // A real second rendering, not a redirect: relative images,
                    // old bookmarks and fragments still work at the base URL.
                    try site.copyBundleAssets(source_dir, edition.post);
                    try site.render(edition.post.path, "templates/study.html", ctx);
                    try catalog.append(site.arena, ctx);
                }
            }
        }
    }
};

fn report(source: String, err: anyerror) void {
    if (!@import("builtin").is_test) std.log.err("{s}: {s}", .{ source, @errorName(err) });
}

fn renderEdition(site: *zite.Site, source_dir: String, origin: String, slug: String, editions: []const Edition, edition: Edition) !zite.Context {
    const a = site.arena;
    var post = edition.post;
    post.path = try std.mem.concat(a, u8, &.{ edition.directory, "index.html" });
    try site.copyBundleAssets(source_dir, post);
    const permalink = try std.mem.concat(a, u8, &.{ origin, edition.url });
    const bib = try std.mem.concat(a, u8, &.{ edition.directory, "cite.bib" });
    try site.write(bib, try citation(a, slug, edition, permalink));
    const pdf = try std.mem.concat(a, u8, &.{ edition.directory, "paper.pdf" });

    // Only a file copied from this edition can supply the optional reader.
    // The template escapes the JSON as text, so file:// needs no fetch.
    const proofs = try std.mem.concat(a, u8, &.{ edition.directory, "proofs.json" });
    const proof_data = if (site.outputs.get(proofs)) |source| try site.read(source) else "";

    const links = try a.alloc(zite.Context, editions.len);
    for (editions, links) |item, *link| {
        link.* = .{
            .title = try fmt(a, "v{d}", .{item.number}),
            .url = item.url,
            .date = item.post.iso_date,
            .fields = try a.dupe(zite.Field, &.{
                .{ "selected", if (item.number == edition.number) "yes" else "" },
                .{ "unpublished", if (item.draft) "yes" else "" },
            }),
        };
    }
    var ctx = post.context;
    ctx.lists = try a.dupe(zite.List, &.{.{ .name = "editions", .items = links }});
    ctx.fields = try std.mem.concat(a, zite.Field, &.{ &.{
        .{ "edition", try fmt(a, "v{d}", .{edition.number}) },
        .{ "firstDate", editions[0].post.iso_date },
        .{ "firstDraft", if (editions[0].draft) "yes" else "" },
        .{ "editionDate", post.iso_date },
        .{ "revised", if (edition.number > 1) "yes" else "" },
        .{ "latestUrl", if (edition.number < editions.len) ctx.url else "" },
        .{ "editionRoot", edition.url },
        .{ "permalink", permalink },
        .{ "hasPdf", if (site.outputs.contains(pdf)) "yes" else "" },
        .{ "proofData", proof_data },
    }, ctx.fields });
    try site.render(post.path, "templates/study.html", ctx);
    return ctx;
}

// A reversible key derived from the entire slug, not a mutable title or date.
fn citation(arena: Allocator, slug: String, ed: Edition, url: String) !String {
    var buf: std.Io.Writer.Allocating = .init(arena);
    const w = &buf.writer;
    try w.writeAll("@misc{");
    for (slug) |c| {
        if (std.ascii.isAlphanumeric(c) or c == '-' or c == '.') {
            try w.writeByte(c);
        } else if (c == '/') {
            try w.writeByte(':');
        } else try w.print("_{x:0>2}", .{c});
    }
    try w.print(":v{d},\n  author = {{", .{ed.number});
    try writeText(w, ed.author);
    try w.writeAll("},\n  title = {{");
    try writeText(w, ed.post.context.title);
    try w.writeAll("}},\n");
    try w.print("  year = {{{s}}},\n  date = {{{s}}},\n", .{ ed.post.iso_date[0..4], ed.post.iso_date });
    try w.print("  version = {{{d}}},\n  note = {{{s}v{d}}},\n", .{ ed.number, if (ed.draft) "Draft " else "Version ", ed.number });
    try w.print("  url = {{{s}}}\n}}\n", .{url});
    return buf.written();
}

fn writeText(w: *std.Io.Writer, text: String) !void {
    for (text) |c| {
        if (std.mem.findScalar(u8, "\\{}%&#$_", c) != null) try w.writeByte('\\');
        try w.writeByte(c);
    }
}
