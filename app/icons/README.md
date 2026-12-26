# Atrium icons

Draw on a 24 × 24 grid, centred on (12, 12). The middle 20 units give the size in points.
Let round shapes and tips run a little past the square; pull compact, heavy shapes in. Balance
the area of ink around the centre, including the space inside a loop. The button owns its padding.

Use a 1.75-unit stroke with round caps and joins. Open marks take a little more ink, crowded
details a little less. Add up to 0.13 pt below 20 pt; keep at least 1.08 pt. Leave two units of
air between independent strokes where possible. Give frames 3-unit corners, small folds 1–2.
The soft dip of the flap and the round dot come from the logo.

Fill inside the same outline so a selection never jumps. Leave holes transparent. Check a change
first at 13 and 15 points beside the other icons, on both grounds, then at 18, 20 and 40.

Use `symbol` for a window mark, or `Face` for a button with a spoken label. Each drawing gets one
static canvas, including in a scrolling row. Blood clips its strokes to the row's ancestors and
multiplies the tint by their opacity. It needs no files, texture uploads or cache by colour and
scale. Keep the leaf present through a fade: exit ghosts only retain text and native icons.

`blood run scenarios.main -- --specimens --update` writes the sheets in `goldens/window/`.
Read them before committing. `blood bench tools/scenarios/bench.blood` measures the cost of
declaring the drawings, excluding layout and presentation.

## Attachments

`core.file.kind` looks at the final ending of the safe name before trying the media type.
Add endings between spaces in `core/kind.blood` and examples in `goldens/file/attachments.kinds`.
Reserve amber and a dark warning triangle for programs and scripts, even when the sender says
they are a different kind of file. These pictures describe metadata; they cannot verify a file.

Use `file_picture` on a square of at least 20 points. The rounded sheet uses the full 24-unit
grid. Keep the mark below the fold, centred near (12, 14.6), and give it its own silhouette.
`paper` sets the hue and `emblem` draws the mark. Inspect both at 20, 22, 28, 32 and 72 points.

## Missing portraits

A portrait wins. Otherwise `choose` looks for specific mailbox roles and name endings such as
`-list`, `no-reply` or `Newsletter`. These are hints. A name without a hint gets the first and
last initial in display order, keeping each grapheme whole. A bare address gets a person; with
neither an address nor a name, use a question mark. The colour follows the trimmed address
with ASCII case folded. Check the smallest disc at 22 points. Every swatch must give the white
initials and drawings at least 4.5:1 contrast in both appearances.
