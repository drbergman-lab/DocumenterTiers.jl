using DocumenterTiers
using Documenter

DocMeta.setdocmeta!(DocumenterTiers, :DocTestSetup, :(using DocumenterTiers); recursive=true)

makedocs(;
    modules=[DocumenterTiers],
    authors="Daniel Bergman <danielrbergman@gmail.com> and contributors",
    sitename="DocumenterTiers.jl",
    # Named here rather than read from the git origin, so a checkout whose origin is not
    # GitHub (a local clone, a fork) still builds.
    repo=Remotes.GitHub("drbergman-lab", "DocumenterTiers.jl"),
    format=Documenter.HTML(;
        canonical="https://drbergman-lab.github.io/DocumenterTiers.jl",
        edit_link="main",
        assets=tierAssets(@__DIR__),   # also checks the tier blocks of every page
    ),
    pages=[
        "Home" => "index.md",
        "Manual" => [
            "Setting up a package" => "man/setup.md",
            "Writing a tiered page" => "man/writing.md",
        ],
        "API reference" => "api.md",
        "Developers" => [
            "Architecture" => "dev/architecture.md",
        ],
    ],
    checkdocs=:exports,
)

deploydocs(;
    repo="github.com/drbergman-lab/DocumenterTiers.jl",
    devbranch="main",
)
