using DocumenterTiers
using Documenter
using Test

const PKG_ASSETS = joinpath(dirname(@__DIR__), "assets")

# A docs/src tree in a fresh temporary directory, one file per `name => content` pair.
function srcTree(pages...)
    src = mktempdir()
    for (name, content) in pages
        path = joinpath(src, name)
        mkpath(dirname(path))
        write(path, content)
    end
    return src
end

# The checkTiers messages without their @warn output in the test log.
quietCheck(src; kw...) = Test.@test_logs min_level = Base.CoreLogging.Error checkTiers(src; kw...)

const IN_ORDER = """
# Page

Lead sentence.

!!! tierbrief
    Short.

!!! tierfull
    Long.

```julia
x = 1
```

!!! tierdev
    Internals.
"""

const OUT_OF_ORDER = """
# Page

!!! tierfull
    Long.

!!! tierbrief
    Short.
"""

@testset "DocumenterTiers.jl" begin

@testset "checkTiers" begin
    @testset "in order" begin
        src = srcTree("index.md" => IN_ORDER, "man/a.md" => IN_ORDER)
        @test checkTiers(src) == String[]
        @test checkTiers(src; strict = true) == String[]
    end

    @testset "out of order" begin
        src = srcTree("index.md" => OUT_OF_ORDER)
        path = joinpath(src, "index.md")
        expected = "$path:6: tierbrief appears after tierfull under \"Page\" — " *
                   "tier blocks go shallowest first (brief, full, dev)"
        problems = @test_logs (:warn, expected) checkTiers(src)
        @test problems == [expected]
    end

    @testset "order resets at a heading" begin
        page = """
        # One

        !!! tierdev
            Internals.

        ## Two

        !!! tierbrief
            Short.
        """
        @test quietCheck(srcTree("index.md" => page)) == String[]
    end

    @testset "out of order before any heading" begin
        page = "!!! tierdev\n    Internals.\n\n!!! tierfull\n    Long.\n"
        problems = quietCheck(srcTree("index.md" => page))
        @test length(problems) == 1
        @test occursin("under \"(top of file)\"", problems[1])
    end

    @testset "unknown tier name" begin
        src = srcTree("index.md" => "# Page\n\n!!! tierdeep\n    Old.\n")
        path = joinpath(src, "index.md")
        expected = "$path:3: unknown tier block tierdeep (the tiers are brief, full, dev)"
        problems = @test_logs (:warn, expected) checkTiers(src)
        @test problems == [expected]
    end

    @testset "fenced code is ignored" begin
        page = """
        # Page

        !!! tierfull
            Long.

        ```markdown
        !!! tierbrief
            Short.
        !!! tierbogus
            Unknown.
        ```
        """
        @test quietCheck(srcTree("index.md" => page)) == String[]
    end

    @testset "a longer fence shows shorter fences inside it" begin
        # The ``` lines are content of the ```` block, so the tier lines between them are too.
        page = """
        # Page

        !!! tierfull
            Long.

        ````markdown
        ```markdown
        !!! tierdev
            Internals.

        !!! tierbrief
            Short.
        ```
        ````

        !!! tierdev
            Internals.
        """
        @test quietCheck(srcTree("index.md" => page)) == String[]
    end

    @testset "blocks after a nested fence are still checked" begin
        page = """
        # Page

        ````markdown
        ```markdown
        !!! tierbrief
            Short.
        ```
        ````

        !!! tierfull
            Long.

        !!! tierbrief
            Short.
        """
        src = srcTree("index.md" => page)
        path = joinpath(src, "index.md")
        @test quietCheck(src) == ["$path:13: tierbrief appears after tierfull under \"Page\" — " *
                                  "tier blocks go shallowest first (brief, full, dev)"]
    end

    @testset "tilde fences, closed only by tildes" begin
        page = """
        # Page

        !!! tierfull
            Long.

        ~~~markdown
        !!! tierbrief
            Short.
        ```
        !!! tierbogus
            Unknown.
        ~~~
        """
        @test quietCheck(srcTree("index.md" => page)) == String[]
    end

    @testset "inline code of three backticks is not a fence" begin
        page = """
        # Page

        ``` `x` ``` is inline code, not a fence.

        !!! tierfull
            Long.

        !!! tierbrief
            Short.
        """
        problems = quietCheck(srcTree("index.md" => page))
        @test length(problems) == 1
        @test occursin(":8: tierbrief appears after tierfull", problems[1])
    end

    @testset "a # line in indented code is not a heading" begin
        page = """
        # Page

        !!! tierfull
            Long.

            # a comment in indented code, not a heading
            x = 1

        !!! tierbrief
            Short.
        """
        problems = quietCheck(srcTree("index.md" => page))
        @test length(problems) == 1
        @test occursin(":9: tierbrief appears after tierfull under \"Page\"", problems[1])
    end

    @testset "strict throws after reporting every problem" begin
        src = srcTree("a.md" => OUT_OF_ORDER, "b.md" => OUT_OF_ORDER)
        @test_logs (:warn,) (:warn,) @test_throws ErrorException checkTiers(src; strict = true)
    end

    @testset "messages name the file and line, files in sorted order" begin
        src = srcTree("z.md" => OUT_OF_ORDER, "a/b.md" => OUT_OF_ORDER, "notes.txt" => OUT_OF_ORDER)
        problems = quietCheck(src)
        @test length(problems) == 2
        @test startswith(problems[1], joinpath(src, "a", "b.md") * ":6: ")
        @test startswith(problems[2], joinpath(src, "z.md") * ":6: ")
    end

    @testset "srcdir must be a directory" begin
        @test_throws ArgumentError checkTiers(joinpath(mktempdir(), "missing"))
    end
end

@testset "tierAssets" begin
    @testset "files written, paths returned" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        @test tierAssets(docs) == ["assets/tiers.css", "assets/tiers.js"]
        assets = joinpath(docs, "src", "assets")
        @test isfile(joinpath(assets, "tiers.css"))
        @test isfile(joinpath(assets, "tiers.js"))
        @test read(joinpath(assets, "tiers.css")) == read(joinpath(PKG_ASSETS, "tiers.css"))
        js = read(joinpath(assets, "tiers.js"), String)
        first_line, rest = split(js, '\n'; limit = 2)
        @test rest == read(joinpath(PKG_ASSETS, "tiers.js"), String)
        @test first_line == "window.DocumenterTiersConfig = {\"defaultTier\": \"full\", " *
                            "\"navGates\": [{\"match\": \"/dev/architecture\", \"tier\": \"dev\"}]};"
    end

    @testset "second call does not rewrite" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        tierAssets(docs)
        files = joinpath.(docs, "src", "assets", ["tiers.css", "tiers.js"])
        before = mtime.(files)
        sleep(1.1)
        tierAssets(docs)
        @test mtime.(files) == before
        tierAssets(docs; default = :brief)                 # the script changes, the stylesheet does not
        @test mtime(files[1]) == before[1]
        @test mtime(files[2]) > before[2]
    end

    @testset "gates and default in the generated script" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        tierAssets(docs; gates = ["man/internals" => "full", "/dev/design" => :dev,
                                 "notes/\"q\"" => :brief], default = "code")
        line = readline(joinpath(docs, "src", "assets", "tiers.js"))
        @test line == "window.DocumenterTiersConfig = {\"defaultTier\": \"code\", \"navGates\": [" *
                      "{\"match\": \"/man/internals\", \"tier\": \"full\"}, " *
                      "{\"match\": \"/dev/design\", \"tier\": \"dev\"}, " *
                      "{\"match\": \"/notes/\\\"q\\\"\", \"tier\": \"brief\"}]};"
    end

    @testset "page paths are escaped in the generated script" begin
        docs = mktempdir()
        pages = ["a\\b", "x</script>", "line\nbreak", "ls ps ", "tab\there"]
        tierAssets(docs; gates = [p => :dev for p in pages], check = false)
        line = readline(joinpath(docs, "src", "assets", "tiers.js"))
        for m in ["\"/a\\\\b\"", "\"/x\\u003c/script>\"", "\"/line\\u000abreak\"",
                  "\"/ls\\u2028ps\\u2029\"", "\"/tab\\u0009here\""]
            @test occursin(m, line)
        end
        @test !occursin('<', line) && !occursin(' ', line) && !occursin('\t', line)
        @test countlines(joinpath(docs, "src", "assets", "tiers.js")) ==
              countlines(joinpath(PKG_ASSETS, "tiers.js")) + 1
    end

    @testset "empty gates" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        for gates in ([], Pair{String,Symbol}[])
            tierAssets(docs; gates)
            line = readline(joinpath(docs, "src", "assets", "tiers.js"))
            @test endswith(line, "\"navGates\": []};")
        end
    end

    @testset "creates src/assets" begin
        docs = mktempdir()
        @test tierAssets(docs; check = false) == ["assets/tiers.css", "assets/tiers.js"]
        @test isfile(joinpath(docs, "src", "assets", "tiers.js"))
    end

    @testset "check and strict" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        write(joinpath(docs, "src", "index.md"), OUT_OF_ORDER)
        @test_logs (:warn,) tierAssets(docs)
        @test_logs (:warn,) @test_throws ErrorException tierAssets(docs; strict = true)
        @test_logs tierAssets(docs; check = false)
        @test_throws ArgumentError tierAssets(mktempdir())  # no docs/src to check
    end

    @testset "invalid input throws ArgumentError" begin
        docs = mktempdir()
        mkpath(joinpath(docs, "src"))
        for kw in [(default = :deep,), (default = "Full",), (default = 3,),
                   (gates = ["dev/architecture" => :code],),
                   (gates = ["dev/architecture" => :deep],),
                   (gates = ["dev/architecture" => 1],),
                   (gates = ["" => :dev],),
                   (gates = ["/" => :dev],),
                   (gates = ["dev/architecture.md" => :dev],),
                   (gates = [:dev => :dev],),
                   (gates = ["dev/architecture"],),
                   (gates = "dev/architecture" => :dev,),
                   (gates = "dev/architecture",),
                   (gates = nothing,),
                   (gates = ["dev/\xff" => :dev],)]
            @test_throws ArgumentError tierAssets(docs; kw...)
        end
        err = try tierAssets(docs; default = :deep) catch e; e end
        @test occursin(":deep", err.msg) && occursin(":code, :brief, :full, :dev", err.msg)
        err = try tierAssets(docs; gates = ["dev/architecture" => :code]) catch e; e end
        @test occursin(":code", err.msg) && occursin(":brief, :full, :dev", err.msg)
        err = try tierAssets(docs; gates = ["dev/architecture.md" => :dev]) catch e; e end
        @test occursin("\"dev/architecture.md\"", err.msg)
        err = try tierAssets(docs; gates = nothing) catch e; e end
        @test occursin("nothing", err.msg) && occursin("[\"dev/architecture\" => :dev]", err.msg)
        @test !isfile(joinpath(docs, "src", "assets", "tiers.js"))  # nothing written
    end
end

@testset "a Documenter site" begin
    root = mktempdir()
    docs = joinpath(root, "docs")
    src = joinpath(docs, "src")
    mkpath(joinpath(src, "dev"))
    write(joinpath(src, "index.md"), "# Home\n\nLead.\n\n!!! tierbrief\n    Short.\n\n!!! tierfull\n    Long.\n")
    write(joinpath(src, "guide.md"), "# Guide\n\nLead.\n\n!!! tierfull\n    Long.\n")
    write(joinpath(src, "dev", "architecture.md"), "# Architecture\n\n!!! tierdev\n    Internals.\n")
    write(joinpath(root, "Project.toml"), "version = \"0.1.0\"\n")  # read for the search inventory
    assets = tierAssets(docs)
    @test_logs min_level = Base.CoreLogging.Warn makedocs(;
        root = docs,
        sitename = "Tiers test",
        format = Documenter.HTML(; assets, prettyurls = false, edit_link = nothing,
                                 repolink = nothing),
        pages = ["Home" => "index.md", "Guide" => "guide.md",
                 "Developers" => ["Architecture" => "dev/architecture.md"]],
        remotes = nothing,
        doctest = false,
    )
    build = joinpath(docs, "build")
    pages = String[]
    for (dir, _, files) in walkdir(build), file in files
        endswith(file, ".html") && push!(pages, joinpath(dir, file))
    end
    for page in ["index.html", "guide.html", joinpath("dev", "architecture.html")]
        @test joinpath(build, page) in pages
    end
    for page in pages                                  # the three pages and the search page
        html = read(page, String)
        @test occursin("assets/tiers.css", html)
        @test occursin("assets/tiers.js", html)
    end
    @test read(joinpath(build, "assets", "tiers.css")) == read(joinpath(src, "assets", "tiers.css"))
    @test read(joinpath(build, "assets", "tiers.js")) == read(joinpath(src, "assets", "tiers.js"))
end

end
