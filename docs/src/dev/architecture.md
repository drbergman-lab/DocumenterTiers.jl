# Architecture

Where each piece of DocumenterTiers.jl lives, how the script gets its two settings, and what has to stay true when it is changed.

```@meta
CurrentModule = DocumenterTiers
```

## File map

!!! tierbrief
    One source file, two asset files, one test file.

    | Path | What lives there |
    |---|---|
    | `src/DocumenterTiers.jl` | the module: `tierAssets`, `checkTiers` and their internal helpers |
    | `assets/tiers.css` | the stylesheet: hides and reveals tier blocks, styles them as prose, styles the selector |
    | `assets/tiers.js` | the selector script: applies the tier, builds the control, gates sidebar links |
    | `test/runtests.jl` | the whole test suite, including a three-page Documenter.jl build |
    | `docs/make.jl` | this site's build, with `assets = tierAssets(@__DIR__)` |
    | `docs/src/` | the pages of this site, written in the tiered format |

!!! tierfull
    The internal helpers in `src/DocumenterTiers.jl` are `_checkTierOrder` (the problems on one page), `_validTier` and `_validGate` (keyword validation), `_configLine` (the generated first line of `tiers.js`), `_jsString` (a JavaScript string literal) and `_writeIfChanged`. `_ASSETS_DIR` is the package's `assets/` directory, read on every call. The package has no dependencies; Documenter.jl is a test dependency only, because `tierAssets` returns plain strings.

## How the script is configured

!!! tierbrief
    The generated `tiers.js` is one line that sets `window.DocumenterTiersConfig`, followed by `assets/tiers.js` unchanged. The script takes `defaultTier` and `navGates` from that object.

!!! tierfull
    `tierAssets` validates `default` and `gates`, turns each gate `page => tier` into `{"match": "/" * page, "tier": tier}`, and `_configLine` writes the object with every value as an escaped string literal. The script reads `CONFIG.defaultTier || "full"` and `CONFIG.navGates || [{ match: "/dev/architecture", tier: "dev" }]`, so without the object it behaves as with the default keywords. An empty `navGates` array is kept: an array is truthy in JavaScript even when it is empty.

```jldoctest
julia> using DocumenterTiers

julia> DocumenterTiers._configLine("full", [("/dev/architecture", "dev")])
"window.DocumenterTiersConfig = {\"defaultTier\": \"full\", \"navGates\": [{\"match\": \"/dev/architecture\", \"tier\": \"dev\"}]};"
```

!!! tierdev
    The settings line and the script are one file, so the object is set before the script reads it whatever order the assets are listed in. Documenter.jl writes a local `.js` asset as a plain `<script src=...>` in `<head>`, without `defer` or `async`, and the script depends on that: it sets `data-docs-tier` and `data-tier-show` on `<html>` before `<body>` is parsed, so a reader on a shallow tier never sees hidden prose flash on screen. The control is built on `DOMContentLoaded`.

## Why the files are copied into `docs/src/assets`

!!! tierbrief
    Documenter.jl takes a local asset as a path relative to the source directory, `docs/src`, and copies that directory into the build. A file inside the installed package is outside it.

!!! tierfull
    `tierAssets` therefore generates the two files in `docs/src/assets/` on every build and returns their relative paths. The site always uses the stylesheet and script of the installed version of DocumenterTiers.jl, and the generated files stay out of the package's repository (they are in its `.gitignore`). A file is written only when its content differs from the file on disk, so a build that changes nothing leaves modification times alone and does not set off a server that watches `docs/src`.

## Invariants

!!! tierbrief
    Four things have to stay true when the code or the assets change.

!!! tierfull
    - **The script runs synchronously in `<head>`.** It stays one file with its settings line and must not be loaded with `defer` or `async`, or a page on a shallow tier shows hidden prose until the script runs.
    - **Hide, reveal and print rules in `tiers.css` keep equal specificity.** All are `!important`. The reveal rules (`html[data-tier-show~="..."] ...`) win over the hide rules (`html[data-docs-tier] ...`) on source order, and the print rules carry the same `html[data-docs-tier]` prefix as the hide rules so that they win on source order too. A selector made more specific in one list breaks the others.
    - **The default keywords reproduce the stock behaviour.** `default = :full` and `gates = ["dev/architecture" => :dev]` equal the fallbacks in `tiers.js`. Change one and the other changes with it.
    - **No `[deps]`.** The package uses only Base. Documenter.jl appears in `[extras]` for the tests.

!!! tierdev
    The order of tiers is in three places: `_TIERS` and `_BLOCK_TIERS` in `src/DocumenterTiers.jl`, the `TIERS` array in `tiers.js`, and every selector list in `tiers.css` that names the `.is-category-tier…` classes (hide, reveal, print, and the rules that style the blocks). A new tier needs a row or a line in each, and a new name in the messages of `_checkTierOrder`.

## Tests

!!! tierbrief
    One file, run with `Pkg.test()` from the repository root.

!!! tierfull
    `test/runtests.jl` has three test sets: `"checkTiers"` (order, headings, unknown names, fenced code, `strict`, messages), `"tierAssets"` (files and paths, an unchanged rewrite, the generated line, empty gates, invalid input) and `"a Documenter site"`, which builds a three-page site with `makedocs` in a temporary directory and checks that every page links both assets and that both are in the build.

```
julia --project=. -e 'using Pkg; Pkg.test()'
```

## Docs

!!! tierbrief
    Set up the docs environment once, then build.

!!! tierfull
    `docs/make.jl` calls `tierAssets(@__DIR__)`, which writes this site's own `docs/src/assets/tiers.css` and `tiers.js` from `assets/`. A clean build prints one warning, `Skipping deployment`, outside CI.

```
julia --project=docs -e 'using Pkg; Pkg.develop(PackageSpec(path=pwd())); Pkg.instantiate()'
julia --project=docs docs/make.jl
```
