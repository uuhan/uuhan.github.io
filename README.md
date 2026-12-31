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
zig build test     # test routes, navigation, citations, editions and drafts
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

## Academic writing

Run `zig build serve` and open [研习与文章](http://127.0.0.1:8000/studies/).
The catalog, chapters and standalone works are separate from the blog and Atom
feed. Examples:

| Work | Front matter | Local preview |
| --- | --- | --- |
| Chapters | The same `series` on every chapter; omit `kind` | [点集拓扑研习笔记](http://127.0.0.1:8000/studies/topology/) |
| Standalone note | `kind: note` (default without a series) | [收敛序列与极限](http://127.0.0.1:8000/notes/sequence/) (draft) |
| Article | `kind: paper` with optional `author`, `date`, `abstract`, `keywords` | [连续双射与同胚](http://127.0.0.1:8000/papers/compact-bijection/) (draft) |

Put each work or chapter in its own folder under `studies/` with an `index.md`
and any associated files. A folder with `index.md` is a leaf; do not put an
`index.md` in a parent that groups chapters. Number the source folders `01-…`,
`02-…` for reading order and keep the site-relative `slug` stable. For example,
`studies/notes/example/index.md` could contain:

```markdown
---
title: 有限集是紧的
slug: notes/finite-sets
kind: note
draft: true
---

::: proposition finite 有限集的紧致性
任意拓扑空间中的有限子集都是紧的。
:::

::: proof
对集合中每个点，从给定的开覆盖里选一个包含它的开集即可。
:::

@ref(finite) 不要求空间是 Hausdorff 的。
```

Use `::: definition`, `::: proposition`, `::: lemma`, `::: theorem`,
`::: axiom` or `::: corollary` with a stable ID and optional title. `::: proof` is unnumbered. `@ref(id)` resolves
within one series or one standalone work. Both labels and links are generated
at build time; don't hard-code “定理 1.3”. Check the release with `zig build check`
and `zig build serve -- --no-drafts` before deploying.

`draft: true` excludes a page and its own bundle attachments from the release
and catalog. Private files in `assets/` or a public bundle get copied even if
never linked. Draft filtering does not hide files committed to the source repo.

Use `$...$` or `$$...$$` for math. Only academic reading pages load the local
[KaTeX 0.16.47](https://github.com/KaTeX/KaTeX/releases/tag/v0.16.47) distribution
([MIT](assets/katex/LICENSE), minified JS and CSS with WOFF2 fonts only).
No CDN, Node.js or TeX installation is needed to build the blog.

### Publishing and revising a paper

A `kind: paper` without `version` still works as a single page. For a citable
edition, use one **complete bundle per version**. For example, the two draft
editions of [连续双射与同胚](http://127.0.0.1:8000/papers/compact-bijection/)
are laid out as follows. The grouping directory has no `index.md`.

```text
studies/papers/homeomorphism/
  v1/index.md
  v2/index.md
```

```markdown
---
title: 紧空间上的连续双射何时是同胚？
kind: paper
slug: papers/compact-bijection
version: 2
date: 2026-12-15
author: 写作示例
draft: true
---
```

- Start at `version: 1`. Use the same explicit `slug` for every edition.
  Give each its own title, author and `date` (`YYYY-MM-DD`). The first edition
  supplies the initial date; each later date is that edition's revision date.
  Version numbers must be consecutive positive integers, without leading zeros.
  A revision may share the previous date but cannot predate it.
  Ordering uses the version number, not directory names or Git history.
- To revise, copy the last bundle to a new sibling directory, set `draft: true`,
  increment `version`, update `date` and edit **only the new copy**. Keep the
  old sources and attachments under version control. For an existing single
  page, move its whole bundle under `v1/` first, retaining its original slug.
- Use relative paths for this edition's figures and attachments. An optional
  `paper.pdf` next to `index.md` enables the PDF download. Otherwise use **打印**
  to save a PDF in the browser. The build does not generate PDFs. Reserve
  `cite.bib` for the generated BibTeX entry.
- **Optional proofs from Conus**: in **导出论文**, choose **附带证明与蓝图**
  and review the selected blocks in **文件与书目**. Direct export puts
  `proofs.json` beside that edition's `index.md`. When unpacking a ZIP, keep
  them together. For a new edition, export a new attachment or leave it out.
  The JSON is public, including code comments. The reader uses the article's
  `:::` IDs and shows only the selected blueprint connections, proofs, Lean
  source and available check summaries. These are past checks, not a check of
  the whole article. No attachment or special syntax is needed for ordinary
  articles. The article remains readable without JavaScript.
- The catalog lists the paper once. `/papers/compact-bijection/` shows the
  latest visible edition, with another copy of its assets for existing relative
  links. Each edition has a fixed URL, e.g. `/papers/compact-bijection/v1/`.
  **引用本文**, printouts and `v1/cite.bib` point to that specific edition,
  not the moving latest page.
- `zig build serve` includes draft editions for review; the sample dates are
  illustrative. Remove `draft: true` only in a version ready for publication.
  `zig build check` and `zig build serve -- --no-drafts` exclude draft pages,
  downloads and attachments. A draft revision does not replace the public page.

Edition URLs depend on retaining their source bundles, not a stored build
history. Editing an old bundle changes that edition. Templates, CSS and
`studies/references.bib` remain shared: for a different edition of a cited
book, add a new key rather than repurposing a published one.

### Citing sources

Keep shared, publication-ready UTF-8 BibTeX entries in
[`studies/references.bib`](studies/references.bib), outside individual bundles.
Add a unique key and at least a `title`. Use braces or double quotes for text,
bare numbers for years or editions, and Unicode instead of TeX commands.
For example, cite the existing book from a chapter, note or article:

```markdown
紧致性的定义见 @cite(munkres2000, §26)。
关于正规空间，参见 @cite(munkres2000, §§31–32)。
```

This renders `[1, §26]` and `[1, §§31–32]` with one entry under **参考文献**
and a backlink for each occurrence. Use `@cite(munkres2000)` without a locator.
Numbers follow first use on each page, independently of `@ref` and footnotes.
Write citations in the body, not in plain-text `:::` titles or `[^note]:`
definitions. `\@cite(key)` is literal. Unknown keys and malformed entries fail
the build; save the `.bib` file to refresh a running preview.

The site publishes only cited entries. Keep private library exports, PDFs and
annotations out of the source repository. The shared `.bib` file is not copied
to the site, but files in a public bundle or `assets/` are. No separate BibTeX
command or library service is required.

## Content and templates

- `site.zig` defines the published URLs, pages, tag cloud, archive, and Atom feed.
- `posts/` contains Markdown posts with front matter. Older posts were
  recovered from published HTML and may have formatting differences.
- `pages/` contains standalone pages; `templates/` provides their layouts.
- `assets/` and `favicon.ico` are copied verbatim.
