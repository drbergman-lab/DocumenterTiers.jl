module DocumenterTiers

export tierAssets, checkTiers

# The stylesheet and the selector script shipped with the package.
const _ASSETS_DIR = joinpath(dirname(@__DIR__), "assets")

# The reader-selectable tiers, shallow to deep. Code has no tier block.
const _TIERS = ("code", "brief", "full", "dev")

# The tiers that own a block category (`!!! tier<name>`), in the order the
# blocks appear within a section. A gate at one of these hides a page below it.
const _BLOCK_TIERS = ("brief", "full", "dev")

const _TIER_BLOCK = r"^!!!\s+tier([a-z]+)"

# A code fence line, once stripped: a run of three or more backticks or tildes (group 1) and
# the rest of the line (group 2: the info string on an opening fence).
const _FENCE = r"^(`{3,}|~{3,})(.*)$"

# An ATX heading: up to three spaces of indentation, one to six `#`, then a space, a tab or the
# end of the line. Four spaces or more is indented code, as inside an admonition.
const _HEADING = r"^ {0,3}#{1,6}(?:[ \t]|$)"

"""
    checkTiers(srcdir; strict = false) -> Vector{String}

Check the tier blocks of every Markdown page under `srcdir` and report each problem.

Walks every `.md` file under `srcdir`, in sorted order. Within a section (a heading starts a
new one), tier blocks must run `!!! tierbrief`, `!!! tierfull`, `!!! tierdev`; a block of a
shallower tier after a deeper one is a problem. A `!!! tier…` block with any other name is a
problem. Lines inside fenced code blocks are skipped. A fence opens with three or more
backticks or tildes and closes only on a line of the same character, at least as long, with
nothing else on it, so a fence of four backticks can show fences of three inside it. A heading
is an ATX heading: a `#` line indented four spaces or more, as in code inside an admonition,
does not start a section. Each problem is emitted with `@warn` and returned as a message of the
form `"<path>:<line>: <what is wrong>"`.

# Arguments
- `srcdir`: the directory of the Markdown sources, usually `docs/src`.

# Keywords
- `strict = false`: when `true`, throw an error after reporting every problem.

# Returns
A `Vector{String}` with one message per problem, empty when there are none.

# Throws
- `ArgumentError` if `srcdir` is not a directory.
- `ErrorException` if `strict = true` and there is at least one problem.

# Example
```jldoctest
julia> using DocumenterTiers

julia> src = mktempdir();

julia> write(joinpath(src, "index.md"), "# Title\\n\\n!!! tierbrief\\n    Short.\\n\\n!!! tierfull\\n    Long.\\n");

julia> checkTiers(src)
String[]
```
"""
function checkTiers(srcdir::AbstractString; strict::Bool = false)
    isdir(srcdir) || throw(ArgumentError("checkTiers: $(repr(srcdir)) is not a directory"))
    paths = String[]
    for (root, _, files) in walkdir(srcdir), file in files
        endswith(file, ".md") && push!(paths, joinpath(root, file))
    end
    sort!(paths)
    problems = String[]
    for path in paths
        append!(problems, _checkTierOrder(path))
    end
    for problem in problems
        @warn problem _file = nothing _line = nothing   # the message names the page and line
    end
    if strict && !isempty(problems)
        error("checkTiers: $(length(problems)) tier block problem(s) under $srcdir")
    end
    return problems
end

# The problems on one page: blocks out of order within a section, unknown tier names.
function _checkTierOrder(path::AbstractString)
    problems = String[]
    fence = nothing         # (character, length) of the open code fence, if any
    section = "(top of file)"
    prev = nothing
    for (n, line) in enumerate(readlines(path))
        s = strip(line)
        f = match(_FENCE, s)
        if fence !== nothing
            # Only a fence of the same character, at least as long, with nothing after it
            # closes the block; anything else, shorter fences included, is its content.
            if f !== nothing && f[1][1] == fence[1] && length(f[1]) >= fence[2] && isempty(f[2])
                fence = nothing
            end
            continue
        end
        # A backtick fence's info string cannot contain a backtick, so a line like that is
        # inline code, not a fence.
        if f !== nothing && !(f[1][1] == '`' && occursin('`', f[2]))
            fence = (f[1][1], length(f[1]))
            continue
        end
        if occursin(_HEADING, line)
            section = strip(lstrip(s, '#'))
            prev = nothing
            continue
        end
        m = match(_TIER_BLOCK, s)
        m === nothing && continue
        tier = String(m[1])
        rank = findfirst(==(tier), _BLOCK_TIERS)
        if rank === nothing
            push!(problems, "$path:$n: unknown tier block tier$tier " *
                            "(the tiers are brief, full, dev)")
        elseif prev === nothing || rank >= prev[1]
            prev = (rank, tier)
        else
            push!(problems, "$path:$n: tier$tier appears after tier$(prev[2]) " *
                            "under \"$section\" — tier blocks go shallowest " *
                            "first (brief, full, dev)")
        end
    end
    return problems
end

"""
    tierAssets(docsdir; gates = ["dev/architecture" => :dev], default = :full,
               check = true, strict = false) -> Vector{String}

Write the tier selector's stylesheet and script into `docsdir/src/assets` and return their
paths for `Documenter.HTML(assets = ...)`.

Creates `joinpath(docsdir, "src", "assets")` if needed and writes `tiers.css` and `tiers.js`
there. `tiers.css` is the package's stylesheet as it is. `tiers.js` is one generated line that
sets `window.DocumenterTiersConfig` from `gates` and `default`, followed by the package's
script. A file is written only when its content differs from what is on disk, so its
modification time changes only when its content does.

# Arguments
- `docsdir`: the `docs/` directory of the package; pass `@__DIR__` from `docs/make.jl`.

# Keywords
- `gates = ["dev/architecture" => :dev]`: pairs `page => tier`. A sidebar link whose URL
  contains `"/" * page` is hidden while the reader is on a tier shallower than `tier`; the
  page the reader is on stays visible. `page` is the source page without `.md`
  (`"dev/architecture"` for `docs/src/dev/architecture.md`); a leading `/` is dropped. `tier`
  is `:brief`, `:full` or `:dev`. Gate pages, not the `dev` directory: Documenter deploys the
  development version of a site under `<root>/dev/`, so a gate `"dev" => :dev` would hide
  every page of that version. Pass an empty vector for no gated pages.
- `default = :full`: the tier a first-time visitor sees: `:code`, `:brief`, `:full` or `:dev`.
- `check = true`: run [`checkTiers`](@ref) on `joinpath(docsdir, "src")` first.
- `strict = false`: passed to `checkTiers`.

Tiers are accepted as symbols or strings.

# Returns
`["assets/tiers.css", "assets/tiers.js"]`, paths relative to `docsdir/src`.

# Throws
- `ArgumentError` if `default` is not a tier, `gates` is not a vector (or tuple) of pairs, a
  gate is not a `page => tier` pair, a gate's tier is not `:brief`, `:full` or `:dev`, or a
  gate's page is empty, ends in `.md` or is not valid UTF-8. The message names the bad value
  and lists the valid ones. Nothing is written.
- Whatever [`checkTiers`](@ref) throws, when `check = true`.

# Example
```jldoctest
julia> using DocumenterTiers

julia> docs = mktempdir(); mkpath(joinpath(docs, "src"));

julia> tierAssets(docs; gates = ["dev/architecture" => :dev, "man/internals" => :full])
2-element Vector{String}:
 "assets/tiers.css"
 "assets/tiers.js"

julia> readline(joinpath(docs, "src", "assets", "tiers.js"))
"window.DocumenterTiersConfig = {\\"defaultTier\\": \\"full\\", \\"navGates\\": [{\\"match\\": \\"/dev/architecture\\", \\"tier\\": \\"dev\\"}, {\\"match\\": \\"/man/internals\\", \\"tier\\": \\"full\\"}]};"
```
"""
function tierAssets(docsdir::AbstractString;
                    gates = ["dev/architecture" => :dev],
                    default = :full,
                    check::Bool = true,
                    strict::Bool = false)
    default_tier = _validTier(default, _TIERS, "default")
    if !(gates isa Union{AbstractVector, Tuple})
        throw(ArgumentError("tierAssets: gates $(repr(gates)) is not a vector of pairs " *
                            "page => tier, such as [\"dev/architecture\" => :dev]"))
    end
    nav_gates = [_validGate(gate) for gate in gates]
    check && checkTiers(joinpath(docsdir, "src"); strict)

    assets = joinpath(docsdir, "src", "assets")
    mkpath(assets)
    css = read(joinpath(_ASSETS_DIR, "tiers.css"), String)
    js = _configLine(default_tier, nav_gates) * "\n" *
         read(joinpath(_ASSETS_DIR, "tiers.js"), String)
    _writeIfChanged(joinpath(assets, "tiers.css"), css)
    _writeIfChanged(joinpath(assets, "tiers.js"), js)
    return ["assets/tiers.css", "assets/tiers.js"]
end

# `tier` as a String if it names one of `valid`; otherwise an ArgumentError naming `what`.
function _validTier(tier, valid, what)
    if (tier isa Symbol || tier isa AbstractString) && String(tier) in valid
        return String(tier)
    end
    throw(ArgumentError("tierAssets: $what $(repr(tier)) is not a valid tier; " *
                        "use one of " * join(map(t -> ":" * t, valid), ", ")))
end

# A gate `page => tier` as (match, tier) for the script.
function _validGate(gate)
    if !(gate isa Pair && gate.first isa AbstractString)
        throw(ArgumentError("tierAssets: gate $(repr(gate)) is not a pair page => tier, " *
                            "such as \"dev/architecture\" => :dev"))
    end
    page = lstrip(gate.first, '/')
    if isempty(page) || endswith(page, ".md") || !isvalid(page)
        throw(ArgumentError("tierAssets: gate page $(repr(gate.first)) is not valid; " *
                            "name a source page without .md, such as \"dev/architecture\""))
    end
    tier = _validTier(gate.second, _BLOCK_TIERS, "gate tier for page $(repr(gate.first))")
    return ("/" * page, tier)
end

# The generated first line of tiers.js.
function _configLine(default_tier, nav_gates)
    gates = join(["{\"match\": $(_jsString(m)), \"tier\": $(_jsString(t))}" for (m, t) in nav_gates],
                 ", ")
    return "window.DocumenterTiersConfig = {\"defaultTier\": $(_jsString(default_tier)), " *
           "\"navGates\": [$gates]};"
end

# A JavaScript string literal for `s`. `<` is escaped too, so the line stays valid even if
# it is ever placed inside an HTML <script> element.
function _jsString(s::AbstractString)
    io = IOBuffer()
    print(io, '"')
    for c in s
        if c == '"' || c == '\\'
            print(io, '\\', c)
        elseif c < ' ' || c == '<' || c == '\u2028' || c == '\u2029'
            print(io, "\\u", lpad(string(UInt32(c); base = 16), 4, '0'))
        else
            print(io, c)
        end
    end
    print(io, '"')
    return String(take!(io))
end

function _writeIfChanged(path, content)
    isfile(path) && read(path, String) == content && return false
    write(path, content)
    return true
end

end # module
