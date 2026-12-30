# uuhan

This blog is built with Zig 0.16.0 and Zite 1.0.0. Keep the Zite checkout
next to this repository at `../zite`, as specified in `build.zig.zon`. The
first build downloads MD4C and compiles it into the generator.

## Local preview

Run `zig build serve` from the blog root and open <http://127.0.0.1:8000/>.
Changes to posts, templates and assets trigger a rebuild. Refresh the browser
to see them. Stop with Ctrl+C and restart after editing Zig code.

Preview includes posts marked `draft: true` and writes to `.zite/preview/`,
not `_site/`. To change the port and exclude drafts:

```sh
zig build serve -- --port 9000 --no-drafts
```

## Build and check

```sh
zig build          # generate the published site in _site/ without drafts
zig build watch    # rebuild _site/ on changes without an HTTP server
zig build check    # check links, assets and anchors in a fresh build
zig build clean    # remove tracked build and preview outputs
zig build test     # test the blog's routing rules
zig build install  # build the standalone generator at zig-out/bin/site
```

Zite tracks generated paths in `.zite/` and removes obsolete outputs after
a successful build. Keep `.zite/` until after cleaning. Files from before
this migration are not tracked until Zite writes them.

## Deploy to GitHub Pages

From the blog root, with Git configured for commits and push access to `origin`:

```sh
zig build check    # optional local validation, no push
zig build deploy   # build locally and push the static site to origin/gh-pages
```

Only `deploy` pushes. It uses the current working files (including local edits),
excludes drafts, adds `.nojekyll` and publishes a fresh snapshot, not `_site/`.
It keeps the source branch and index intact, skips unchanged releases and never
force-pushes. The entire `gh-pages` tree is generated; put any required files
such as a custom domain's `CNAME` in the `deploy` callback in `site.zig`.

After the first push, set **Settings → Pages → Build and deployment → Source**
to **Deploy from a branch**, then select **gh-pages** and **/(root)**. The
command does not change these settings or require Zite on the server.

## Content and templates

- `site.zig` defines the published URLs, pages, tag cloud, archive, and Atom feed.
- `posts/` contains Markdown posts with front matter. Older posts were
  recovered from published HTML and may have formatting differences.
- `pages/` contains standalone pages; `templates/` provides their layouts.
- `assets/` and `favicon.ico` are copied verbatim.
