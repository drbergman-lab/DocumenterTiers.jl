# Writing a tiered page

A tiered page is a spine that reads on its own, with the prose around it in three kinds of block that the reader's tier shows or hides.

## The spine

!!! tierbrief
    The spine is the page's headings, its code and one lead sentence under the title. It is everything outside the tier blocks, and it is all a reader sees at Code.

!!! tierfull
    The lead sentence says what the page is for, in terms a reader who has never seen the package can follow. Each heading names a task or a thing, and the code under it does that task or shows that thing, with comments where a line needs one. Read without the blocks, the page is a sequence of named, runnable steps.

    Link tables, such as "Where next" on the home page of this site, stay outside the blocks as well.

## The three blocks

!!! tierbrief
    `!!! tierbrief` orients, `!!! tierfull` explains and `!!! tierdev` is for someone changing the code.

!!! tierfull
    A `tierbrief` block is a line or two: what the section's code does and what comes out of it. A `tierfull` block is the whole explanation: what each argument means, what the result holds, when to choose one option over another, and what can go wrong. A `tierdev` block holds what only someone changing the package needs: which file and which internal function does the work, and what has to stay true. Each tier shows its own blocks and those of every shallower tier, so a Full reader sees the `tierbrief` blocks too, and a `tierfull` block does not repeat its `tierbrief`.

    Any of the three can be left out of a section. A section written out in this form:

````markdown
## Keywords

!!! tierbrief
    `gates` hides chosen pages from the sidebar below a given tier.

!!! tierfull
    `gates` is a vector of pairs `page => tier`. A sidebar link whose URL
    contains `"/" * page` is hidden while the reader is on a shallower tier.

```julia
tierAssets(@__DIR__; gates = ["dev/architecture" => :dev])
```

!!! tierdev
    The pairs become the `navGates` of `window.DocumenterTiersConfig`,
    the first line of the generated `tiers.js`.
````

## Order

!!! tierbrief
    Within a section the blocks run `tierbrief`, `tierfull`, the code, `tierdev`. A heading starts a new section.

!!! tierfull
    A reader who steps up a tier finds the new material below what they were reading, never spliced in above it. The code comes after the `tierfull` block because it is what the explanation leads to, and the `tierdev` block comes after the code because it is about how that code works inside. [`checkTiers`](@ref) reports a block that comes after a deeper one in the same section, and a block whose name is not `tierbrief`, `tierfull` or `tierdev`. `tierAssets` runs it on every build. Each message names the file and the line:

```@example writing
using DocumenterTiers

problems = cd(mktempdir()) do
    mkpath("src")
    write(joinpath("src", "page.md"), """
    # Page

    !!! tierfull
        The whole explanation.

    !!! tierbrief
        A line of orientation.
    """)
    checkTiers("src")       # warns, and returns the messages
end
foreach(println, problems)
```

!!! tierdev
    `checkTiers` reads each page line by line. Lines inside a fenced code block are skipped, so a page can show tier markup in a code block, as the example in [The three blocks](#The-three-blocks) does. A fence opens with three or more backticks or tildes and closes on a line of the same character, at least as long, with nothing else on it, so a longer fence can show shorter ones inside it, as that example's four-backtick fence does. A heading is one to six `#` followed by a space, indented at most three spaces; a `#` line in indented code, as inside an admonition, does not start a section.

## Inside a block

!!! tierbrief
    No code block inside a tier block, no title on a tier block, and present tense in every tier.

!!! tierfull
    Code belongs to the spine: inside a block it would vanish at Code, the tier for readers who want only the code. Inline code, such as a function name in backticks, is fine.

    A tier block has no title (`!!! tierfull`, never `!!! tierfull "Details"`). The stylesheet hides the header of a tier block and marks the block with its tier name instead, so a title would not be shown.

    Every tier describes the package as it is. A `tierdev` block says how the code works and what has to stay true, not how it came to be that way; dates, earlier versions and decisions belong in the version history, not on the page.
