# Holtzman

**A live LaTeX preview inside Emacs.** Type in the source and the page beside it updates in a fraction of a
second, with no saving, no compiling and no PDF.

[![License: GPL v3+](https://img.shields.io/badge/license-GPL--3.0--or--later-blue.svg)](LICENSE)
[![Emacs 29.1+](https://img.shields.io/badge/Emacs-29.1%2B-7F5AB6.svg)](https://www.gnu.org/software/emacs/)

![Typing in a Beamer frame: the page on the right follows every keystroke](docs/demo.gif)

Holtzman re-typesets a LaTeX document as you edit it, starting again only from the place you touched, and
shows the page inside Emacs, in the window next to your source, the way
[pdf-tools](https://github.com/vedang/pdf-tools) shows a PDF. Source and page stay in step both ways. Its
engine runs TeX Live's own pdfLaTeX (or XeLaTeX, or LuaLaTeX), unmodified, so the page is the one your final
PDF will have. The ideas come from [TeXpresso](https://github.com/let-def/texpresso), by Frédéric Bour, whose
engine, built with the patches in [`texpresso/`](texpresso/), also works in Holtzman's place.

It was written for Beamer decks, where a full compile takes seconds and you want to see every slide as you
write it, but it works for any LaTeX document.

## Features

- **Live typesetting.** An edit reaches the page in a fraction of a second: 0.06–0.23 s anywhere in a
  120-page deck.
- **Sync in both directions.** The page follows the cursor and the scrolling. Turn the page (`n`/`p`) and the
  source jumps to where that page starts: a Beamer frame's `\begin{frame}`, in whichever `\input` file it
  lives, a `[fragile]` frame's too (never Beamer's `.vrb` copy of it).
- **Click to jump.** Click on the page to go to the source line under the click.
- **Zoom.** `C-c +` and `C-c -` (or Ctrl and the wheel over the page) draw the page larger or smaller, and the
  wheel then scrolls it; `C-c 0` shows the whole page again, `C-c m` hides its white margins.
- **Copy from the page.** Drag across the page to highlight the text and copy it to the kill ring.
- **Errors where you see them.** When the text stops TeX (an unclosed brace, a missing `\end{document}`), a red
  line over the page says what went wrong and where, until you fix it. Other errors are counted in the mode
  line.
- **Your theme's colours.** The page is drawn in the colours of your Emacs theme and follows a theme switch.
- **Whole documents too.** `C-u M-x holtzman` typesets AUCTeX's `TeX-master`, for example a course that
  `\input`s its decks, while you edit one file of it.
- **Slides with the mouse.** Put pictures and text boxes on a Beamer slide, then drag and resize them as in
  Google Slides; the LaTeX source follows as you drag. A strip of slides on the left reorders, copies,
  deletes and adds frames.
- **Edits made on disk too.** When a script or an AI agent writes your files, the page follows: a file open in
  Emacs once Emacs reverts it (`auto-revert-mode` or `global-auto-revert-mode`), an `\input` file not open as
  soon as it is written, if it is in the document's folder or below it.
- **Texinfo manuals too.** A `.texi` file, GNU's documentation format, is typeset with plain TeX's format,
  which `texinfo.tex` is written for, and its `@include` files follow edits as `\input` files do.
- **Terminal Emacs.** In `emacs -nw` the page is drawn as a Sixel picture, in terminals that support it
  (foot, WezTerm, Konsole, xterm).

## Requirements

- Emacs 29.1 or later, graphical, or in a Sixel-capable terminal.
- **The engine**, the program `holtzman`. It is not published yet; until it is, TeXpresso built with the
  patches in [`texpresso/`](texpresso/) works in its place (see [The TeXpresso patches](#the-texpresso-patches)).
- TeX Live (pdfLaTeX, XeLaTeX or LuaLaTeX).
- AUCTeX, only for typesetting a whole document (`C-u`, below).

Tested with Emacs 31.1 (pgtk on Wayland, and `emacs -nw` in foot 1.28) and TeX Live 2026.

## Installation

**1. The engine.** Holtzman's own is not published yet. Until it is, build TeXpresso with the patches. They are applied on the `texpresso-view` branch of
[stefanoconiglio/texpresso](https://github.com/stefanoconiglio/texpresso/tree/texpresso-view), a fork of
TeXpresso:

```sh
git clone -b texpresso-view https://github.com/stefanoconiglio/texpresso
make -C texpresso all
```

Or apply the patch files of this repository to TeXpresso's own `main`:

```sh
git clone https://github.com/let-def/texpresso
git -C texpresso am /path/to/emacs-texpresso-view/texpresso/*.patch
make -C texpresso all
```

Either way, this builds `texpresso/build/texpresso` and `texpresso/build/texpresso-xetex`. TeXpresso's
[INSTALL.md](https://github.com/let-def/texpresso/blob/main/INSTALL.md) lists what the build needs (MuPDF,
SDL2, a TeX distribution).

**2. Load the package.** With `use-package`:

```elisp
(use-package holtzman
  :load-path "/path/to/emacs-texpresso-view"
  :commands holtzman
  :custom
  (holtzman-binary "/path/to/holtzman")  ; or TeXpresso's build/texpresso
  (holtzman-follow-cursor t))           ; the page follows the cursor
```

## Usage

Open a `.tex` (or `.texi`) file and run **`M-x holtzman`**. The page opens to the right. Run the command again in
the same buffer to close it and stop the engine.

With a prefix, **`C-u M-x holtzman`** typesets AUCTeX's `TeX-master`, the whole document the file
belongs to.

In the page's window:

| Key                                       | Action                                    |
|-------------------------------------------|-------------------------------------------|
| `n`, `SPC`, `PageDown`, `↓`, `→`, wheel down | next page                              |
| `p`, `DEL`, `PageUp`, `↑`, `←`, wheel up     | previous page                          |
| click                                     | jump to the source line under the click   |
| drag                                      | highlight the text crossed and copy it    |
| `q`                                       | close the window                          |
| Ctrl and the wheel                        | zoom in or out                            |

A click also selects the page's window, so its keys work at once.

Anywhere, while the view is open:

| Key       | Action                                                                          |
|-----------|---------------------------------------------------------------------------------|
| `C-c +`   | zoom in: the page a quarter larger; the wheel over it then scrolls it, and at its bottom (or top) keeps on to the next page (or the previous one, from its bottom) |
| `C-c -`   | zoom out, down to the whole page                                                |
| `C-c 0`   | the whole page again                                                            |
| `C-c m`   | hide the page's white margins, so its text fills the window, or show them       |

A click on a zoomed page still jumps to the line under it. Beamer slides keep their margins: Beamer paints
the whole page.

## Slides with the mouse

A Beamer deck can be edited as in Google Slides, and the LaTeX source follows.

**On the page.** Put a picture, a text box, a shape or a line on the slide, then drag it where you want it, pull
one of its eight handles to resize it (a picture's corners keep its shape, its sides stretch it), or the round
handle over it to turn it (it stops at multiples of 15°). A line has a handle at each end. While you drag, the
source changes and the engine redraws the slide. A whole drag is one undo. A double click on a text box or a shape
opens a small box under it: type its text there and the slide shows it as you type (it is LaTeX; Return ends a
line, Esc ends the typing).

Everything is done with the mouse:

- **The toolbar** over the page, on a Beamer deck: undo and redo; Text (a text box); Picture ▾ (from your
  computer, in your system's file window; from a panel of recent pictures; or pasted); Shape ▾ (rectangle,
  rounded rectangle, ellipse, diamond, triangle, hexagon, snipped rectangle, trapezium, parallelogram, cylinder;
  an arrow; a callout, a speech and a thought bubble; a cloud, a banner; and tables); Line ▾ (line, arrow, double
  arrow); duplicate, delete, bring to front and send to back for the object selected; Slides (the strip) and ▾ (a
  new slide from a layout, a copy of this one, or deleting it); a power icon, at its right end, turns the slide tools off.
- **Slide tools off.** The toolbar's power icon (or `M-x holtzman-toggle-slide-tools`, or the Slides menu)
  shows the deck as any document: no toolbar and no format bar, no objects to select, a click jumps to the source.
  One button stays in their place, Slide tools, to turn them on again. Nothing in the deck changes;
  `holtzman-slide-tools` set to nil starts with them off.
- **The format bar** under it, for the object selected: Fill, Border and Text colours (a click opens a palette in
  the bar's place), the border's weight and dashes, the text's size, bold, italic and alignment, a bulleted or
  numbered list (each line an item), the text's style (its font, sans serif, serif or monospace; underline and
  strikethrough, `\uline` and `\sout`; line spacing; clearing all of it), and Arrange ▾ (below; also a quarter
  turn, upright, a flip, a drop shadow, opacity); for a line its Colour, weight, dashes and Arrows. Colours are
  written as xcolor expressions (`red!40`, `blue!60!black`). In a narrow window both bars keep their icons and drop
  their words.
- **A right click** on an object: cut, copy, paste, duplicate, delete, order (front, forward, backward, back),
  size, rotate, edit its text, replace a picture by another (its size and crop kept), edit in the source. On
  an empty spot: paste, select all, a text box, a picture, a shape or a line there, and the slide's commands.
- **A slide's own title and text** (what Beamer sets from the frame, not placed with the mouse), as Google
  Slides' placeholders: a double click on either types it where it is; a drag on the text makes it a text box at
  the same place (its LaTeX, unchanged, moved into a node of the slide's layer) and moves it, one undo putting it
  all back; so does the right-click menu's "Make the slide's text a box". The title stays where the theme puts
  it. A text with steps of its own (`\pause`, `\only`, `<2->`…), or a fragile or verbatim frame, stays as it
  is. TeX says where they are (the block's `\pdfsavepos` marks), so a deck gets the block the first time.
- **A slide's own pictures** (an `\includegraphics` in the frame, in a `center`, a `minipage`, a table cell, a
  column or a TikZ node): a drag on one makes it a picture of the slide's layer, the same size at the same place,
  and moves it, one undo putting it all back; so does the right-click menu's "Make this picture a box". Its
  `\includegraphics` leaves a `\tvhole{W}{H}` of its size behind, so nothing else on the slide moves; a TikZ
  node that held it and framed it (`draw`) gives the frame to the new one. A picture drawn by a command of the
  deck's own (`\portrait{file}{caption}`) stays, as do the pictures of a slide with steps of its own.
- **Flipping**: Arrange ▾ → Rotate → Flip mirrors a picture (`\reflectbox`, or `\tvflipv` upside down), turns
  a line's ends across, and points an arrow the other way or a triangle down.
- **Arranging**: shift and a click adds an object to those selected, and a frame dragged from an empty spot
  selects what it touches; several selected move, change look, copy and delete together. Arrange ▾, in the
  format bar or the right-click menu, aligns them (left, centre, right, top, middle, bottom; one alone with the
  slide), centres them on the slide, spreads three or more evenly, and groups them: a click on one of a group
  selects them all. While you drag an object, pink guides show where it lines up with the slide's edges and
  middle or with the other objects, and it snaps there.
- **Cropping a picture**: Crop in its format bar, a double click, or the right-click menu; its handles, bars
  and corners then, cut its sides, the picture keeping its size and place, all of it shown faded inside a dashed
  line as in Google Slides (`\tvcrop{L}{B}{R}{T}{…}`, a TikZ clip in fractions of the picture). Esc, or a click
  elsewhere, ends; "Show all of the picture" takes the crop away.
- **The pointer** over a handle shows which way it drags: a two-headed arrow left and right, or up and down,
  as the object is turned; a hand at a corner and at the round knob (Emacs has no slanted arrow). It keeps that
  shape while the handle is dragged.
- **Tables**: Shape ▾ → Table, or a right click on an empty spot: a `tabular` in a node, its cells typed in the box
  a double click opens.
- **Appearing on a click**: Arrange ▾ → Appear puts an object in at a later click of the presentation (Beamer
  makes a page for each step: `tv appear=2`, and the layer's `\begin{tvlayer}[2]`).
- **The deck**: the toolbar's slide menu (▾ at its right end) also gives the slide a transition (fade, dissolve,
  wipe, push, cover, split, box, glitter: Beamer's `\trans…`, played by viewers that know PDF transitions), a
  background of its own (a colour from the palette, or a picture stretched over it: `\tvbackground{red!20}`, the
  other slides keeping the theme's), the deck a theme, colours and a slide size (16:9, 16:10, 4:3, 3:2, 5:4, 14:9,
  A4: Beamer's `aspectratio`), skips the slide (`\begin{frame}<0>`: it stays in the source and the strip, marked
  "skipped", and makes no page), and presents the deck from this slide (below).
- **Presenting** (`F5`, or the slide menu's "Present from this slide"; `M-x holtzman-slideshow`): the slide
  alone, full screen, black around it, in a frame of its own that opens where Emacs is (move it to the projector as
  any window); in a terminal, the view's frame until the end. Each click of the slide is a step, as Beamer makes
  them (`\pause`, `\uncover<2->`, Appear). Keys, a clicker's among them: → ↓ Space PageDown a step forward
  (a mouse click too), ← ↑ PageUp a step back, `b` or `.` a black screen and back, a slide's number and RET goes to
  it, Esc or `q` ends. Your own frame, where the page was, becomes the presenter's view: where you are (slide 3 of
  12, page 7 of 30), the time since you started and the hour, the slide on display, the next click's page, and the
  slide's speaker notes in large type. The source stays in your frame: what you fix there shows on the slide at
  once. After typing there, click the slide to give it the keys back. "Present as a PDF, in a viewer" makes the PDF with `latexmk`
  and shows it full screen in pdfpc where it is installed, else Evince, else zathura
  (`holtzman-present-command`, `holtzman-present-viewer`).
- **Speaker notes**: the slide menu's Speaker notes opens a window under the slide; what you type there goes into
  the slide's `\note{…}` at once (Beamer leaves notes out of the slides). "Present with speaker notes" makes a
  second PDF beside the deck, `NAME-notes.pdf`, each page the slide and its notes side by side, and shows it in
  pdfpc: the slide on the projector, the notes, the next slide and a clock on your screen. It needs pdfpc.
- **A right click in the strip**: show, skip or show again, duplicate, delete, a new slide after it, move up
  or down.
- **The Slides menu** in the menu bar has all of them.
- **The picture panel** (Picture ▾, Recent pictures) shows small previews of the pictures in the deck's folder,
  its `figures/`, `~/Pictures`, `~/Pictures/Screenshots`, `~/Downloads` and `~/Desktop`
  (`holtzman-picture-folders`), the newest first; a click puts one on the slide.
- A press on an empty spot marks it with a small cross: the next object goes there. On a slide, Meta and a drag
  copies the page's text (a plain drag frames objects there).

The keys, for those who want them:

| Key in the page's window     | Action                                                                   |
|------------------------------|--------------------------------------------------------------------------|
| `i`                          | put a picture (PNG, JPEG, PDF) on the slide, where you last clicked      |
| `C-y`                        | paste: the picture on the clipboard (a screenshot, saved in `figures/`), or the object copied |
| drop a file                  | a picture dragged from a file manager goes where it's dropped            |
| `t`                          | a text box, its text typed in a small box under it                       |
| click on an object           | select it: a blue outline with its handles                               |
| drag an object / a corner    | move it / resize it, its aspect kept                                     |
| arrows                       | move the object selected by half a unit (`C-u` for 2 units); without one, turn pages |
| `+` / `-`                    | make it a tenth larger / smaller                                         |
| `d`, `DEL`, `RET`            | copy it, delete it (onto the kill ring), show it in the source           |
| `]`, `[`                     | bring it forward, send it back                                           |
| `Esc`                        | unselect                                                                 |
| `s`                          | open or close the slide strip                                            |
| `F5`                         | present from this slide, full screen in Emacs (Esc ends)                 |

What goes on a slide is plain TikZ. Each object is a node in the frame's `tvlayer`, centred at `(x,y)` from the
slide's top left corner, in hundredths of the slide's width (`\tvu`), whatever its aspect ratio; `rotate` turns
it about its centre. A line is a node too, as long as its width, drawn from end to end:

```latex
\begin{frame}{Results}
  Text in the flow, as usual.
  \begin{tvlayer}
    \node[tv] at (25,35) {\includegraphics[width=30\tvu]{figures/plot.png}};
    \node[tv,text width=40\tvu,align=left] at (75,25) {A text box};
    \node[tv,tv shape=ellipse,minimum width=24\tvu,minimum height=14\tvu,text width=16\tvu,
          align=center,fill=red!40,rotate=15] at (70,45) {Key point};
    \node[tv,tv line={-{Stealth},line width=1.5pt},minimum width=20\tvu,rotate=-30] at (45,40) {};
  \end{tvlayer}
\end{frame}
```

The first object placed adds the definitions before `\begin{document}`: a short block between
`% holtzman slides: begin` and `end` comments, needing only TikZ (with its shape and shadow libraries)
and `ulem` (for underline and strikethrough, with `normalem`, so `\emph` stays italic), both in every TeX
distribution. So the deck still builds with `pdflatex`, `xelatex` or `lualatex`, with or without this package. A deck with an older block gets the
current one in its place. You can write and edit such nodes by hand too: the mouse finds them all the same,
because TeX writes each object's place and size to its log.

**The slide strip** (`s` in the page's window, or `M-x holtzman-slides`) opens on the left. It shows
every frame of the deck, also those in the files it reads (with `\input`, `\include`, or a command of its own
alone on its line, such as a course's `\deck{chapter}`), each with a small picture of its page and its title.
The slide on display is highlighted.

| Key in the strip      | Action                                                                  |
|-----------------------|-------------------------------------------------------------------------|
| click, `RET`          | show that slide; the source window goes to its frame                    |
| `n` / `p`, `↓` / `↑`  | next / previous slide                                                   |
| `M-↑` / `M-↓`, drag   | move the slide up / down, or to where it's dropped                      |
| `d`                   | copy the slide after itself                                             |
| `DEL`                 | delete the slide (onto the kill ring: `C-y` in the source brings it back) |
| `+`, `a`              | add a slide after this one, from a layout (`holtzman-layouts`)    |
| `g`, `q`              | redraw, close                                                           |

A slide moves with the comment and setting lines right above its `\begin{frame}`, such as a
`\setlength` for that frame. Slides made by a macro (`\AtBeginSection`, a command holding a frame) are not
in the strip, and nothing can be placed on them: there is no `\begin{frame}` of theirs in the deck to edit. While the strip is open, the engine typesets to the end of the deck so that
every slide has its picture. They are made once you pause typing, a few pages at a time and after the page
you are editing, and only the pages that changed are drawn again, so typing never waits for them (on a 644-page
course, all of them took 1.5–2 s of TeXpresso's time at once before, and a letter typed meanwhile waited).

Everything is edited in the source buffers, unsaved, so save them as usual.

## Configuration

| Variable                  | Package         | Default | What it does                                          |
|---------------------------|-----------------|---------|-------------------------------------------------------|
| `holtzman-binary`         | holtzman        | `~/.local/bin/holtzman`, else `holtzman` | the engine: `holtzman`, or a patched `texpresso` |
| `holtzman-arguments`      | holtzman        | `nil`   | extra arguments for the engine, e.g. `("--engine" "xelatex")` |
| `holtzman-follow-cursor`  | holtzman        | `nil`   | `t`: the page follows the cursor                      |
| `holtzman-cell-size`| holtzman  | `nil`   | terminal cell size `(W . H)` in pixels, if the terminal doesn't report it |
| `holtzman-layouts`  | holtzman  | six     | the layouts of a new slide in the strip: `(NAME . FRAME-SOURCE)` |
| `holtzman-picture-folders` | holtzman | `~/Pictures`, … | the folders the picture panel shows, after the deck's own |
| `holtzman-present-command` | holtzman | `latexmk -pdf -synctex=1 …` | the command that makes the PDF to present |
| `holtzman-present-viewer` | holtzman | nil: pdfpc, else Evince, else zathura | the command that shows it full screen (`%f` the PDF, `%p` the page) |
| `holtzman-restart-interval` | holtzman | `30` | seconds within which the engine dying again is not followed by a restart |

## Terminal Emacs

In `emacs -nw` or `emacsclient -t`, Emacs asks the terminal whether it can draw Sixel pictures, how large its
character cells are and which colours it uses. The page then becomes a Sixel picture drawn over its window,
redrawn when the page, the window or the frame changes. Clicks and drags need `xterm-mouse-mode`.

- Inside tmux or zellij, the page shows only if the multiplexer passes Sixel through.
- With no Emacs theme, the page uses the terminal's own colours, and follows a recolouring from outside Emacs
  (a desktop theme switch) once the terminal has the focus again. For Emacs's own text to follow too, keep
  the default face on the terminal's colours:

  ```elisp
  (add-hook 'tty-setup-hook
            (lambda ()
              (set-face-attribute 'default (selected-frame)
                                  :background "unspecified-bg" :foreground "unspecified-fg")))
  ```

Tested in foot 1.28.

## How it works

Holtzman is fast because it never makes a PDF. Its engine runs TeX Live's own TeX, unmodified, inside a small
preloaded layer that serves it the document's files from Emacs's buffers and keeps snapshots of TeX as it reads
them, so an edit re-typesets only from the place it changes. It then draws TeX's page descriptions (DVI, or
XeTeX's XDV) directly.

The engine runs with no window. Emacs asks it to write the page on display as a PNG the size of the Emacs
window (`render-to`), and shows that PNG as an image. A click is sent back as pixel coordinates
(`click-at`), which the engine maps to a source line through SyncTeX; a drag asks for the text between two
points (`select`). Each new image comes with the source line its page starts at, which is how turning a page
moves the source. Scrolling the source sends a SyncTeX search the other way. The PNG lives in
`temporary-file-directory` and is deleted when the view closes or Emacs quits.

The engine reads a file from disk once. A file open in Emacs reaches it from the buffer, as you type; a file
written by another program reaches it when Emacs reverts the buffer, which sends the whole buffer again. For
the files that are not open, the view watches the document's folder and its subfolders (at most 100), and when
a file there changes it asks the engine to read the changed files again (`rescan`).

## The TeXpresso patches

The patches in [`texpresso/`](texpresso/) apply to TeXpresso's `main`; the same commits are the
[`texpresso-view` branch](https://github.com/stefanoconiglio/texpresso/tree/texpresso-view) of the fork. Some are
what this package needs; the others fix bugs found while using it every day.

| Patch | What it does |
|-------|--------------|
| 0004 | **Editor commands**: `render-to` (the page as a PNG), `click-at` (SyncTeX from a click), `select` (text between two points) |
| 0005 | The page's source line, sent with each image |
| 0008, 0011 | The page as a Sixel picture, for terminal Emacs |
| 0010 | A theme change recolours the page at once |
| 0003 | Text can be copied from XeTeX output (characters recovered from each font's character map) |
| 0001, 0002 | Reruns: an edit during a rerun no longer stops TeX for good or crashes TeXpresso (upstream: [let-def/texpresso#163](https://github.com/let-def/texpresso/pull/163)) |
| 0012 | Memory: TeXpresso no longer keeps a copy of every file each time TeX starts over (upstream: [let-def/texpresso#165](https://github.com/let-def/texpresso/pull/165)) |
| 0006 | Edits to an `\input` file always show (it was read from disk once the buffer's length differed) |
| 0007 | A document that stops TeX is no longer reported as a crash |
| 0009 | Snapshots spread over the whole document: in a 120-page deck, an edit anywhere shows in 0.06–0.23 s instead of up to 2.6 s |
| 0013, 0014, 0015 | Cleanup: snapshots end with TeXpresso, finished TeX runs are reaped, a cache loop fixed |
| 0016 | Texinfo files are typeset with plain XeTeX's format instead of LaTeX's |
| 0017 | A `thumbnails` command: every page as a small PNG for the slide strip, TeX typesetting to the end meanwhile |
| 0018 | A picture clipped with adjustbox's `clip` is drawn clipped, and no longer kills TeXpresso; a clip a page never closes is closed at its end |
| 0019 | A picture found in the TeX tree (texmf), not beside the document, is drawn: a PNG or JPEG was left out of the page, a PDF gave TeX an error |
| 0020 | A picture cut by `\includegraphics[trim=…,clip]` is drawn cut, as XeTeX draws it, not whole and squeezed; a PDF picture so cut no longer kills TeXpresso |
| 0022 | With `crop` on, the page written for the editor is cut to what is drawn on it (its white margins hidden); TeXpresso's own window only was cut before |
| 0021 | A picture not cut fills its box whatever resolution its file gives (a JPEG with an Exif resolution was drawn at a quarter of its size after 0020) |
| 0023 | The slide strip's pictures are made a few pages at a time, after the page on display, and the pages unchanged since are not drawn again: an edit's page no longer waits for them |
| 0024 | A page's source line is never in a file TeX wrote itself during the run: a fragile frame's page names its line in the document, not Beamer's `.vrb` copy (which the editor would open stale, or not at all) |
| 0025 | An edit made just as TeX starts a snapshot no longer aborts TeXpresso (a rollback now forgets the connection of a snapshot it drops) |

## Notes and limitations

- If the engine dies, the view starts it again by itself at the source window's page, and says so in the echo area;
  if it dies again within `holtzman-restart-interval` seconds it stays down (`M-x holtzman` starts it).
- Holtzman is a preview: build the final PDF with your usual command (pdflatex, lualatex, latexmk).
- The engine typesets with pdfLaTeX unless told otherwise (`holtzman-arguments`: `("--engine" "xelatex")` or
  `("--engine" "lualatex")`), in DVI mode: microtype's font expansion, which exists only in PDF mode, is off,
  so a paragraph may break differently from your PDF where you use it. With TeXpresso as the engine, XeTeX
  only.
- The engine runs no other program: `\write18` (shell escape) is off, so minted and TikZ externalization cannot
  make new files; BibTeX or Biber must be run by hand for a key cited for the first time;
  a Texinfo manual's index stays empty, since `texindex` is not run. Copying text from a Texinfo
  page loses the ff and fi ligatures of its Computer Modern fonts.
- Reruns are on: after a pause, if the `.aux` file changed, the engine typesets once more, as a second
  pdflatex run would (references, the table of contents, Beamer's total slide count).
- A whole document (`C-u`) is slower to start and uses more memory: on a 644-page course, 28 s to reach page
  422 and about 850 MB. Later edits take 0.1–0.25 s.
- With `pixel-scroll-precision-mode` on, the mouse wheel over the page scrolls instead of turning pages.
- If [pdf-view-scroll-sync](https://github.com/stefanoconiglio/emacs-pdf-view-scroll-sync) is on in the buffer,
  it is turned off when the view opens, so that saving does not also compile with latexmk.

## Related projects

- [TeXpresso](https://github.com/let-def/texpresso): the engine whose ideas Holtzman follows, with modes for Emacs, Neovim and Zed.
- [texpresso-vscode](https://github.com/DominikPeters/texpresso-vscode): TeXpresso in VS Code, by Dominik
  Peters, with an in-editor preview in the works.
- [pdf-tools](https://github.com/vedang/pdf-tools): the PDF viewer whose way of working this package follows.

## License

GPL-3.0-or-later, see [LICENSE](LICENSE). The patches in `texpresso/` are for TeXpresso and under its licence
(MIT).
