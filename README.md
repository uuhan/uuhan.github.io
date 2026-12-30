# uuhan

This blog is built with Zig 0.16.0 and Zite. Keep the Zite checkout next to
this repository at `../zite`, as specified in `build.zig.zon`. The first
build downloads MD4C and compiles it into the generator.

## Local build

Run from the blog root:

```sh
zig build          # generate the website in _site/
zig build test     # test the blog's routing rules
zig build install  # build the standalone generator at zig-out/bin/site
```

`zig build` overwrites generated files but does not remove obsolete paths.
For a clean build, start with an empty `_site/` directory. Generated files
are not committed.

## Content and templates

- `site.zig` defines the published URLs, pages, tag cloud, archive, and Atom feed.
- `posts/` contains Markdown posts with front matter. Older posts were
  recovered from published HTML and may have formatting differences.
- `pages/` contains standalone pages; `templates/` provides their layouts.
- `assets/` and `favicon.ico` are copied verbatim.

The GitHub Pages workflow has not yet been migrated to Zite.
