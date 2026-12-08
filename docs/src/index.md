```@meta
CurrentModule = DocumenterTiers
```

# DocumenterTiers.jl

DocumenterTiers.jl adds a depth selector to a Documenter.jl site, so that each reader chooses how much of every page to see: Code, Brief, Full or Dev.

!!! tierbrief
    Pages mark their prose with three kinds of block, `!!! tierbrief`, `!!! tierfull` and `!!! tierdev`. [`tierAssets`](@ref) writes the stylesheet and script that show and hide them, and [`checkTiers`](@ref) reports blocks that are out of order.

!!! tierfull
    The selector, headed Detail, sits at the foot of the sidebar. Code hides every tier block, which leaves the headings, the code and the sentence under the page title. Brief adds a line of orientation to each section, Full adds the whole explanation, and Dev adds what someone changing the code needs. The browser remembers the choice. A URL ending in `?tier=brief` (or another tier) opens the page at that tier and makes it the remembered choice. A link to a passage that the current tier hides, such as a search result, shows the whole page at Dev for that view only. Without JavaScript, and in print, every block is shown.

    This site is built with DocumenterTiers.jl: the selector in its sidebar works on this page.

## Installation

DocumenterTiers.jl requires Julia 1.10 or later. It is registered in the [BergmanLabRegistry](https://github.com/drbergman-lab/BergmanLabRegistry), which you add once per Julia installation. It belongs in the docs environment, not in the package's own dependencies: start Julia with `julia --project=docs` from the package's root, press `]` to reach the `pkg>` prompt, then run the lines below. The first line is needed only on a new Julia installation, which does not yet have Julia's General registry.

```
pkg> registry add General
pkg> registry add https://github.com/drbergman-lab/BergmanLabRegistry
pkg> add DocumenterTiers
```

## Set-up

!!! tierbrief
    Load the package in `docs/make.jl` and pass `tierAssets(@__DIR__)` as the `assets` of `Documenter.HTML`. Those are the three lines below; the rest of `makedocs` stays as it is.

!!! tierfull
    `tierAssets` writes `tiers.css` and `tiers.js` into `docs/src/assets/` and returns their two paths, which is the form `Documenter.HTML(assets = ...)` takes. It first checks the order of the tier blocks on every page and prints a warning for each problem. Add the two generated files to `.gitignore`; [Setting up a package](man/setup.md) has every step, the keywords and deployment.

```julia
using Documenter, DocumenterTiers

makedocs(; sitename = "MyPackage.jl",
         format = Documenter.HTML(; assets = tierAssets(@__DIR__)))
```

## Where next

| To | Read |
|---|---|
| add the selector to a package, choose the keywords, deploy | [Setting up a package](man/setup.md) |
| write a page in the tiered format | [Writing a tiered page](man/writing.md) |
| look up a function | [API reference](api.md) |
| change DocumenterTiers.jl itself | [Architecture](dev/architecture.md) |
