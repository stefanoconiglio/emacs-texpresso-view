;;; holtzman.el --- Holtzman: LaTeX typeset as you type, its page inside Emacs  -*- lexical-binding: t -*-

;; Author: Stefano Coniglio
;; URL: https://github.com/stefanoconiglio/emacs-texpresso-view
;; Version: 0.1
;; Package-Requires: ((emacs "29.1"))
;; Keywords: tex
;; SPDX-License-Identifier: GPL-3.0-or-later

;; This program is free software: you can redistribute it and/or modify it
;; under the terms of the GNU General Public License as published by the Free
;; Software Foundation, either version 3 of the License, or (at your option)
;; any later version.  See the file LICENSE.

;;; Commentary:

;; Holtzman re-typesets a LaTeX document as you type and shows its page
;; inside Emacs, in the window to the right of the source, the way pdf-tools
;; shows a PDF.  Its engine, the program `holtzman' (`holtzman-binary'), runs
;; TeX Live's own pdfLaTeX (XeLaTeX or LuaLaTeX by `holtzman-arguments') and
;; keeps snapshots of TeX as it reads the document, so an edit is typeset
;; again only from the place it touches; it draws the page itself, with no
;; PDF made, which is why it is fast.  The ideas are TeXpresso's
;; (https://github.com/let-def/texpresso), whose patched engine also still
;; speaks to this package.
;;
;; M-x holtzman in a LaTeX buffer: Holtzman on that file, with no window
;; of its own, and its page on the right, following the cursor and updating
;; as you type.  Run it again to close it.  With a prefix argument (C-u), it
;; typesets AUCTeX's `TeX-master', the whole document the file is part of,
;; and the page follows that file the same way.  In the page's window: a click
;; jumps to the source line under it (or says there is none); a drag copies
;; the text it crosses, highlighted on the page; n / p (or PageDown / PageUp,
;; the arrows, SPC / DEL, the mouse wheel) turn the pages; q closes the
;; window.  A click also selects the page's window, so its keys work at
;; once.  The page fits its window, in the colours of the Emacs theme (a
;; terminal's own when Emacs has none there), and follows a theme switched.
;; Zoom, anywhere while the view is open: C-c + and C-c - (Ctrl and the
;; wheel over the page) draw it larger or smaller, the wheel then scrolling
;; it and turning the page at its end; C-c 0 the whole page again; C-c m
;; hides its white margins.
;;
;; Scroll sync, both ways: a page turned brings its source to the top of the
;; source window (a beamer frame's \begin{frame}, in whichever file it is); a
;; scroll of the source brings the page of the line at its top.  Moving the
;; cursor brings the cursor's page, as `holtzman-follow-cursor' does.
;;
;; Errors: when the text stops TeX (a brace left open to the end of the
;; file, a missing \end{document}), a red line over the page says so and
;; why, until the text is mended; other errors are counted in the page
;; window's mode line.
;;
;; In a text terminal (`emacs -nw', `emacsclient -t'), in one that draws
;; Sixel pictures (foot, WezTerm, Konsole, xterm -ti vt340…), the page is a
;; Sixel picture drawn over its window, which Emacs leaves blank, the
;; window's size after a zoom too; clicks and drags work with
;; `xterm-mouse-mode'.  A text terminal without Sixel gets
;; an error.  Where Emacs has no theme there, the page takes the terminal's
;; colours, and follows them when the terminal is recoloured from outside
;; (a desktop theme switch), once it has the focus again.
;;
;; Slides with the mouse, as in Google Slides: on a Beamer deck a toolbar
;; over the page (undo, redo, a text box, a picture from your computer, from
;; a panel of recent pictures or pasted, duplicate, delete, front, back,
;; the slide strip, a new slide), a right-click menu on the slide and a
;; Slides menu in the menu bar; the power icon at the toolbar's end turns
;; the slide tools off, the deck shown as any document.  A click selects an object, a drag moves
;; it, its eight handles resize it, and the source follows as it moves (one
;; undo).  Keys do some of it: i a picture where you last clicked (C-y
;; pastes, or drop a file), t a text box, the arrows nudge, + and -
;; resize, d copies, DEL deletes, RET shows it in the source, ] and [
;; bring it forward and back.  An object is a TikZ node in the frame's
;; tvlayer, centred at a place given from the slide's top left corner in
;; hundredths of its width: plain LaTeX, defined once before
;; \begin{document}.  Shapes and lines come from the toolbar too; a round
;; handle turns an object; the format bar under the toolbar sets fill,
;; border, weight, dash, text colour, size, bold, italic, alignment and
;; opacity; a double click types an object's text on the slide.  Shift and
;; a click, or a frame dragged on an empty spot, select several, which move
;; and change together; Arrange aligns, centres, spreads and groups them,
;; and makes them appear at a later click; a dragged object snaps to
;; guides; over a handle the pointer shows which way it drags.  Text gets
;; a font, underline, strikethrough, lists and line spacing; objects a flip
;; and a drop shadow; sixteen shapes come from the Shape menu.  A slide
;; gets a background of its own and
;; speaker notes, typed in a window under it; its own title and text are
;; typed where they are, and the text dragged becomes a box.  A picture
;; is cropped by its handles (a double click), all of it shown faded, and
;; tables come from the Shape menu.  The slide menu gives a slide a transition, the deck a theme,
;; skips a slide, and presents the deck (F5): in Emacs, full screen, the
;; steps a click each, edits to the source shown at once.  s opens the slide strip on the left
;; (`holtzman-slides'): every frame with a small picture of its page
;; and its title, to show, move (M-up, M-down or a drag), copy, delete and
;; add from a layout (`holtzman-layouts').
;;
;; Edits made on disk by another program (a script, an AI agent) show too:
;; to a file open in Emacs once it is reverted (`auto-revert-mode',
;; `global-auto-revert-mode'), to one not open as soon as it is written, if
;; it is in the document's folder or below.
;;
;; Texinfo: in a .texi file, the manual is typeset with plain XeTeX's
;; format, which texinfo.tex is written for, and
;; edits to it and to the files it @includes reach the page as LaTeX's do.
;; Its index stays empty: texindex is not run.
;;
;; It needs the engine `holtzman' installed (`holtzman-binary'); TeXpresso
;; built with the patches in the folder texpresso/ of this package's
;; repository works in its place.

;;; Code:

(require 'subr-x)
(require 'filenotify)
(require 'format-spec)
(require 'svg)
(require 'dnd)
(eval-when-compile (require 'cl-lib))

;;; The engine's client: the process, the buffers' changes, its messages.
;;;
;;; Holtzman (the engine, `holtzman-binary') reads s-expressions on its standard
;;; input and writes them on its standard output.  This part starts it, keeps the
;;; source buffers in step with it (each change sent as byte offsets), and reads
;;; its messages.  It follows TeXpresso's own Emacs client, texpresso.el, which
;;; carries this notice:
;;;
;;;   Copyright (C) 2023 Frédéric Bour.  Permission is hereby granted, free of
;;;   charge, to any person obtaining a copy of this software and associated
;;;   documentation files (the "Software"), to deal in the Software without
;;;   restriction, including without limitation the rights to use, copy, modify,
;;;   merge, publish, distribute, sublicense, and/or sell copies of the Software,
;;;   and to permit persons to whom the Software is furnished to do so, subject
;;;   to the following conditions: The above copyright notice and this
;;;   permission notice shall be included in all copies or substantial portions
;;;   of the Software.  THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY
;;;   KIND, EXPRESS OR IMPLIED.

(defcustom holtzman-binary
  (let ((local (expand-file-name "~/.local/bin/holtzman")))
    (if (file-executable-p local) local "holtzman"))
  "The engine Holtzman runs: its path, or a command on the variable `exec-path'."
  :group 'tex
  :risky t
  :type 'file)

(defcustom holtzman-arguments nil
  "Extra command-line arguments for the engine, e.g. (\"--engine\" \"xelatex\")."
  :type '(repeat string)
  :group 'tex)

(defcustom holtzman-follow-cursor nil
  "Non-nil: the page follows the cursor in the source."
  :group 'tex
  :type 'boolean)

(defcustom holtzman-follow-edition nil
  "Non-nil: the page follows the place being edited."
  :group 'tex
  :type 'boolean)

(defvar holtzman--process nil
  "The engine's process, the latest started (it may be dead).
It carries a property `marker': a fresh cons each time the engine forgets what
it was sent, which tells a buffer to send itself whole again.")

(defun holtzman--send (&rest value)
  "Send VALUE to the engine as an s-expression."
  (process-send-string holtzman--process (prin1-to-string value)))

(defvar-local holtzman--state nil
  "The buffer's place in the engine: nil, or (FILE PROCESS MARKER).
A change is sent alone only while all three are those of the last full send.")

(defvar-local holtzman--before-change nil
  "(START END TEXT) of the change about to happen: the bytes it removes.")

(define-minor-mode holtzman-tracking-mode
  "Send the source buffers' changes to the engine as they are typed."
  :init-value nil
  :global nil
  :group 'tex
  (if holtzman-tracking-mode
      (progn
        (add-hook 'after-change-functions #'holtzman--after-change)
        (add-hook 'before-change-functions #'holtzman--before-change)
        (add-hook 'post-command-hook #'holtzman--post-command))
    (remove-hook 'after-change-functions #'holtzman--after-change)
    (remove-hook 'before-change-functions #'holtzman--before-change)
    (remove-hook 'post-command-hook #'holtzman--post-command)))

(define-minor-mode holtzman-sync-mode
  "Send this buffer's changes to the engine although it is not a TeX buffer."
  :init-value nil
  :global nil
  :group 'tex
  (setq holtzman--state nil))

(defvar-local holtzman--output-bound nil)
(defvar-local holtzman--output-timer nil)

(defun holtzman--enabled-p ()
  "Non-nil if the engine runs and the current buffer is sent to it."
  (and (process-live-p holtzman--process)
       (or holtzman-sync-mode (derived-mode-p 'tex-mode))))

(defun holtzman-move-to-cursor (&optional position)
  "Show the page of POSITION (or point)."
  (interactive)
  (when (holtzman--enabled-p)
    (holtzman--send 'synctex-forward (buffer-file-name) (line-number-at-pos position t))))

(defun holtzman--output-truncate (buffer)
  "Cut the output BUFFER to its last known end."
  (with-current-buffer buffer
    (when holtzman--output-timer
      (cancel-timer holtzman--output-timer))
    (when (and holtzman--output-bound (<= holtzman--output-bound (point-max)))
      (let ((inhibit-read-only t))
        (delete-region holtzman--output-bound (point-max))))))

(defun holtzman--output-schedule-truncate (point)
  "Cut the current output buffer to POINT in a second (not at every message)."
  (when holtzman--output-timer
    (cancel-timer holtzman--output-timer))
  (setq holtzman--output-bound point)
  (setq holtzman--output-timer
        (run-with-timer 1 nil #'holtzman--output-truncate (current-buffer))))

(defun holtzman--before-change (start end)
  "Keep the text between START and END: its bytes are what the change removes."
  (when (holtzman--enabled-p)
    (setq holtzman--before-change
          (list start end (buffer-substring-no-properties start end)))))

(defun holtzman--after-change (start end removed)
  "Send the change: REMOVED characters at START replaced by START..END.
Offsets go as bytes; a buffer the engine does not hold yet is sent whole."
  (when (holtzman--enabled-p)
    (let ((filename (nth 0 holtzman--state))
          (process (nth 1 holtzman--state))
          (marker (nth 2 holtzman--state))
          (bstart (nth 0 holtzman--before-change))
          (bend (nth 1 holtzman--before-change))
          (btext (nth 2 holtzman--before-change))
          same-process)
      (setq same-process
            (and (eq filename (buffer-file-name))
                 (eq process holtzman--process)
                 (eq marker (process-get holtzman--process 'marker))))
      (if (and same-process bstart (<= bstart start (+ start removed) bend))
          (let ((ofs (- start bstart)))
            (holtzman--send 'change filename (1- (position-bytes start))
                            (string-bytes (substring btext ofs (+ ofs removed)))
                            (buffer-substring-no-properties start end)))
        (when (process-live-p process)
          (process-send-string process (prin1-to-string (list 'close filename))))
        (setq holtzman--state
              (list (buffer-file-name) holtzman--process
                    (process-get holtzman--process 'marker)))
        (holtzman--send 'open (buffer-file-name)
                        (buffer-substring-no-properties (point-min) (point-max))))
      (when holtzman-follow-edition
        (holtzman--send 'synctex-forward (buffer-file-name) (line-number-at-pos nil t))))))

(defun holtzman--post-command ()
  "After a command, show the cursor's page if `holtzman-follow-cursor'."
  (when holtzman-follow-cursor
    (holtzman-move-to-cursor)))

(defun holtzman--stderr-filter (process text)
  "Keep the engine PROCESS's TEXT on stderr in its buffer, about the last 50 KB."
  (let ((buffer (process-buffer process)))
    (when buffer
      (with-current-buffer buffer
        (save-excursion
          (when (> (point-max) 49152)
            (delete-region (point-min) 16384))
          (goto-char (point-max))
          (insert text))))))

(defun holtzman--display-output (buffer)
  "Show BUFFER in a small window at the bottom."
  (display-buffer-at-bottom buffer '(nil (allow-no-window . t) (window-height . 0.2))))

(defun holtzman--get-output-buffer (name &optional force)
  "The buffer of the engine's channel NAME: `out' (TeX's terminal) or `log'.
Made if FORCE, else nil when there is none."
  (let* ((fullname (pcase name
                     ('out "*holtzman-out*")
                     ('log "*holtzman-log*")
                     (_ (error "Holtzman: unknown output %S" name))))
         (buffer (get-buffer fullname)))
    (when (and (not buffer) force)
      (setq buffer (get-buffer-create fullname))
      (with-current-buffer buffer
        (setq buffer-read-only t
              buffer-undo-list t)
        (when (eq name 'out)
          (compilation-mode)
          (holtzman--display-output buffer))))
    buffer))

(defun holtzman-display-output ()
  "Show TeX's terminal output in a small window."
  (interactive)
  (holtzman--display-output (holtzman--get-output-buffer 'out 'force)))

(defun holtzman--stdout-dispatch (process expr)
  "Act on the engine PROCESS's message EXPR."
  (pcase (car expr)
    ('reset-sync
     (process-put process 'marker (cons nil nil)))
    ('truncate
     (let ((buffer (holtzman--get-output-buffer (nth 1 expr))))
       (when buffer
         (with-current-buffer buffer
           (let ((pos (byte-to-position (1+ (nth 2 expr)))))
             (when pos
               (holtzman--output-schedule-truncate pos)))))))
    ('append
     (with-current-buffer (holtzman--get-output-buffer (nth 1 expr) 'force)
       (let ((inhibit-read-only t)
             (pos (byte-to-position (1+ (nth 2 expr))))
             (text (nth 3 expr))
             (window (get-buffer-window))
             lines endpos)
         (setq endpos (+ pos (length text)))
         (unless (and (>= (point-max) endpos)
                      (string= text (buffer-substring pos endpos)))
           (goto-char pos)
           (setq lines (line-number-at-pos pos))
           (insert text)
           (setq lines (- (line-number-at-pos (point)) lines))
           (when (> lines 0)
             (save-excursion
               (let ((beg (point)))
                 (forward-line lines)
                 (delete-region beg (point)))))
           (when window
             (with-selected-window window
               (goto-char (1- (point-max)))
               (recenter -1))))
         (holtzman--output-schedule-truncate endpos))))
    ('flush
     (dolist (buffer (list (holtzman--get-output-buffer 'out)
                           (holtzman--get-output-buffer 'log)))
       (when buffer (holtzman--output-truncate buffer))))
    ('synctex
     (let* ((fname (nth 1 expr))
            (buf (and (file-exists-p fname) (find-file fname))))
       (if buf
           (with-current-buffer buf
             (goto-char (point-min))
             (forward-line (1- (nth 2 expr)))
             (switch-to-buffer buf))
         (message "Holtzman: unknown file %s" fname))))
    ((or 'input-file 'lookup-file))
    (_ (message "Holtzman: unknown message %S" expr))))

(defun holtzman--stdout-filter (process text)
  "Read the engine PROCESS's messages in TEXT, keeping an unfinished one for later."
  (let ((prefix (process-get process 'buffer)))
    (when prefix (setq text (concat prefix text))))
  (let ((pos 0))
    (condition-case nil
        (while t
          (let ((result (read-from-string text pos)))
            (setq pos (cdr result))
            (condition-case-unless-debug err
                (holtzman--stdout-dispatch process (car result))
              (error (message "Holtzman: %S while reading %S" err (car result))))))
      (end-of-file
       (process-put process 'buffer (substring text pos))))))

(defun holtzman--enable-theme (&rest _)
  "After a theme is enabled, tell the engine its colours (`holtzman--send-theme')."
  (when (process-live-p holtzman--process)
    (holtzman--send-theme)))

(advice-add 'enable-theme :after #'holtzman--enable-theme)

(defun holtzman--make-process (&rest command)
  "Start the engine with COMMAND (lists are joined), the previous one stopped."
  (when (consp (car-safe command))
    (setq command (apply #'append command)))
  (when (process-live-p holtzman--process)
    (kill-process holtzman--process))
  (let ((stderr (get-buffer-create "*holtzman-stderr*")))
    (with-current-buffer stderr (setq buffer-undo-list t))
    (dolist (buffer (list (holtzman--get-output-buffer 'out 'force)
                          (holtzman--get-output-buffer 'log)))
      (let ((inhibit-read-only t))
        (when buffer
          (with-current-buffer buffer
            (delete-region (point-min) (point-max))))))
    (setq holtzman--process
          (make-process :name "holtzman"
                        :stderr stderr
                        :connection-type 'pipe
                        :command command))
    (set-process-filter (get-buffer-process stderr) #'holtzman--stderr-filter)
    (set-process-filter holtzman--process #'holtzman--stdout-filter)
    (process-put holtzman--process 'marker (cons nil nil))
    (holtzman--send-theme)))

(defun holtzman--launch (file)
  "Start the engine on FILE, the source buffers tracked."
  (unless holtzman-tracking-mode
    (holtzman-tracking-mode 1))
  (condition-case err
      (holtzman--make-process (list holtzman-binary) holtzman-arguments
                              (list (expand-file-name file)))
    (file-missing
     (message "Holtzman: cannot start %s (%S): set `holtzman-binary'"
              holtzman-binary (cdr err)))))

(defconst holtzman-buffer-name "*Holtzman*"
  "Name of the buffer showing the page.")

(defvar holtzman--size nil
  "What was last asked of Holtzman: (FILE WIDTH HEIGHT), in pixels.")

(defvar holtzman--source nil
  "The buffer whose file Holtzman shows.")

(defvar holtzman--root nil
  "The file Holtzman typesets: the source's own, or its `TeX-master'.")

(defvar holtzman--image nil
  "The image on display, to free it from the image cache when replaced.")

(defvar holtzman--png nil
  "The page on display in a graphical frame: (DATA WIDTH HEIGHT), its PNG.")

(defvar holtzman--png-file nil
  "The file Holtzman wrote the page on display to, while it holds it.")

(defvar holtzman--page-source nil
  "Where the page on display starts in the source: (FILE LINE), or nil.")

(defvar holtzman--selected nil
  "The object selected on the page on display: its number, from 1, or nil.")

(defvar holtzman--outline nil
  "The outline drawn while an object is dragged: (X Y W H) in slide units.")

(defcustom holtzman-slide-tools t
  "Whether a Beamer deck's page has the slide tools.
Nil shows the deck as any document, with no toolbar, no format bar and
no objects to select: a click jumps to the source.  The tab line keeps
one button that turns them on again (`holtzman-toggle-slide-tools')."
  :type 'boolean
  :group 'tex)

(defvar holtzman--anchor nil
  "Where on the slide the last click was, in slide units: (X . Y), or nil.
New objects go there.")

(defvar holtzman--palette nil
  "The colour being picked in the format bar, or nil.
One of `fill', `border', `text', `line'.")

(defvar holtzman--format-cache nil
  "The format bar last made, and what it was made from: (KEY . STRING).")

(defvar holtzman--editor nil
  "The text being typed on the slide: (FRAME BUFFER BEG END), or nil.
FRAME is its child frame, or nil; BEG and END mark the text in the source.")

(defvar holtzman--typing-flow nil
  "Non-nil while the slide's own title or text is typed: its outline is drawn.")

(defvar holtzman--cropping nil
  "The picture being cropped: its number, or nil.")

(defvar holtzman--crop-full nil
  "All of the picture being cropped: (K . CORNERS), its corners on the slide.
Taken once when cropping starts, from TeX's box and the source's crop
then in step, and kept while it lasts: a crop never moves the picture,
and TeX's box lags behind each crop written while the mouse drags.")

(defvar holtzman--drag-pointer nil
  "The mouse pointer's shape while a handle is dragged, or nil.")

(defvar holtzman--also nil
  "The other objects selected: (PRIMARY . NUMBERS), PRIMARY the one selected with.")

(defvar holtzman--outlines nil
  "The outlines drawn while several objects are dragged: boxes.")

(defvar holtzman--band nil
  "The frame being dragged around objects to select them: (X Y W H), or nil.")

(defvar holtzman--guides nil
  "The guides a dragged object snaps to: ((x . X) (y . Y)…), drawn as lines.")

(defvar holtzman--waiting nil
  "When the last change of a drag went to Holtzman, until its page comes.")

(defvar holtzman--thumbs-dir nil
  "The folder where Holtzman writes the strip's pictures, page-N.png.")

(defvar holtzman--thumbs nil
  "The strip's pictures: ((FILE PAGE WIDTH HEIGHT SOURCE LINE) …).")

(defvar holtzman--thumbs-new nil
  "The pictures of the request under way, newest first.")

(defvar holtzman--thumbs-pending nil
  "When the pictures were last asked for, until Holtzman has sent them.")

(defvar holtzman--thumbs-timer nil
  "The timer that asks Holtzman for the strip's pictures again.")

(defvar holtzman--strip-timer nil
  "The timer that draws the strip again.")

(defvar holtzman--strip-frames nil
  "The frames the strip shows: ((BUFFER BEG END TITLE) …), BEG a marker.")

(defvar holtzman-cell-size nil
  "The size of a terminal's character cell, (WIDTH . HEIGHT) in pixels.
Nil asks the terminal; set it if the terminal does not answer.")

(defvar holtzman--sixel nil
  "The page as a Sixel picture: (DATA WIDTH HEIGHT).")

(defvar holtzman--sixel-drawn nil
  "Where the picture was last drawn: (FRAME COLUMN ROW WIDTH HEIGHT), or nil.")

(defvar holtzman--sixel-timer nil
  "The pending drawing of the picture.")

(defvar holtzman--sixel-again nil
  "Non-nil when the picture must be drawn even where it already is.")

(defvar holtzman--sixel-dirty nil
  "Non-nil when a command ran since the picture was drawn.")

(defvar holtzman--sixel-idle-timer nil
  "Draws the picture again once Emacs is idle after commands.")

(defvar holtzman--sixel-around nil
  "What the windows Emacs may scroll showed when the picture was drawn.")

(defvar holtzman--sixel-repair nil
  "Non-nil when the frame must be drawn again with the picture.")

(defvar holtzman--sixel-held nil
  "The terminal told to hold its screen until the picture is drawn, or nil.")

(defvar holtzman--presenting nil
  "The presentation under way in Emacs: (WINDOW FRAME RESTORE), or nil.
WINDOW shows the slide; FRAME is the frame made for it, nil in a text
terminal, where the view's own frame is taken; RESTORE, a function, puts
back what the presentation covered.")

(defvar holtzman--blank nil
  "Non-nil while a presentation shows a black screen.")

(defun holtzman--window ()
  "The window showing the page, if any: the presentation's while it lasts."
  (let ((win (car holtzman--presenting)))
    (if (window-live-p win)
        win
      (get-buffer-window holtzman-buffer-name t))))

(defun holtzman--tty-p (&optional win)
  "Non-nil if WIN, by default the page's window, is in a text terminal.
The page is then a Sixel picture drawn over the window."
  (let ((win (or win (holtzman--window))))
    (and win (not (display-images-p (window-frame win))))))

(defun holtzman--file ()
  "The file Holtzman writes the page to: a PNG, or Sixel in a terminal."
  (expand-file-name (format "holtzman-%d.%s" (emacs-pid)
                            (if (holtzman--tty-p) "six" "png"))
                    temporary-file-directory))

(defun holtzman--delete-files ()
  "Delete the page's files: the PNG, the Sixel and their unfinished copies.
A view moved between a graphical and a terminal frame wrote both."
  (let ((base (expand-file-name (format "holtzman-%d" (emacs-pid))
                                temporary-file-directory)))
    (dolist (file (delete-dups
                   (delq nil (list (car holtzman--size)
                                   (concat base ".png") (concat base ".six")))))
      (dolist (f (list file (concat file ".tmp")))
        (when (file-exists-p f)
          (ignore-errors (delete-file f)))))))

(add-hook 'kill-emacs-hook #'holtzman--delete-files)

(defvar holtzman--zoom)
(defvar holtzman--zoom-keys)
(defvar holtzman--margins-hidden)

(defun holtzman--send-size (&rest _)
  "Ask Holtzman for the page at the size of its window; stop when it has none.
In a terminal, the size is `holtzman--sixel-size'; while the
terminal is asked its cells again (after a zoom), nothing is sent: the
answer sends it."
  (when (process-live-p holtzman--process)
    (let* ((win (holtzman--window))
           (tty (and win (holtzman--tty-p win)))
           (size (cond (tty
                        (cons (holtzman--file) (holtzman--sixel-size win)))
                       (win
                        ;; zoomed, a box that many times the window's: the
                        ;; page grows as much, and its window scrolls it
                        (let ((z (if holtzman--presenting 1.0 holtzman--zoom)))
                          (list (holtzman--file)
                                (round (* z (window-body-width win t)))
                                (round (* z (window-body-height win t)))))))))
      (unless (or (and tty (holtzman--cell-check (window-frame win)))
                  (equal size holtzman--size))
        (setq holtzman--size size)
        (if size
            (apply #'holtzman--send 'render-to size)
          (holtzman--send 'render-to "" 0 0))))))

(defvar-local holtzman--stop-line nil
  "The red line over the page saying TeX stopped, or nil.")

(defvar-local holtzman--page-text nil
  "The page's part of the mode line: \" PAGE/COUNT\".")

(defvar-local holtzman--errors-text nil
  "The errors' part of the mode line: \" · N errors\", or nil.")

(defun holtzman--show (file page count width height &optional source line)
  "Show the PNG FILE, page PAGE (from 0) of COUNT, WIDTH x HEIGHT pixels.
SOURCE and LINE: where the page starts in the source, if Holtzman knows."
  (holtzman--page-shown page source line)
  (let ((buf (get-buffer holtzman-buffer-name)))
    (cond
     ((not (and buf (file-readable-p file))))
     ((string-suffix-p ".six" file)
      (setq holtzman--sixel
            (list (with-temp-buffer
                    (set-buffer-multibyte nil)
                    (insert-file-contents-literally file)
                    (buffer-string))
                  width height))
      (with-current-buffer buf
        (when (holtzman--window)
          (holtzman--sixel-rows (window-body-height (holtzman--window))))
        (setq holtzman--page-text (format " %d/%d" (1+ page) count))
        (holtzman--mode-line))
      (holtzman--sixel-schedule t))
     (t
      (setq holtzman--png-file file
            holtzman--png
            (list (with-temp-buffer
                    (set-buffer-multibyte nil)
                    (insert-file-contents-literally file)
                    (buffer-string))
                  width height))
      (with-current-buffer buf
        (setq holtzman--page-text (format " %d/%d" (1+ page) count))
        (holtzman--mode-line))
      (holtzman--header-update)
      (holtzman--draw-page)))))

(defun holtzman--draw-page ()
  "Show the page on display in its window, the object selected outlined.
While presenting, the page alone, or nothing while the screen is black."
  (let ((buf (get-buffer holtzman-buffer-name)))
    (when (and buf holtzman--png)
      (pcase-let ((`(,data ,width ,height) holtzman--png))
        (with-current-buffer buf
          (let ((inhibit-read-only t))
            (when holtzman--image
              (image-flush holtzman--image t))
            (setq holtzman--image
                  (if holtzman--presenting
                      (create-image data 'png t :scale 1.0 :width width :height height)
                    (holtzman--page-image data width height)))
            (erase-buffer)
            ;; Centre the page in its window: Holtzman fits it to the window,
            ;; so one side is filled and the other has room to share out.
            (let* ((win (holtzman--window))
                   (left (if win (max 0 (/ (- (window-body-width win t) width) 2)) 0))
                   (top (if win (max 0 (/ (- (window-body-height win t) height) 2)) 0)))
              (when (> top (frame-char-height (and win (window-frame win))))
                (insert (propertize " " 'display `(space :width (1) :height (,top)))
                        "\n"))
              (when (> left 0)
                (insert (propertize " " 'display `(space :width (,left))))))
            (unless holtzman--blank
              (insert-image holtzman--image)
              ;; an image's own keys (Ctrl and the wheel scale it alone) would
              ;; come before the page's: its zoom
              (remove-text-properties (1- (point)) (point) '(keymap nil)))
            (goto-char (point-min))
            (holtzman--scroll-fit (holtzman--window) width height)))
        (when holtzman--presenting
          (holtzman--presenter-draw))))))

;;; Zoom: Holtzman draws the page into a box `holtzman--zoom' times
;;; the window's, and the window scrolls the picture as image-mode does,
;;; by its vscroll and hscroll; a click is measured on the picture, its
;;; part scrolled out of sight included, so it needs nothing more.

(defvar holtzman--page)

(defvar holtzman--zoom 1.0
  "How many times the page is drawn larger than its window holds it whole.")

(defvar holtzman--zoom-keys nil
  "Non-nil while a view is open: the zoom keys work in every buffer.")

(defvar holtzman--margins-hidden nil
  "Non-nil while Holtzman cuts the page to what is drawn on it.")

(defvar holtzman--drawn-size nil
  "The size of the page last drawn, (WIDTH . HEIGHT): a new size keeps the place.")

(defvar holtzman--drawn-page nil
  "The page last drawn: on another, the window scrolls back to its top.")

(defvar holtzman--scroll-to-bottom nil
  "Non-nil when the next page drawn shows its bottom: the wheel went up a page.")

(defvar holtzman--edge-time nil
  "When the wheel first pushed against the page's top or bottom, or nil.")

(defun holtzman--scroll-max (win width height)
  "How far WIN can scroll a page WIDTH x HEIGHT: (PIXELS-DOWN . COLUMNS-RIGHT)."
  (cons (max 0 (- height (window-body-height win t)))
        (max 0 (ceiling (- width (window-body-width win t))
                        (float (frame-char-width (window-frame win)))))))

(defun holtzman--scroll-fit (win width height)
  "Keep WIN's scroll of the page, now WIDTH x HEIGHT, at the same place, in bounds.
A page of another size (zoomed, the window resized) keeps the same
fraction of itself above and to the left of the window."
  (when (and win (not (holtzman--tty-p win)))
    (let* ((max (holtzman--scroll-max win width height))
           (old holtzman--drawn-size)
           (v (window-vscroll win t))
           (h (window-hscroll win)))
      (when (and old (not (equal old (cons width height))))
        (setq v (round (* v (/ (float height) (max 1 (cdr old)))))
              h (round (* h (/ (float width) (max 1 (car old)))))))
      ;; another page: from its top, or its bottom when the wheel went up to it
      (unless (eql holtzman--page holtzman--drawn-page)
        (setq v (if holtzman--scroll-to-bottom (car max) 0)
              holtzman--scroll-to-bottom nil
              holtzman--drawn-page holtzman--page))
      (setq holtzman--drawn-size (cons width height))
      (set-window-vscroll win (min v (car max)) t)
      (set-window-hscroll win (min h (cdr max))))))

(defun holtzman--zoom-set (zoom)
  "Draw the page ZOOM times as large as its window holds it whole."
  (unless (process-live-p holtzman--process)
    (user-error "No Holtzman open"))
  (let ((win (holtzman--window)))
    (when (and win (holtzman--tty-p win))
      (user-error "The page zooms in a graphical frame only (in a terminal, the terminal's zoom)"))
    (setq holtzman--zoom (max 1.0 (min 4.0 zoom)))
    (holtzman--send-size)
    (message "Page at %d%%" (round (* 100 holtzman--zoom)))))

(defun holtzman-zoom-in ()
  "Draw the page a quarter larger; the wheel then scrolls it."
  (interactive)
  (holtzman--zoom-set (* holtzman--zoom 1.25)))

(defun holtzman-zoom-out ()
  "Draw the page a fifth smaller, down to the whole page in its window."
  (interactive)
  (holtzman--zoom-set (/ holtzman--zoom 1.25)))

(defun holtzman-zoom-reset ()
  "Show the whole page in its window again."
  (interactive)
  (holtzman--zoom-set 1.0))

(defun holtzman-zoom-wheel (event)
  "Zoom the page in or out with Ctrl and the mouse wheel EVENT."
  (interactive "e")
  (if (memq (event-basic-type event) '(wheel-up mouse-4))
      (holtzman-zoom-in)
    (holtzman-zoom-out)))

(defun holtzman-toggle-margins ()
  "Hide the page's white margins, so its text fills the window, or show them.
Holtzman cuts the page to what is drawn on it, a little room left."
  (interactive)
  (unless (process-live-p holtzman--process)
    (user-error "No Holtzman open"))
  (setq holtzman--margins-hidden (not holtzman--margins-hidden))
  (holtzman--send 'crop)
  (message "Margins %s" (if holtzman--margins-hidden "hidden" "shown")))

(defun holtzman--wheel-scroll (event)
  "Scroll a page larger than its window by the wheel EVENT; non-nil if it did.
At its top or bottom, a wheel that keeps pushing for 0.3 s turns the
page (the one before shown from its bottom)."
  (let* ((win (posn-window (event-start event)))
         (win (if (eq win (holtzman--window)) win (holtzman--window)))
         (size holtzman--drawn-size))
    (when (and win size (not (holtzman--tty-p win)))
      (let* ((max (holtzman--scroll-max win (car size) (cdr size)))
             (type (event-basic-type event))
             (v (window-vscroll win t))
             (h (window-hscroll win))
             (step (max 20 (/ (window-body-height win t) 8))))
        (cond
         ((memq type '(wheel-left wheel-right))
          (when (> (cdr max) 0)
            (set-window-hscroll win (max 0 (min (cdr max)
                                                (+ h (if (eq type 'wheel-right) 4 -4)))))
            t))
         ((= (car max) 0) nil)
         (t
          (let* ((down (memq type '(wheel-down mouse-5)))
                 (to (max 0 (min (car max) (+ v (if down step (- step)))))))
            (if (/= to v)
                (progn (set-window-vscroll win to t)
                       (setq holtzman--edge-time nil))
              (let ((now (float-time)))
                (cond
                 ((null holtzman--edge-time)
                  (setq holtzman--edge-time now))
                 ((> (- now holtzman--edge-time) 0.3)
                  (setq holtzman--edge-time nil
                        holtzman--scroll-to-bottom (not down))
                  (holtzman--turn (if down 1 -1))))))
            t)))))))

(defvar holtzman-zoom-map
  (let ((map (make-sparse-keymap)))
    (define-key map (kbd "C-c +") #'holtzman-zoom-in)
    (define-key map (kbd "C-c -") #'holtzman-zoom-out)
    (define-key map (kbd "C-c 0") #'holtzman-zoom-reset)
    (define-key map (kbd "C-c m") #'holtzman-toggle-margins)
    map)
  "The page's zoom keys, in every buffer while a view is open.")

(add-to-list 'minor-mode-map-alist (cons 'holtzman--zoom-keys holtzman-zoom-map))

(defun holtzman--mode-line ()
  "Show the page and the error count in the page window's mode line."
  (setq mode-line-process
        (delq nil (list holtzman--page-text holtzman--errors-text)))
  (force-mode-line-update))

;;; In a text terminal (foot, xterm, WezTerm…), Holtzman writes the page as
;;; a Sixel picture, which is drawn over the page's window, left blank:
;;; Emacs writes to a terminal only the cells that change, so the picture
;;; stays until the window moves or the frame is drawn again, after which it
;;; is drawn again.

(defun holtzman--sixel-rows (rows)
  "Fill the page's buffer with ROWS lines, blank but each unlike the others.
Each is a space in a colour of its own, which does not show.  When the
source window scrolls, Emacs moves the terminal's lines that it finds
again a few rows away, whole, and the picture with them: lines that
differ are never found again."
  (unless (= (count-lines (point-min) (point-max)) rows)
    (let ((inhibit-read-only t))
      (erase-buffer)
      (dotimes (i rows)
        (insert (propertize " " 'face (list :foreground (format "#%06x" (1+ i))))
                (if (< (1+ i) rows) "\n" "")))
      (goto-char (point-min)))))

(defvar xterm-query-timeout)
(declare-function xterm--query "term/xterm" (query handlers &optional no-async))
(declare-function xterm--read-string "term/xterm" (term1 &optional term2))

(defun holtzman--tty-query (query reply end &optional end2)
  "Send QUERY to the selected frame's terminal; the answer after REPLY, to END.
END2: the answer ends with END followed by END2.  Nil if the terminal does
not answer within half a second."
  (require 'term/xterm)
  (let ((xterm-query-timeout 0.5))
    (catch 'answer
      (xterm--query query
                    `((,reply . ,(lambda () (throw 'answer (xterm--read-string end end2)))))
                    t)
      nil)))

(defun holtzman--rgb (answer)
  "A terminal's colour ANSWER, \"rgb:RRRR/GGGG/BBBB\", as RGB; nil if not one."
  (when (and answer
             (string-match "\\`rgb:\\([0-9a-f]+\\)/\\([0-9a-f]+\\)/\\([0-9a-f]+\\)" answer))
    (mapcar (lambda (i)
              (let ((h (match-string i answer)))
                (/ (string-to-number h 16) (float (1- (expt 16 (length h)))))))
            '(1 2 3))))

(defun holtzman--tty-color (number)
  "The terminal's colour NUMBER (10 the text, 11 the background), as RGB."
  (holtzman--rgb (holtzman--tty-query (format "\e]%d;?\e\\" number)
                                                  (format "\e]%d;" number) ?\e ?\\)))

(defun holtzman--sixel-terminal-p ()
  "Non-nil if the selected frame's terminal draws Sixel pictures.
Its primary device attributes include 4; the answer is kept with the
terminal.  The size of a character cell and the colours are asked again
each time, kept with the terminal too: a zoom changes the cells (and
`holtzman--cell-check' asks again then)."
  (let ((term (frame-terminal)))
    (unless (terminal-parameter term 'holtzman-sixel)
      (let ((attributes (holtzman--tty-query "\e[c" "\e[?" ?c)))
        (set-terminal-parameter
         term 'holtzman-sixel
         (if (and attributes (member "4" (split-string attributes ";"))) 'yes 'no))))
    (when (eq (terminal-parameter term 'holtzman-sixel) 'yes)
      (let ((cell (holtzman--cell-parse
                   (holtzman--tty-query "\e[16t" "\e[6;" ?t))))
        (when cell
          (set-terminal-parameter term 'holtzman-cell-size cell))
        (set-terminal-parameter term 'holtzman-cell-for
                                (cons (frame-width) (frame-height)))
        (set-terminal-parameter term 'holtzman-cell-asked nil))
      (set-terminal-parameter term 'holtzman-colors
                              (list (holtzman--tty-color 11)
                                    (holtzman--tty-color 10)))
      t)))

(defun holtzman--cell-parse (answer)
  "A cell size ANSWER, \"HEIGHT;WIDTH\", as (WIDTH . HEIGHT); nil if not one."
  (when (and answer (string-match "\\`\\([0-9]+\\);\\([0-9]+\\)\\'" answer))
    (cons (string-to-number (match-string 2 answer))
          (string-to-number (match-string 1 answer)))))

(defun holtzman--color (attribute)
  "The default face's colour ATTRIBUTE (`:background', `:foreground'), as RGB.
As the theme names it, in whichever frame: the client reads it through
the selected frame, and a terminal's frame gives its nearest colour
instead (#fdf6e3 becomes white).  Nil when Emacs has none."
  (let* ((frame (window-frame (or (holtzman--window) (selected-window))))
         (name (face-attribute 'default attribute frame))
         (values (and (stringp name)
                      (or (tty-color-standard-values (downcase name))
                          (and (display-graphic-p frame) (color-values name frame))))))
    (and values (mapcar (lambda (v) (/ v 65535.0)) values))))

(defun holtzman--colors ()
  "The page's colours, (BACKGROUND FOREGROUND) as RGB, each nil if unknown.
The theme's, as `holtzman--color' reads them; where Emacs has none
\(a terminal with no theme), the page's terminal's, as last asked."
  (let ((tty (terminal-parameter
              (frame-terminal (window-frame (or (holtzman--window) (selected-window))))
              'holtzman-colors)))
    (list (or (holtzman--color :background) (car tty))
          (or (holtzman--color :foreground) (cadr tty)))))

(defvar holtzman--theme-sending nil
  "Non-nil while `holtzman--theme' sends the colours itself.")

(defun holtzman--send-theme ()
  "Send Holtzman the page's colours, when both are known.
Holtzman stops on a `theme' message without colours."
  (pcase-let ((`(,bg ,fg) (holtzman--colors)))
    (when (and bg fg)
      (let ((holtzman--theme-sending t))
        (holtzman--send 'theme bg fg)))))

(defun holtzman--theme (command &rest _args)
  "Give Holtzman the colours of the theme, exact, in every frame: COMMAND.
Any `theme' sent goes through here and becomes `holtzman--colors': the
theme's own colours, or, in a terminal whose frame has none (no theme),
the terminal's."
  (when (and (eq command 'theme) (not holtzman--theme-sending))
    (holtzman--send-theme)
    t))

(advice-add 'holtzman--send :before-until #'holtzman--theme)

;;; A terminal recoloured from outside Emacs tells it nothing: Omarchy, on a
;;; theme switch, recolours foot with OSC 10/11, and Emacs, showing the
;;; terminal's own colours where it has no theme, changes with it, but no
;;; theme is enabled.  So for a while after the page's terminal gets the
;;; focus back (the switch was made in a menu or another window, and the
;;; terminal is recoloured a moment later), its colours are asked again
;;; each half second, without waiting for the answer, and Holtzman gets
;;; them when they changed.

(defconst holtzman-tty-watch 10
  "Seconds the terminal's colours are asked again after it gets the focus.")

(defvar holtzman--tty-watch-timer nil
  "Asks the page's terminal its colours each half second, for a while.")

(defvar holtzman--tty-watch-end 0
  "When `holtzman--tty-watch-timer' stops, as `float-time'.")

(defun holtzman--tty-own-colors-p (win)
  "Non-nil if WIN is in a text terminal and the page takes the terminal's colours.
That is, Emacs has none of its own in WIN's frame: no theme there."
  (and (holtzman--tty-p win)
       (not (and (holtzman--color :background)
                 (holtzman--color :foreground)))))

(defun holtzman--tty-focus ()
  "When the page's terminal gets the focus back, watch its colours a while."
  (let ((win (holtzman--window)))
    (when (and win (process-live-p holtzman--process)
               (eq (frame-focus-state (window-frame win)) t)
               (holtzman--tty-own-colors-p win))
      (setq holtzman--tty-watch-end (+ (float-time) holtzman-tty-watch))
      (unless (timerp holtzman--tty-watch-timer)
        (setq holtzman--tty-watch-timer
              (run-with-timer 0.2 0.5 #'holtzman--tty-watch))))))

(add-function :after after-focus-change-function #'holtzman--tty-focus)

(defun holtzman--tty-watch-stop ()
  "Stop asking the terminal its colours."
  (when (timerp holtzman--tty-watch-timer)
    (cancel-timer holtzman--tty-watch-timer))
  (setq holtzman--tty-watch-timer nil))

(defun holtzman--tty-watch ()
  "Ask the page's terminal its colours, until the watch ends.
Not while a command runs: a command reading characters itself
\(`read-char', `read-event') would get the answer as typed text."
  (let ((win (holtzman--window)))
    (cond
     ((or (> (float-time) holtzman--tty-watch-end)
          (not (and win (process-live-p holtzman--process)
                    (holtzman--tty-own-colors-p win))))
      (holtzman--tty-watch-stop))
     ((not (or this-command (input-pending-p)))
      (holtzman--tty-ask (window-frame win))))))

(declare-function xterm--query "term/xterm" (query handlers &optional no-async))

(defun holtzman--tty-ask (frame)
  "Ask FRAME's terminal its colours, without waiting for the answers.
They come back as input, which `xterm--query''s handlers take out: the
background, then the text colour.  When they differ from the terminal's
colours known, these are replaced and Holtzman gets them."
  (require 'term/xterm)
  (let ((term (frame-terminal frame))
        (xterm-query-timeout nil))      ; nil: `xterm--query' does not wait
    (with-selected-frame frame
      (xterm--query "\e]11;?\e\\"
                    `(("\e]11;"
                       . ,(lambda ()
                            (set-terminal-parameter
                             term 'holtzman-asked
                             (holtzman--rgb (xterm--read-string ?\e ?\\)))))))
      (xterm--query "\e]10;?\e\\"
                    `(("\e]10;"
                       . ,(lambda ()
                            (holtzman--tty-answered
                             term (holtzman--rgb (xterm--read-string ?\e ?\\))))))))))

(defun holtzman--tty-answered (term fg)
  "TERM answered its colours: the background asked before, and FG.
Holtzman gets them if they changed."
  (let ((colors (list (terminal-parameter term 'holtzman-asked) fg)))
    (set-terminal-parameter term 'holtzman-asked nil)
    (when (and (car colors) fg
               (not (equal colors (terminal-parameter term 'holtzman-colors))))
      (set-terminal-parameter term 'holtzman-colors colors)
      (when (process-live-p holtzman--process)
        (holtzman--send-theme)))))

(defun holtzman--cell-size (frame)
  "The size of a character cell of FRAME's terminal, (WIDTH . HEIGHT) in pixels."
  (or holtzman-cell-size
      (terminal-parameter (frame-terminal frame) 'holtzman-cell-size)
      '(10 . 20)))

(defun holtzman--sixel-size (win)
  "The picture's size for the window WIN, (WIDTH HEIGHT) in pixels.
WIN's cells times their size, the height cut to whole Sixel bands of 6
pixels.  Holtzman draws the page centred on a picture of this size,
in the theme's background, so each picture covers the last one."
  (pcase-let ((`(,cw . ,ch) (holtzman--cell-size (window-frame win))))
    (list (* (window-body-width win) cw)
          (* 6 (/ (* (window-body-height win) ch) 6)))))

;;; A zoom in the terminal (foot's C-+) changes the size of its cells, and
;;; with it the frame's rows and columns, which is all Emacs sees.  So when
;;; the frame's size changes, the terminal is asked its cells again (CSI 16
;;; t), without waiting, as the colours are; until it answers, no size is
;;; sent and no picture drawn.

(defvar holtzman--cell-timer nil
  "Asks the page's terminal its cell size, once it may.")

(defun holtzman--cell-check (frame)
  "Non-nil while FRAME's terminal is asked its cell size again.
It is asked when FRAME's size in cells changed since it last was.  A
cell size set by hand (`holtzman-cell-size') is never asked, nor
that of a terminal that did not answer at first."
  (let ((term (frame-terminal frame))
        (text (cons (frame-width frame) (frame-height frame))))
    (when (and (not holtzman-cell-size)
               (terminal-parameter term 'holtzman-cell-size)
               (not (equal text (terminal-parameter term 'holtzman-cell-for))))
      (set-terminal-parameter term 'holtzman-cell-for text)
      (set-terminal-parameter term 'holtzman-cell-asked 'due)
      (unless (timerp holtzman--cell-timer)
        (setq holtzman--cell-timer
              (run-with-timer 0 0.1 #'holtzman--cell-ask))))
    (terminal-parameter term 'holtzman-cell-asked)))

(defun holtzman--cell-stop ()
  "Stop asking the terminal its cell size."
  (when (timerp holtzman--cell-timer)
    (cancel-timer holtzman--cell-timer))
  (setq holtzman--cell-timer nil))

(defun holtzman--cell-ask ()
  "Ask the page's terminal its cell size, if it is due.
Not while a command runs (a `read-char' would get the answer as typed
text).  When no answer has come a second later, the size known is kept."
  (let* ((win (holtzman--window))
         (term (and win (frame-terminal (window-frame win))))
         (asked (and term (terminal-parameter term 'holtzman-cell-asked))))
    (cond
     ((not asked)
      (holtzman--cell-stop))
     ((eq asked 'due)
      (unless (or this-command (input-pending-p))
        (set-terminal-parameter term 'holtzman-cell-asked (float-time))
        (holtzman--cell-query (window-frame win))))
     ((> (- (float-time) asked) 1)
      (holtzman--cell-answered term nil)))))

(defun holtzman--cell-query (frame)
  "Ask FRAME's terminal its cell size, without waiting for the answer.
It comes back as input, which `xterm--query''s handler takes out, to
`holtzman--cell-answered'."
  (require 'term/xterm)
  (let ((term (frame-terminal frame))
        (xterm-query-timeout nil))      ; nil: `xterm--query' does not wait
    (with-selected-frame frame
      (xterm--query "\e[16t"
                    `(("\e[6;"
                       . ,(lambda ()
                            (holtzman--cell-answered
                             term (xterm--read-string ?t)))))))))

(defun holtzman--cell-forget (term)
  "TERM is no longer asked its cell size: its answer's handler goes for good.
The handler's own removal (`xterm--query''s) leaves the answer's start
bound to nil in TERM's `input-decode-map', which hides the keys that
start the same way (C-PageDown's \"\\e[6;5~\" and the like) for the rest
of the session: the binding itself is removed."
  (holtzman--cell-stop)
  (when (terminal-live-p term)
    (set-terminal-parameter term 'holtzman-cell-asked nil)
    (let ((frame (seq-find (lambda (f) (eq (frame-terminal f) term)) (frame-list))))
      (when frame
        (with-selected-frame frame
          (define-key input-decode-map "\e[6;" nil t))))))

(defun holtzman--cell-answered (term answer)
  "TERM answered its cell size, ANSWER (\"HEIGHT;WIDTH\"), or nil if it did not.
The page is asked for at its window's size in the cells known now."
  (holtzman--cell-forget term)
  (let ((cell (holtzman--cell-parse answer)))
    (when cell
      (set-terminal-parameter term 'holtzman-cell-size cell)))
  (holtzman--send-size)
  (holtzman--sixel-schedule))

(defun holtzman--sixel-place ()
  "Where the picture goes: (FRAME COLUMN ROW WIDTH HEIGHT), or nil.
COLUMN and ROW, from 0, are the terminal cell of the window's top left
corner: the picture is the window's size (`holtzman--sixel-size').
One of another size, made for another window or before a zoom, waits for
the page at this size: smaller, it would leave the last one showing
around it; larger, it would cover other windows, and past the bottom of
the terminal scroll it.  So does any while the cells are asked again."
  (let ((win (holtzman--window)))
    (when (and win holtzman--sixel (holtzman--tty-p win)
               (not (terminal-parameter (frame-terminal (window-frame win))
                                        'holtzman-cell-asked)))
      (pcase-let ((`(,left ,top ,_ ,_) (window-body-edges win))
                  (`(,_ ,width ,height) holtzman--sixel))
        (when (equal (list width height) (holtzman--sixel-size win))
          (list (window-frame win) left top width height))))))

(defun holtzman--sixel-schedule (&optional again)
  "Draw the picture once Emacs has drawn the frame, if it is not in place.
AGAIN: draw it even if it is, as a new page or a cleared terminal needs."
  (when again
    (setq holtzman--sixel-again t))
  (unless (timerp holtzman--sixel-timer)
    (setq holtzman--sixel-timer
          (run-with-timer 0 nil #'holtzman--sixel-draw))))

(defun holtzman--sixel-draw ()
  "Draw the picture over the page's window, in its terminal.
When it moved or left, or the terminal may have moved it (see
`holtzman--sixel-watch'), the frame is drawn again first: that
clears the old picture, which Emacs does not know of.  The terminal
shows the frame drawn again and the picture at once (a synchronized
update, CSI ? 2026 h and l), not the frame blank in between."
  (setq holtzman--sixel-timer nil)
  (let ((place (holtzman--sixel-place))
        (drawn holtzman--sixel-drawn)
        (again holtzman--sixel-again)
        (repair holtzman--sixel-repair))
    (setq holtzman--sixel-again nil
          holtzman--sixel-repair nil)
    (unless (and (equal place drawn) (not again))
      (let* ((old (car drawn))
             (redraw (and drawn (frame-live-p old)
                          (or repair (not (equal place drawn)))))
             (sync (or holtzman--sixel-held
                       (and redraw (eq old (tty-top-frame (frame-terminal old)))
                            (frame-terminal old)))))
        (unless (or (not sync) holtzman--sixel-held)
          (send-string-to-terminal "\e[?2026h" sync))
        (setq holtzman--sixel-held nil)
        (when redraw
          (redraw-frame old))
        (setq holtzman--sixel-drawn nil)
        (when place
          (pcase-let ((`(,frame ,col ,row ,_ ,_) place))
            (when (eq frame (tty-top-frame (frame-terminal frame)))
              (redisplay)
              (send-string-to-terminal
               (concat "\e7" (format "\e[%d;%dH" (1+ row) (1+ col))
                       (car holtzman--sixel) "\e8")
               (frame-terminal frame))
              (setq holtzman--sixel-drawn place
                    holtzman--sixel-around (holtzman--neighbours)
                    holtzman--sixel-dirty nil))))
        (when (and sync (terminal-live-p sync))
          (unless holtzman--sixel-drawn
            (redisplay))
          (send-string-to-terminal "\e[?2026l" sync))))))

;;; A terminal can move the picture by itself.  Emacs moves a terminal's
;;; lines (a scroll region and lines deleted or inserted) when it finds them
;;; again a few rows away: never those of the page's window, which are blank
;;; and no two alike, but those of a window above or below it, such as
;;; *holtzman-out* when TeX's output scrolls it.  foot (1.28) then moves
;;; every Sixel picture by as many lines, those outside the scrolled lines
;;; too: the picture is drawn again in place, but what it covered outside
;;; its window stays, over cells Emacs thinks unchanged (the menu bar).  So
;;; when a window Emacs may scroll changed, the frame is drawn again with
;;; the picture.

(defun holtzman--neighbours ()
  "What the windows whose lines Emacs may move in the terminal show.
They are the windows of the page's frame not wholly beside the page's
window (the minibuffer when taller than a line): for each, the window,
its buffer, start, point, horizontal scroll, height and the buffer's
text's tick."
  (let* ((win (holtzman--window))
         (top (and win (window-top-line win)))
         (bottom (and win (+ top (window-total-height win)))))
    (when win
      (delq nil
            (mapcar
             (lambda (w)
               (let ((wtop (window-top-line w))
                     (height (window-total-height w)))
                 (unless (or (eq w win)
                             (and (<= top wtop) (<= (+ wtop height) bottom))
                             (and (window-minibuffer-p w) (= height 1)))
                   (list w (window-buffer w) (window-start w) (window-point w)
                         (window-hscroll w) height
                         (buffer-chars-modified-tick (window-buffer w))))))
             (window-list (window-frame win) t))))))

(defun holtzman--sixel-watch (&rest _)
  "Before a redisplay, have the frame drawn again after it, if needed.
That is, when a window whose lines Emacs may move changed since the
picture was drawn: see `holtzman--neighbours'.  The terminal is
told to hold its screen until then (CSI ? 2026 h), so the picture it
moved never shows, but only when no input is pending: the drawing, on a
timer, waits until Emacs waits for input, and a terminal held longer
than a second lets go by itself."
  (when (and holtzman--sixel-drawn (not holtzman--sixel-repair))
    (let ((around (holtzman--neighbours)))
      (unless (equal around holtzman--sixel-around)
        (setq holtzman--sixel-around around
              holtzman--sixel-repair t)
        (let* ((frame (car holtzman--sixel-drawn))
               (term (and (frame-live-p frame) (frame-terminal frame))))
          (when (and term (not holtzman--sixel-held)
                     (eq frame (tty-top-frame term))
                     (not (input-pending-p)))
            (send-string-to-terminal "\e[?2026h" term)
            (setq holtzman--sixel-held term)))
        (holtzman--sixel-schedule t)))))

(defun holtzman--sixel-after-command ()
  "After a command, have the picture drawn again if the frame may have been.
\\[recenter-top-bottom] and \\[redraw-display] clear the terminal at once;
a menu or a pop-up drawn over the window shows when Emacs is idle."
  (when holtzman--sixel-drawn
    (if (memq this-command '(recenter-top-bottom recenter redraw-display))
        (holtzman--sixel-schedule t)
      (setq holtzman--sixel-dirty t))))

(defun holtzman--sixel-idle ()
  "Draw the picture again after commands, once Emacs is idle."
  (when holtzman--sixel-dirty
    (setq holtzman--sixel-dirty nil)
    (holtzman--sixel-schedule t)))

(defun holtzman--sixel-moved (&rest _)
  "Draw the picture where the page's window now is, if it moved."
  (when (or holtzman--sixel-drawn holtzman--sixel)
    (holtzman--sixel-schedule)))

(defun holtzman--sixel-resumed (&rest _)
  "Draw the picture again: the terminal came back cleared."
  (when holtzman--sixel
    (holtzman--sixel-schedule t)))

(add-hook 'post-command-hook #'holtzman--sixel-after-command)
(add-hook 'window-configuration-change-hook #'holtzman--sixel-moved)
(add-hook 'resume-tty-functions #'holtzman--sixel-resumed)
(add-hook 'pre-redisplay-functions #'holtzman--sixel-watch)

;;; TeX's errors.  Holtzman streams TeX's log to Emacs, appending to it and
;;; truncating it as it typesets and goes back, so the log on hand is that of
;;; the text as it stands: its "! " lines are the text's errors.  When the
;;; text stops TeX (an argument open to the end of the file, a missing
;;; \end{document}, TeX's capacity exceeded), a red line over the page says
;;; so; the other errors are counted in the page window's mode line.  Where
;;; an error is comes from Holtzman's stderr, where TeX's engine prints
;;; "Error: FILE:LINE: MESSAGE".

(defvar holtzman--log nil
  "A copy of TeX's log as Holtzman streams it: a unibyte buffer.")

(defvar holtzman--log-known nil
  "Non-nil while `holtzman--log' holds the log from its start.
A Holtzman that was running before the view opened streams past the
copy's end; the copy is known again once the log is cut back within it.")

(defvar holtzman--locations nil
  "Where TeX's latest errors are, newest first: a list of (MESSAGE LINE FILE).")

(defvar holtzman--stderr-rest ""
  "The start of a line of Holtzman's stderr not yet ended.")

(defvar holtzman--errors-timer nil
  "The pending look at the copy of TeX's log.")

(defvar holtzman--stop-since nil
  "When the copy of TeX's log first said that TeX stopped, or nil.")

(defconst holtzman-stop-delay 1.0
  "Seconds a stop of TeX lasts before the view says so.
An argument whose closing brace is not typed yet stops TeX: the red line
waits for a pause.")

(defconst holtzman--stop-regexp
  (concat "^\\(?:! \\(?:Emergency stop\\|TeX capacity exceeded\\|This can't happen"
          "\\|I can't go on meeting you like this\\)\\|(That makes 100 errors\\)")
  "A line of TeX's log saying that TeX stopped.")

(defun holtzman--log-reset ()
  "Start an empty copy of TeX's log, with no errors known."
  (unless (buffer-live-p holtzman--log)
    (setq holtzman--log (generate-new-buffer " *holtzman-log*"))
    (with-current-buffer holtzman--log
      (set-buffer-multibyte nil)
      (setq buffer-undo-list t)))
  (with-current-buffer holtzman--log
    (erase-buffer))
  (when (timerp holtzman--errors-timer)
    (cancel-timer holtzman--errors-timer))
  (setq holtzman--log-known nil
        holtzman--locations nil
        holtzman--stderr-rest ""
        holtzman--errors-timer nil
        holtzman--stop-since nil))

(defun holtzman--log-update (offset &optional text)
  "Cut the copy of TeX's log at byte OFFSET, then add TEXT, if any."
  (when (buffer-live-p holtzman--log)
    (with-current-buffer holtzman--log
      (if (> offset (buffer-size))
          (setq holtzman--log-known nil)
        (delete-region (1+ offset) (point-max))
        (when text
          (goto-char (point-max))
          (insert (encode-coding-string text 'utf-8)))
        (setq holtzman--log-known t)))
    (holtzman--errors-schedule 0.3)
    ;; TeX typesets again: the strip's pictures follow once it pauses
    (holtzman--thumbs-schedule)))

(defun holtzman--stderr (_process text)
  "Note where TeX's errors are, from the lines of Holtzman's stderr in TEXT."
  (let ((lines (split-string (concat holtzman--stderr-rest text) "\n")))
    (setq holtzman--stderr-rest (car (last lines)))
    (dolist (line (butlast lines))
      ;; "Error: !Emergency stop" and the like say no place
      (when (string-match "\\`Error: \\([^!:\n][^:\n]*\\):\\([0-9]+\\): \\(.*\\)" line)
        (push (list (match-string 3 line) (string-to-number (match-string 2 line))
                    (match-string 1 line))
              holtzman--locations)))
    (when (nthcdr 50 holtzman--locations)
      (setcdr (nthcdr 49 holtzman--locations) nil))))

(advice-add 'holtzman--stderr-filter :before #'holtzman--stderr)

(defun holtzman--log-line ()
  "The line of the copy of TeX's log at point, as text."
  (decode-coding-string
   (buffer-substring-no-properties (line-beginning-position) (line-end-position))
   'utf-8))

(defun holtzman--log-error ()
  "The error whose \"! \" line is at point: (MESSAGE LINE CONTEXT).
LINE is the source line TeX gives (\"l.14\"), CONTEXT the text of a runaway
argument; either may be nil."
  (let ((message (substring (holtzman--log-line) 2))
        line context)
    (save-excursion
      (when (and (zerop (forward-line -2))
                 (equal (holtzman--log-line) "Runaway argument?")
                 (zerop (forward-line 1)))
        (setq context (holtzman--log-line))))
    (save-excursion
      (let ((limit (save-excursion (forward-line 15) (point))))
        (forward-line 1)
        (when (and (re-search-forward "^\\(?:! \\|l\\.\\([0-9]+\\) \\)" limit t)
                   (match-beginning 1))
          (setq line (string-to-number (match-string 1))))))
    (list message line context)))

(defun holtzman--log-errors ()
  "What the copy of TeX's log says: (STOP CAUSE PAGES ERRORS).
ERRORS lists the errors (MESSAGE LINE CONTEXT) before any stop, in order.
STOP is what TeX said when it stopped, or nil; CAUSE the error that made it
stop, when TeX stopped right after one (a runaway argument); PAGES how many
pages TeX wrote, when it said."
  (with-current-buffer holtzman--log
    (save-excursion
      (goto-char (point-min))
      (let (errors last stop cause pages)
        (while (and (not stop)
                    (re-search-forward "^\\(?:! \\|(That makes 100 errors\\)" nil t))
          (goto-char (match-beginning 0))
          (if (not (looking-at holtzman--stop-regexp))
              (progn (push (holtzman--log-error) errors)
                     (setq last (point)))
            (setq stop (string-remove-prefix "! " (holtzman--log-line)))
            (when (looking-at "! TeX capacity exceeded")
              ;; an error of its own, with its line
              (setq cause (holtzman--log-error)))
            ;; Tectonic's engine writes it bare, TeX Live's with TeX's period
            (when (equal (string-remove-suffix "." stop) "Emergency stop")
              ;; an error just before the emergency stop is its cause
              (when (and last (< (count-lines last (point)) 12))
                (setq cause (car errors)))
              ;; and the line "*** (…)" after it says why TeX gave up
              (save-excursion
                (forward-line 1)
                (when (looking-at "\\(?:[< ].*\n\\|\n\\)*\\*\\*\\* (\\(.*\\))")
                  (setq stop (decode-coding-string (match-string 1) 'utf-8))))))
          (forward-line 1))
        (when (re-search-forward "^Output written on [^ ]+ (\\([0-9]+\\) page" nil t)
          (setq pages (string-to-number (match-string 1))))
        (list stop cause pages (nreverse errors))))))

(defun holtzman--error-place (error)
  "Where ERROR, (MESSAGE LINE CONTEXT), is: \"FILE:LINE\", \"line LINE\", or nil."
  (pcase-let ((`(,message ,line ,_) error))
    (let ((found (seq-find (lambda (l)
                             (and (equal (nth 1 l) line)
                                  (equal (car l) (string-remove-suffix "." message))))
                           holtzman--locations)))
      (cond (found (format "%s:%d" (nth 2 found) line))
            (line (format "line %d" line))))))

(defun holtzman--error-text (error)
  "ERROR, (MESSAGE LINE CONTEXT), in a few words."
  (pcase-let ((`(,message ,_ ,context) error))
    (let ((place (holtzman--error-place error)))
      (concat (string-remove-suffix "." (string-remove-prefix "! " message))
              (and place (concat " (" place ")"))
              (and context (concat ", near "
                                   (truncate-string-to-width (string-trim context)
                                                             40 nil nil "…")))))))

(defun holtzman--errors-schedule (delay)
  "Look at the copy of TeX's log in DELAY seconds, unless a look is pending."
  (unless (timerp holtzman--errors-timer)
    (setq holtzman--errors-timer
          (run-with-timer delay nil #'holtzman--errors-show))))

(defun holtzman--errors-show ()
  "Say in the page window what the copy of TeX's log says about errors."
  (setq holtzman--errors-timer nil)
  (let ((buf (get-buffer holtzman-buffer-name)))
    (when (and buf holtzman--log-known (buffer-live-p holtzman--log))
      (pcase-let ((`(,stop ,cause ,pages ,errors) (holtzman--log-errors)))
        (with-current-buffer buf
          (setq holtzman--errors-text
                (and errors
                     (propertize (format " · %d error%s" (length errors)
                                         (if (cdr errors) "s" ""))
                                 'face 'warning
                                 'help-echo (holtzman--error-text (car errors)))))
          (holtzman--mode-line)
          (cond
           ((not stop)
            (setq holtzman--stop-since nil)
            (when holtzman--stop-line
              (setq holtzman--stop-line nil)
              (holtzman--header-update)))
           ((not holtzman--stop-since)
            (setq holtzman--stop-since (float-time))
            (holtzman--errors-schedule holtzman-stop-delay))
           ((< (- (float-time) holtzman--stop-since) holtzman-stop-delay)
            (holtzman--errors-schedule
             (- holtzman-stop-delay (- (float-time) holtzman--stop-since))))
           (t
            (let ((text (concat "TeX stopped"
                                (and pages (format " after page %d" pages))
                                ": "
                                (if cause (holtzman--error-text cause)
                                  (string-remove-suffix "." stop)))))
              (setq holtzman--stop-line
                    (propertize (replace-regexp-in-string "%" "%%" text t t)
                                'face 'error 'help-echo text))
              (holtzman--header-update)))))))))

(defun holtzman--header-update ()
  "Put the toolbar and the format bar over the page, on a Beamer deck.
The toolbar is the page window's tab line, the format bar its header
line; when TeX stopped, the header line says so instead."
  (let ((buf (get-buffer holtzman-buffer-name)))
    (when buf
      (with-current-buffer buf
        (let* ((deck (and (holtzman--deck-p) (not (holtzman--tty-p))))
               (tabs (cond (deck '(:eval (holtzman--toolbar)))
                           ;; the tools off: one button turns them on again
                           ((and (not holtzman-slide-tools) (holtzman--beamer-p)
                                 (not (holtzman--tty-p)))
                            '(:eval (holtzman--tools-off-bar)))))
               (line (cond (holtzman--stop-line)
                           (deck '(:eval (holtzman--format-bar))))))
          (unless (equal tab-line-format tabs)
            (setq tab-line-format tabs))
          (unless (equal header-line-format line)
            (setq header-line-format line)))))))

(defvar holtzman--click-pending nil
  "Non-nil from a click in the page until Holtzman answers with its source.")

(defun holtzman--dispatch (_process expr)
  "Take Holtzman's message EXPR if it is a `page-image' or `selected-text'.
Let the client have the others."
  (pcase (car-safe expr)
    ('page-image
     (apply #'holtzman--show (cdr expr))
     t)
    ('thumbnail
     (push (cdr expr) holtzman--thumbs-new)
     t)
    ('thumbnails-done
     (holtzman--thumbs-done (nth 1 expr) (nth 2 expr))
     t)
    ('selected-text
     (let ((text (string-trim (nth 1 expr))))
       (if (string-empty-p text)
           ;; on a slide, a press on an empty spot marks where things go
           (unless (holtzman--deck-p)
             (message "Holtzman: no text there"))
         (kill-new text)
         (message "Copied: %s" (truncate-string-to-width
                                (replace-regexp-in-string "\n" " " text) 70 nil nil "…"))))
     t)
    ('synctex
     (setq holtzman--click-pending nil)
     (holtzman--synctex (nth 1 expr) (nth 2 expr)))
    ((or 'append 'truncate)
     ;; the client keeps its *holtzman-log* too: the message goes on
     (when (eq (nth 1 expr) 'log)
       (holtzman--log-update (nth 2 expr) (nth 3 expr)))
     nil)))

(advice-add 'holtzman--stdout-dispatch :before-until #'holtzman--dispatch)

(defun holtzman--tex-output-p (file)
  "Non-nil if FILE is one TeX writes during the run and reads back.
Beamer copies a fragile frame's body into JOBNAME.vrb and typesets it from
there; a table of contents comes from JOBNAME.toc.  What TeX read from them
is in Holtzman's memory only: a copy on disk is an older run's, or none."
  (and file (string-match-p "\\.\\(?:vrb\\|toc\\|lof\\|lot\\|nav\\|snm\\|aux\\|out\\)\\'" file)))

(defun holtzman--synctex (file line)
  "Show LINE of FILE in the source window, the page's window staying selected.
Nil when the page's window is not selected: the client then opens the
file itself, selecting it.  A file TeX wrote itself is never opened
\(`holtzman--tex-output-p'): the source window shows the page's
frame instead, when it is known."
  (let ((page (holtzman--window))
        (win (holtzman--source-window)))
    (cond
     ((holtzman--tex-output-p file)
      (let ((frame (and win (holtzman--frame-marker))))
        (if frame
            (with-selected-window win
              (switch-to-buffer (marker-buffer frame))
              (goto-char frame))
          (message "Holtzman: that part of the page comes from %s, which TeX writes itself"
                   (file-name-nondirectory file))))
      t)
     ((and page win (eq (selected-window) page) (file-exists-p file))
      (with-selected-window win
        (find-file file)
        (goto-char (point-min))
        (forward-line (1- line)))
      t))))

(defun holtzman--sixel-xy (posn)
  "The point of the Sixel picture at POSN, the middle of its cell, in pixels."
  (pcase-let* ((place holtzman--sixel-drawn)
               (win (posn-window posn))
               (`(,col . ,row) (posn-col-row posn))
               (`(,left ,top ,_ ,_) (window-body-edges win))
               (`(,cw . ,ch) (holtzman--cell-size (window-frame win))))
    (when (and place (eq (window-frame win) (car place)))
      (cons (+ (* (- (+ left col) (nth 1 place)) cw) (/ cw 2))
            (+ (* (- (+ top row) (nth 2 place)) ch) (/ ch 2))))))

(defun holtzman--object-xy (event)
  "The points where EVENT starts and ends, in pixels of the page image.
The end is measured from the start, so a drag that leaves the image still
counts."
  (let* ((start (event-start event))
         (end (event-end event))
         (a (posn-object-x-y start))
         (sx (posn-x-y start))
         (ex (posn-x-y end)))
    (cond
     ((holtzman--tty-p (posn-window start))
      (let ((a (holtzman--sixel-xy start))
            (b (holtzman--sixel-xy end)))
        (and a b (list (car a) (cdr a) (car b) (cdr b)))))
     (a
      (list (car a) (cdr a)
            (+ (car a) (- (car ex) (car sx)))
            (+ (cdr a) (- (cdr ex) (cdr sx))))))))

(defun holtzman-click (event)
  "Jump to the source of the point of the page clicked in EVENT.
The page's window is selected, so its keys work at once; the source
window shows the line (`holtzman--synctex')."
  (interactive "e")
  (select-window (posn-window (event-start event)))
  (let ((pts (holtzman--object-xy event)))
    (when (and pts (process-live-p holtzman--process))
      (setq holtzman--click-pending t)
      (holtzman--send 'click-at (nth 0 pts) (nth 1 pts))
      (run-with-timer
       0.6 nil
       (lambda ()
         (when holtzman--click-pending
           (setq holtzman--click-pending nil)
           (unless (holtzman--deck-p)
             (message "Holtzman: no source line there"))))))))

(defun holtzman-select (event)
  "Copy the text of the page from where the drag EVENT starts to where it ends.
Holtzman highlights it in the page.  The page's window is selected."
  (interactive "e")
  (select-window (posn-window (event-start event)))
  (let ((pts (holtzman--object-xy event)))
    (when (and pts (process-live-p holtzman--process))
      (apply #'holtzman--send 'select pts))))

(defun holtzman-next ()
  "Next page; the source shows where it starts."
  (interactive)
  (holtzman--turn 1))

(defun holtzman-previous ()
  "Previous page; the source shows where it starts."
  (interactive)
  (holtzman--turn -1))

(defvar holtzman--wheel-time 0
  "When the mouse wheel last turned a page.")

(defun holtzman-wheel (event)
  "Turn the page with the mouse wheel EVENT, one page every 0.3 s at most.
A touchpad sends many wheel events for one stroke.  A page zoomed larger
than its window is scrolled first (`holtzman--wheel-scroll')."
  (interactive "e")
  (when (and (not (holtzman--wheel-scroll event))
             (memq (event-basic-type event) '(wheel-up wheel-down mouse-4 mouse-5))
             (> (- (float-time) holtzman--wheel-time) 0.3))
    (setq holtzman--wheel-time (float-time))
    (holtzman--turn
     (if (memq (event-basic-type event) '(wheel-down mouse-5)) 1 -1))))

;;; Scroll sync: the source follows the pages turned, the page the source
;;; scrolled.  The client's own `holtzman-follow-cursor' moves the page to
;;; the cursor's line after every other command.

(defvar holtzman--source-window nil
  "The window the source was in when the view opened.")

(defvar holtzman--page nil
  "The page on display, from 0.")

(defvar holtzman--turn nil
  "A page turned from the view and not yet shown: (PAGE . TIME asked).")

(defvar holtzman--scroll-timer nil
  "The pending move of the page to a scrolled source.")

(defconst holtzman--page-commands
  '(holtzman-click holtzman-select holtzman-next
    holtzman-previous holtzman-wheel ignore
    holtzman-mouse-down holtzman-down holtzman-right
    holtzman-up holtzman-left holtzman-backspace
    holtzman-toolbar-click holtzman-context-menu holtzman-paste
    holtzman-mouse-down-add holtzman-slideshow-black holtzman-slideshow-digit
    holtzman-slideshow-return holtzman-slideshow-end
    holtzman-toggle-slide-tools holtzman-zoom-wheel)
  "Commands of the page's window: after them the page does not follow the cursor.
The wheel on the page leaves the source window selected; a click selects
the page's window.")

(defun holtzman--source-window ()
  "The window of the source, if any."
  (cond ((window-live-p holtzman--source-window)
         holtzman--source-window)
        ((buffer-live-p holtzman--source)
         (get-buffer-window holtzman--source))))

(defun holtzman--turn (step)
  "Turn STEP pages, and have the source follow once the page is shown."
  (when (process-live-p holtzman--process)
    (let* ((turn holtzman--turn)
           (from (if (and turn (< (- (float-time) (cdr turn)) 2))
                     (car turn)
                   holtzman--page)))
      (when from
        (setq holtzman--turn (cons (+ from step) (float-time)))))
    (holtzman--send (if (> step 0) 'next-page 'previous-page))))

(defun holtzman--page-shown (page source line)
  "PAGE is on display, starting at LINE of SOURCE: follow it if it was turned.
A SOURCE TeX wrote itself (`holtzman--tex-output-p') counts as none."
  (when (holtzman--tex-output-p source)
    (setq source nil))
  (unless (eql page holtzman--page)
    (setq holtzman--selected nil
          holtzman--page-source nil)
    (holtzman--strip-schedule))
  ;; the same page sent while SyncTeX has no line for it yet keeps the one known
  (when source
    (setq holtzman--page-source (list source line)))
  (setq holtzman--page page
        holtzman--waiting nil)
  (let ((turn holtzman--turn))
    (when (and turn (= page (car turn)))
      (setq holtzman--turn nil)
      (when (and source (< (- (float-time) (cdr turn)) 2))
        (holtzman--show-source source line))))
  (holtzman--notes-refresh))

(defun holtzman--page-start (pos)
  "Where the page whose source starts at POS begins: a frame's \\begin{frame}.
Beamer typesets a frame when it reads its \\end{frame}, which SyncTeX
gives as the frame's source."
  (save-excursion
    (goto-char pos)
    (or (and (looking-at "[ \t]*\\\\end{frame}")
             (re-search-backward "^[ \t]*\\\\begin{frame}" nil t)
             (line-beginning-position))
        pos)))

(defun holtzman--show-source (file line)
  "Show LINE of FILE at the top of the source window, the cursor on it."
  (let* ((file (expand-file-name file))
         (win (holtzman--source-window))
         (buf (and win (not (holtzman--tex-output-p file))
                   (or (find-buffer-visiting file)
                       (and (file-exists-p file) (find-file-noselect file))))))
    (when buf
      (unless (eq (window-buffer win) buf)
        (set-window-buffer win buf))
      (let ((pos (with-current-buffer buf
                   (save-restriction
                     (widen)
                     (goto-char (point-min))
                     (forward-line (1- line))
                     (holtzman--page-start (point))))))
        (set-window-point win pos)
        (set-window-start win pos)))))

(defun holtzman--scroll-command-p (command)
  "Non-nil if COMMAND scrolls (the mouse wheel, \\[scroll-up-command] …)."
  (and command (symbolp command)
       (string-match-p "scroll" (symbol-name command))))

(defun holtzman--source-scrolled (win _start)
  "After a scroll command moved WIN, the source window, show its top line's page.
Waits for the scrolling to pause."
  (when (and (eq win (holtzman--source-window))
             (holtzman--scroll-command-p last-command)
             (process-live-p holtzman--process)
             (holtzman--window))
    (when (timerp holtzman--scroll-timer)
      (cancel-timer holtzman--scroll-timer))
    (setq holtzman--scroll-timer
          (run-with-timer 0.15 nil #'holtzman--follow-scroll win))))

(defun holtzman--input-file (pos)
  "The file that the \\input or \\include on the line at POS reads, if any."
  (save-excursion
    (goto-char pos)
    (when (looking-at "[ \t]*\\\\\\(?:input\\|include\\){\\([^}]+\\)}")
      (let ((file (expand-file-name (match-string 1))))
        (seq-find #'file-exists-p (list file (concat file ".tex")))))))

(defun holtzman--follow-scroll (win)
  "Show the page of the line at the top of WIN.
An \\input line stands for the start of the file it reads: SyncTeX knows
the pages typeset from it by that file's lines."
  (setq holtzman--scroll-timer nil)
  (when (and (window-live-p win) (process-live-p holtzman--process))
    (with-current-buffer (window-buffer win)
      (when (buffer-file-name)
        (let* ((start (save-excursion
                        ;; blank lines and comments have no page: the
                        ;; first line with text below stands for them
                        (goto-char (window-start win))
                        (while (and (looking-at "[ \t]*\\(?:%.*\\)?$")
                                    (zerop (forward-line 1))
                                    (not (eobp))))
                        (point)))
               (input (holtzman--input-file start)))
          (if input
              (holtzman--send 'synctex-forward input 1)
            (holtzman--send 'synctex-forward (buffer-file-name)
                             (line-number-at-pos start t))))))))

(defun holtzman--follow-cursor-p ()
  "Nil while the view is open, after a scroll or a command of the page's window.
The page then follows the scroll or the page turned, not the cursor."
  (not (and (buffer-live-p holtzman--source)
            (or (memq this-command holtzman--page-commands)
                (holtzman--scroll-command-p this-command)))))

(advice-add 'holtzman--post-command :before-while #'holtzman--follow-cursor-p)
(add-hook 'window-scroll-functions #'holtzman--source-scrolled)

;;; Slides edited with the mouse, as in Google Slides.  What is placed on a
;;; slide (a picture, a text box, a shape, a line) is a TikZ node in the
;;; frame's tvlayer:
;;;
;;;   \begin{tvlayer}
;;;     \node[tv] at (25,20) {\includegraphics[width=30\tvu]{figures/a.png}};
;;;     \node[tv,tv shape=ellipse,minimum width=20\tvu,minimum height=10\tvu,
;;;           draw=blue,fill=blue!20] at (50,45) {};
;;;     \node[tv,tv line={-{Stealth},line width=1pt},minimum width=30\tvu] at (25,8) {};
;;;   \end{tvlayer}
;;;
;;; drawn over the slide when it is shipped out, centred at (x,y) from its
;;; top left corner, in hundredths of the slide's width (\tvu), whatever
;;; its aspect ratio.  A line is a node too: its length is its width, and
;;; `rotate' turns it, as it turns any object about its centre.  The
;;; definitions go once before \begin{document}
;;; (`holtzman-slides-preamble'), plain LaTeX and TikZ, so the deck
;;; builds with any engine.  TeX writes each object's place and size to its
;;; log, "holtzman: PAGE K X Y W H", its box before any rotation: the
;;; view reads them to know what is under the mouse; a drag rewrites the
;;; node's numbers in the source, and Holtzman shows them at once.

(defconst holtzman-slides-preamble
  "% holtzman slides: begin
% What holtzman places on a slide with the mouse: in a frame's tvlayer,
% TikZ nodes drawn over the slide, centred at (x,y) from its top left corner,
% in hundredths of its width (\\tvu).  TeX writes each one's place and size
% to the log, which is how holtzman finds them on the page, with where
% each slide's own title, text and pictures are; \\tvbackground gives a slide
% its own; \\tvhole keeps the room of a picture moved into the tvlayer.
\\usepackage{tikz}
\\usetikzlibrary{arrows.meta,shapes.geometric,shapes.callouts,shapes.symbols,shapes.misc,shadows}
\\PassOptionsToPackage{normalem}{ulem}
\\RequirePackage{ulem}
\\makeatletter
\\newlength\\tvu
\\AtBeginDocument{\\setlength\\tvu{0.01\\paperwidth}}
\\newcount\\tv@n
\\tikzset{tv/.code={\\global\\advance\\tv@n by 1
    \\tikzset{anchor=center,inner sep=0pt,outer sep=0pt,name=tv@\\the\\tv@n}},
  tv line/.style={append after command={(\\tikzlastnode.west) edge[#1] (\\tikzlastnode.east)}},
  tv group/.style={},
  tv appear/.code={\\alt<#1->{}{\\tikzset{opacity=0}}},
  tv effect/.style={},
  tv spacing/.style={execute at begin node={\\linespread{#1}\\selectfont}},
  tv shape/.is choice,
  tv shape/rectangle/.style={shape=rectangle},
  tv shape/rounded/.style={shape=rectangle,rounded corners=1.5\\tvu},
  tv shape/ellipse/.style={shape=ellipse},
  tv shape/diamond/.style={shape=diamond},
  tv shape/triangle/.style={shape=isosceles triangle,isosceles triangle stretches,
    shape border rotate=90},
  tv shape/hexagon/.style={shape=signal,signal to=east and west},
  tv shape/snipped/.style={shape=chamfered rectangle,chamfered rectangle xsep=2\\tvu,
    chamfered rectangle ysep=2\\tvu},
  tv shape/trapezium/.style={shape=trapezium,trapezium stretches body},
  tv shape/parallelogram/.style={shape=trapezium,trapezium left angle=60,
    trapezium right angle=120,trapezium stretches body},
  tv shape/cylinder/.style={shape=cylinder,shape border rotate=90,aspect=0.25},
  tv shape/arrow/.style={shape=signal,signal to=east},
  tv shape/callout/.style={shape=rectangle callout},
  tv shape/speech/.style={shape=ellipse callout},
  tv shape/thought/.style={shape=cloud callout},
  tv shape/cloud/.style={shape=cloud,cloud puffs=10,aspect=2},
  tv shape/banner/.style={shape=tape}}
\\NewDocumentEnvironment{tvlayer}{O{1}+b}
  {\\only<#1>{}\\AddToHookNext{shipout/foreground}{\\tv@layer{#2}}}{}
\\newcommand\\tv@layer[1]{\\global\\tv@n=0
  \\put(0,0){\\begin{tikzpicture}[x=\\tvu,y=-\\tvu,baseline=0pt]
    \\useasboundingbox (0,0) rectangle (1,1);
    #1
    \\tv@report
  \\end{tikzpicture}}}
\\newsavebox\\tv@cropbox
\\newcommand\\tvcrop[5]{\\sbox\\tv@cropbox{#5}%
  \\begin{tikzpicture}[x=\\wd\\tv@cropbox,y=\\ht\\tv@cropbox,
      baseline=(current bounding box.south)]
    \\useasboundingbox (#1,#2) rectangle ({1-#3},{1-#4});
    \\clip (#1,#2) rectangle ({1-#3},{1-#4});
    \\node[anchor=south west,inner sep=0pt,outer sep=0pt] at (0,0) {\\usebox\\tv@cropbox};
  \\end{tikzpicture}}
\\newcommand\\tvflipv[1]{\\scalebox{1}[-1]{#1}}
\\newcommand\\tvhole[2]{\\hbox to#1\\tvu{\\vrule width0pt height#2\\tvu\\hfil}}
\\newcommand\\tv@len[2]{\\pgfpointdiff{\\pgfpointanchor{tv@\\tv@k}{#1}}%
  {\\pgfpointanchor{tv@\\tv@k}{#2}}\\pgfmathveclen{\\pgf@x}{\\pgf@y}}
\\newcommand\\tv@report{\\ifnum\\tv@n>0
  \\foreach\\tv@k in {1,...,\\the\\tv@n}{%
    \\pgfutil@ifundefined{pgf@sh@ns@tv@\\tv@k}{}{%
    \\pgfpointanchor{tv@\\tv@k}{center}%
    \\pgfmathsetmacro\\tv@x{\\pgf@x/\\tvu}\\pgfmathsetmacro\\tv@y{-\\pgf@y/\\tvu}%
    \\tv@len{west}{east}\\pgfmathsetmacro\\tv@w{\\pgfmathresult/\\tvu}%
    \\tv@len{south}{north}\\pgfmathsetmacro\\tv@h{\\pgfmathresult/\\tvu}%
    \\pgfmathsetmacro\\tv@x{\\tv@x-\\tv@w/2}\\pgfmathsetmacro\\tv@y{\\tv@y-\\tv@h/2}%
    \\typeout{holtzman: \\the\\ReadonlyShipoutCounter\\space\\tv@k\\space
      \\tv@x\\space\\tv@y\\space\\tv@w\\space\\tv@h}}}\\fi}
\\global\\let\\tv@bg\\relax
\\AddToHook{env/frame/before}{\\global\\let\\tv@bg\\relax}
\\newcommand\\tvbackground[2][]{\\gdef\\tv@bg{\\tv@bgdraw{#1}{#2}}}
\\newcommand\\tv@bgdraw[2]{\\ifx\\relax#1\\relax{\\color{#2}\\vrule width\\paperwidth height\\paperheight}%
  \\else\\includegraphics[width=\\paperwidth,height=\\paperheight]{#2}\\fi}
\\AtBeginDocument{%
  \\expandafter\\let\\expandafter\\tv@canvas\\csname beamer@@tmpl@background canvas\\endcsname
  \\expandafter\\def\\csname beamer@@tmpl@background canvas\\endcsname{%
    \\ifx\\tv@bg\\relax\\tv@canvas\\else\\tv@bg\\fi}}
\\ifdefined\\pdfsavepos\\let\\tv@savepos\\pdfsavepos\\let\\tv@lastx\\pdflastxpos\\let\\tv@lasty\\pdflastypos
\\else\\let\\tv@savepos\\savepos\\let\\tv@lastx\\lastxpos\\let\\tv@lasty\\lastypos\\fi
\\newcommand\\tv@mark[1]{\\tv@savepos\\write\\@unused{holtzman: flow
  \\the\\ReadonlyShipoutCounter\\space#1\\space\\the\\numexpr\\tv@lastx*10000/\\paperwidth\\relax\\space
  \\the\\numexpr(\\paperheight-\\tv@lasty)*10000/\\paperwidth\\relax}}
\\AddToHook{env/beamer@framepauses/begin}{\\tv@mark{body-top}}
\\AddToHook{env/beamer@framepauses/end}{\\tv@mark{body-bottom}}
\\AtBeginDocument{\\addtobeamertemplate{frametitle}{\\tv@mark{title-top}}{\\tv@mark{title-bottom}}}
\\newcount\\tv@pic
\\newif\\iftv@body
\\newsavebox\\tv@picbox
\\AddToHook{env/beamer@framepauses/begin}{\\global\\tv@pic=0 \\global\\tv@bodytrue}
\\AddToHook{env/beamer@framepauses/end}{\\global\\tv@bodyfalse}
\\newcommand\\tv@picture[1]{\\global\\advance\\tv@pic by 1
  \\sbox\\tv@picbox{#1}\\leavevmode\\tv@savepos
  \\begingroup\\edef\\x{\\endgroup\\write\\@unused{holtzman: picture
    \\noexpand\\the\\ReadonlyShipoutCounter\\space\\the\\tv@pic\\space
    \\noexpand\\the\\noexpand\\numexpr\\noexpand\\tv@lastx*10000/\\paperwidth\\relax\\space
    \\noexpand\\the\\noexpand\\numexpr(\\paperheight-\\noexpand\\tv@lasty-\\number\\ht\\tv@picbox)*10000/\\paperwidth\\relax\\space
    \\the\\numexpr\\wd\\tv@picbox*10000/\\paperwidth\\relax\\space
    \\the\\numexpr(\\ht\\tv@picbox+\\dp\\tv@picbox)*10000/\\paperwidth\\relax}}\\x
  \\usebox\\tv@picbox}
\\let\\tv@pending\\@empty
\\let\\tv@tikzmarks\\@empty
\\newcount\\tv@pgfdepth
\\newcommand\\tv@tikzpicture[1]{\\global\\advance\\tv@pic by 1
  \\sbox\\tv@picbox{#1}%
  \\xdef\\tv@pending{{\\the\\tv@pic}{\\number\\wd\\tv@picbox}%
    {\\number\\dimexpr\\ht\\tv@picbox+\\dp\\tv@picbox\\relax}{\\number\\ht\\tv@picbox}}%
  \\usebox\\tv@picbox}
\\def\\tv@pendingdo#1#2#3#4{\\xdef\\tv@tikzmarks{\\unexpanded\\expandafter{\\tv@tikzmarks}%
  \\noexpand\\tv@tikzmark{#1}{\\number\\pgf@pt@x}{\\number\\pgf@pt@y}{#2}{#3}{#4}}}
\\def\\tv@tikzmark#1#2#3#4#5#6{\\write\\@unused{holtzman: picture
  \\the\\ReadonlyShipoutCounter\\space#1\\space
  \\the\\numexpr(\\tv@lastx+#2)*10000/\\paperwidth\\relax\\space
  \\the\\numexpr(\\paperheight-\\tv@lasty-#3-#6)*10000/\\paperwidth\\relax\\space
  \\the\\numexpr#4*10000/\\paperwidth\\relax\\space\\the\\numexpr#5*10000/\\paperwidth\\relax}}
\\def\\tv@Gin@wrap[#1]#2{\\def\\@tempa{[}\\def\\@tempb{#2}%
  \\ifx\\@tempa\\@tempb\\def\\@tempa{\\tv@Gin@ii[#1][}%
  \\else\\iftv@body
    \\ifnum\\tv@pgfdepth>0 \\def\\@tempa{\\tv@tikzpicture{\\tv@Gin@ii[#1]{#2}}}%
    \\else\\def\\@tempa{\\tv@picture{\\tv@Gin@ii[#1]{#2}}}\\fi
  \\else\\def\\@tempa{\\tv@Gin@ii[#1]{#2}}\\fi\\fi
  \\@tempa}
\\AtBeginDocument{\\let\\tv@Gin@ii\\Gin@ii\\let\\Gin@ii\\tv@Gin@wrap
  \\let\\tv@pgfqboxsynced\\pgfqboxsynced
  \\def\\pgfqboxsynced{\\ifx\\tv@pending\\@empty\\else
      \\expandafter\\tv@pendingdo\\tv@pending\\global\\let\\tv@pending\\@empty\\fi
    \\tv@pgfqboxsynced}%
  \\let\\tv@pgfpicture\\pgfpicture
  \\def\\pgfpicture{\\global\\advance\\tv@pgfdepth by 1 \\tv@pgfpicture}%
  \\let\\tv@endpgfpicture\\endpgfpicture
  \\def\\endpgfpicture{\\global\\advance\\tv@pgfdepth by -1
    \\ifx\\tv@tikzmarks\\@empty\\else
      \\hbox to0pt{\\tv@savepos\\tv@tikzmarks}\\global\\let\\tv@tikzmarks\\@empty\\fi
    \\tv@endpgfpicture}}
\\makeatother
% holtzman slides: end
"
  "What a deck needs for objects placed with the mouse.
It goes before \\begin{document}; an older block between the same two
comment lines is replaced by it.")

(defconst holtzman--outline-color "#1a73e8"
  "The colour of the outline and handles of the object selected.")

(defun holtzman--units-per-pixel ()
  "Slide units in a pixel of the page on display: 100 to the slide's width."
  (/ 100.0 (nth 1 holtzman--png)))

(defun holtzman--objects ()
  "The objects on the page on display, as TeX placed them: ((K X Y W H) …).
K is the object's number in its frame's tvlayer, from 1."
  (when (and holtzman--page (buffer-live-p holtzman--log))
    (with-current-buffer holtzman--log
      (save-excursion
        (goto-char (point-min))
        (let ((re (concat (format "^holtzman: %d \\([0-9]+\\)" (1+ holtzman--page))
                          (apply #'concat (make-list 4 " \\(-?[0-9.]+\\)"))
                          "$"))
              objects)
          (while (re-search-forward re nil t)
            (let ((k (string-to-number (match-string 1))))
              (setq objects (cons (cons k (mapcar (lambda (i) (string-to-number (match-string i)))
                                                  '(2 3 4 5)))
                                  (assq-delete-all k objects)))))
          (sort objects (lambda (a b) (< (car a) (car b)))))))))

(defun holtzman--boxes ()
  "The objects on the page on display: ((K X Y W H ANGLE KIND) …), K from 1.
Their box before rotation as the source says, where it does (TeX's
report lags behind an edit just made), else as TeX reported it; ANGLE
in degrees counter-clockwise, KIND as `holtzman--kind' says."
  (let ((statements (holtzman--frame-statements)))
    (mapcar (lambda (object)
              (let ((statement (nth (1- (car object)) statements)))
                (cons (car object)
                      (if statement
                          (append (seq-take (or (holtzman--source-box statement (cdr object))
                                                (cdr object))
                                            4)
                                  (list (holtzman--angle statement)
                                        (holtzman--kind statement)))
                        (append (cdr object) (list 0 nil))))))
            (holtzman--objects))))

(defun holtzman--box ()
  "The outline to draw: the one dragged, or the object selected's, or nil.
It is (X Y W H ANGLE KIND), as in `holtzman--boxes'."
  (or holtzman--outline
      (and holtzman--selected
           (cdr (assq holtzman--selected (holtzman--boxes))))))

(defun holtzman--turned (dx dy angle)
  "DX DY turned by ANGLE degrees counter-clockwise, on a slide whose y goes down."
  (let ((r (degrees-to-radians angle)))
    (cons (+ (* dx (cos r)) (* dy (sin r)))
          (- (* dy (cos r)) (* dx (sin r))))))

(defun holtzman--local (box x y)
  "The point X Y of the slide in BOX's own frame: from its centre, unturned."
  (pcase-let ((`(,bx ,by ,w ,h ,a) box))
    (holtzman--turned (- x (+ bx (/ w 2.0))) (- y (+ by (/ h 2.0))) (- (or a 0)))))

(defun holtzman--global (box lx ly)
  "The point LX LY of BOX's own frame, on the slide: (X . Y)."
  (pcase-let* ((`(,bx ,by ,w ,h ,a) box)
               (p (holtzman--turned lx ly (or a 0))))
    (cons (+ bx (/ w 2.0) (car p)) (+ by (/ h 2.0) (cdr p)))))

(defconst holtzman--rotate-reach 4
  "How far over its top the rotation handle of an object is, in slide units.")

(defun holtzman--handles (box)
  "The handles of BOX, (X Y W H ANGLE KIND): ((HANDLE X Y) …), on the slide.
A line has its two ends, `west' and `east'; anything else eight handles,
corners first, and `rotate' over its top."
  (pcase-let* ((`(,_ ,_ ,w ,h ,_ ,kind) box)
               (a (/ w 2.0)) (b (/ h 2.0)))
    (mapcar (lambda (handle)
              (let ((p (holtzman--global box (nth 1 handle) (nth 2 handle))))
                (list (car handle) (car p) (cdr p))))
            (if (eq kind 'line)
                (list (list 'west (- a) 0) (list 'east a 0))
              (append
               (list (list 'nw (- a) (- b)) (list 'ne a (- b)) (list 'sw (- a) b) (list 'se a b)
                     (list 'n 0 (- b)) (list 'e a 0) (list 's 0 b) (list 'w (- a) 0))
               ;; a picture being cropped is not turned
               (unless (and holtzman--cropping
                            (eql holtzman--cropping holtzman--selected))
                 (list (list 'rotate 0 (- (+ b holtzman--rotate-reach))))))))))

(defun holtzman--handle-pointer (box handle)
  "The mouse pointer's shape over HANDLE of BOX: a two-headed arrow, or a hand.
Emacs has an arrow left and right and one up and down, none slanted: a
side, or a line's end, takes the nearer to its direction as BOX is
turned; a corner and the turning knob, a hand."
  (let* ((a (or (nth 4 box) 0))
         (angle (pcase handle
                  ((or 'e 'w 'west 'east) a)
                  ((or 'n 's) (+ a 90)))))
    (cond ((null angle) 'hand)
          ((>= (abs (cos (degrees-to-radians angle))) (abs (sin (degrees-to-radians angle))))
           'hdrag)
          (t 'nhdrag))))

(defun holtzman--page-map (box handles u)
  "An image map giving the mouse pointer's shape over BOX's HANDLES.
U is the image's pixels per slide unit.  Each hot spot's id is a number:
a symbol would come before each click on it as a key of its own."
  (let ((r (max 4 (round (* u (min 2.0 (max 0.8 (* 6 (holtzman--units-per-pixel))))))))
        (i 0))
    (mapcar (lambda (handle)
              (setq i (1+ i))
              (list (cons 'circle (cons (cons (round (* (nth 1 handle) u)) (round (* (nth 2 handle) u)))
                                        r))
                    i
                    (list 'pointer (holtzman--handle-pointer box (car handle)))))
            handles)))

(defun holtzman--crop-marks (svg box u color)
  "Draw on SVG the handles of BOX being cropped: side bars and corner angles.
U is the image's pixels per slide unit; COLOR the marks'."
  (pcase-let* ((`(,_ ,_ ,w ,h) box)
               (a (/ w 2.0)) (b (/ h 2.0))
               (l (min (/ 12.0 u) (/ w 3.0) (/ h 3.0))))
    (dolist (mark (list (list (cons (- a) (+ (- b) l)) (cons (- a) (- b)) (cons (+ (- a) l) (- b)))
                        (list (cons (- a l) (- b)) (cons a (- b)) (cons a (+ (- b) l)))
                        (list (cons a (- b l)) (cons a b) (cons (- a l) b))
                        (list (cons (+ (- a) l) b) (cons (- a) b) (cons (- a) (- b l)))
                        (list (cons (- l) (- b)) (cons l (- b)))
                        (list (cons (- l) b) (cons l b))
                        (list (cons (- a) (- l)) (cons (- a) l))
                        (list (cons a (- l)) (cons a l))))
      (svg-polyline svg (mapcar (lambda (c)
                                  (let ((p (holtzman--global box (car c) (cdr c))))
                                    (cons (* (car p) u) (* (cdr p) u))))
                                mark)
                    :fill "none" :stroke color :stroke-width 4 :stroke-linecap "square"))))

(defvar holtzman--crop-preview nil
  "The preview of the picture being cropped: (FILE . DATA), its PNG.")

(defun holtzman--picture-file (statement)
  "The file of STATEMENT's picture, as TeX finds it from the root's folder, or nil."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (when (re-search-forward "\\\\includegraphics\\(?:\\[[^]]*\\]\\)?{\\([^}]+\\)}" end t)
          (let ((name (match-string-no-properties 1))
                (dir (file-name-directory (or holtzman--root buffer-file-name))))
            (seq-find #'file-regular-p
                      (mapcar (lambda (ext) (expand-file-name (concat name ext) dir))
                              '("" ".png" ".pdf" ".jpg" ".jpeg")))))))))

(defun holtzman--crop-picture (statement)
  "A PNG of all of STATEMENT's picture, 1000 pixels a side at most, or nil.
It is made once, as the picture panel's previews are, and read once."
  (let* ((file (holtzman--picture-file statement))
         (preview (and file (holtzman--thumbnail file 1000))))
    (when preview
      (unless (equal (car holtzman--crop-preview) preview)
        (setq holtzman--crop-preview
              (cons preview (with-temp-buffer
                              (set-buffer-multibyte nil)
                              (insert-file-contents-literally preview)
                              (buffer-string)))))
      (cdr holtzman--crop-preview))))

(defun holtzman--crop-corners (box statement)
  "The corners of all of STATEMENT's picture being cropped, BOX the part shown.
Taken once a cropping (`holtzman--crop-full')."
  (unless (eql (car holtzman--crop-full) holtzman--cropping)
    (setq holtzman--crop-full
          (cons holtzman--cropping
                (holtzman--crop-ghost box (holtzman--crop statement)))))
  (cdr holtzman--crop-full))

(defun holtzman--draw-crop (svg box statement u color)
  "Draw on SVG all of STATEMENT's picture, cropped to BOX, as Google Slides does.
The part cut away shows faded, a dashed line round it; the handles are
bars and corners.  U is the image's pixels per slide unit; COLOR the
selection's.  A picture that cannot be previewed gets the line only."
  (let* ((corners (mapcar (lambda (p) (cons (* (car p) u) (* (cdr p) u)))
                          (holtzman--crop-corners box statement)))
         (data (holtzman--crop-picture statement)))
    (when data
      (pcase-let* ((`(,p0 ,p1 ,p2 ,p3) corners)
                   (cx (/ (+ (car p0) (car p2)) 2.0))
                   (cy (/ (+ (cdr p0) (cdr p2)) 2.0))
                   (w (sqrt (+ (expt (- (car p1) (car p0)) 2) (expt (- (cdr p1) (cdr p0)) 2))))
                   (h (sqrt (+ (expt (- (car p3) (car p0)) 2) (expt (- (cdr p3) (cdr p0)) 2)))))
        (svg-embed svg data "image/png" t
                   :x (- cx (/ w 2.0)) :y (- cy (/ h 2.0)) :width w :height h
                   :preserveAspectRatio "none" :opacity 0.45
                   :transform (format "rotate(%s %s %s)" (- (or (nth 4 box) 0)) cx cy))))
    (svg-polygon svg corners :fill "none" :stroke color :stroke-width 1.5 :stroke-dasharray "6 4")))

(defun holtzman--page-image (data width height)
  "The page's image from its PNG DATA, WIDTH x HEIGHT, the selection outlined.
With an outline, an SVG that holds the PNG and draws the outline, turned
as its object is, and its handles over it; on a slide with nothing
selected, a small cross where the next object goes."
  (let* ((several (or holtzman--outlines
                      (let ((ks (holtzman--selection)))
                        (and (cdr ks)
                             (let ((boxes (holtzman--boxes)))
                               (delq nil (mapcar (lambda (k) (cdr (assq k boxes))) ks)))))))
         (box (and (not several) (holtzman--box)))
         (anchor (and (not holtzman--selected) (holtzman--deck-p)
                      holtzman--anchor))
         (cropping (and box holtzman--cropping
                        (eql holtzman--cropping holtzman--selected)
                        (nth (1- holtzman--selected) (holtzman--frame-statements)))))
    (unless cropping
      (setq holtzman--crop-full nil))
    (if (not (and (or box anchor several holtzman--band) (image-type-available-p 'svg)))
        (create-image data 'png t :scale 1.0 :width width :height height :pointer 'arrow)
      (let* ((svg (svg-create width height))
             (file (holtzman--png-linkable data))
             (u (/ width 100.0))
             (color holtzman--outline-color)
             (handles (and box (holtzman--handles box)))
             ;; over a handle the pointer says which way it drags; while it
             ;; drags, the shape it had is over the whole page
             (pointer (list :pointer (or holtzman--drag-pointer 'arrow)))
             ;; (Emacs scales a map to the image, which needs a graphical frame)
             (map (and handles (not holtzman--drag-pointer)
                       (display-graphic-p (window-frame (holtzman--window)))
                       (list :map (holtzman--page-map box handles u)))))
        (if file
            ;; linked, not embedded: no base64 of the page, and librsvg reads
            ;; the PNG as Emacs would (a draw costs some 6 ms, not 13)
            (svg-embed-base-uri-image svg (file-name-nondirectory file)
                                      :x 0 :y 0 :width width :height height)
          (svg-embed svg data "image/png" t :x 0 :y 0 :width width :height height))
        (dolist (b several)
          (when b
            (pcase-let ((`(,_ ,_ ,w ,h) b))
              (svg-polygon svg (mapcar (lambda (c)
                                         (let ((p (holtzman--global b (car c) (cdr c))))
                                           (cons (* (car p) u) (* (cdr p) u))))
                                       (list (cons (- (/ w 2.0)) (- (/ h 2.0)))
                                             (cons (/ w 2.0) (- (/ h 2.0)))
                                             (cons (/ w 2.0) (/ h 2.0))
                                             (cons (- (/ w 2.0)) (/ h 2.0))))
                           :fill "none" :stroke color :stroke-width 2))))
        (when holtzman--band
          (pcase-let ((`(,x ,y ,w ,h) holtzman--band))
            (svg-rectangle svg (* x u) (* y u) (* w u) (* h u)
                           :fill color :fill-opacity 0.1 :stroke color :stroke-width 1
                           :stroke-dasharray "4 3")))
        (dolist (g holtzman--guides)
          (if (eq (car g) 'x)
              (svg-line svg (* (cdr g) u) 0 (* (cdr g) u) height :stroke "#e91e63" :stroke-width 1)
            (svg-line svg 0 (* (cdr g) u) width (* (cdr g) u) :stroke "#e91e63" :stroke-width 1)))
        (cond
         (several)
         (box
          (pcase-let ((`(,_ ,_ ,w ,h ,_ ,kind) box))
            (when cropping
              (holtzman--draw-crop svg box cropping u color))
            (unless (eq kind 'line)
              (svg-polygon svg (mapcar (lambda (c)
                                         (let ((p (holtzman--global box (car c) (cdr c))))
                                           (cons (* (car p) u) (* (cdr p) u))))
                                       (list (cons (- (/ w 2.0)) (- (/ h 2.0)))
                                             (cons (/ w 2.0) (- (/ h 2.0)))
                                             (cons (/ w 2.0) (/ h 2.0))
                                             (cons (- (/ w 2.0)) (/ h 2.0))))
                           :fill "none" :stroke color :stroke-width 2)
              (let ((top (assq 'n handles)) (knob (assq 'rotate handles)))
                (when knob
                  (svg-line svg (* (nth 1 top) u) (* (nth 2 top) u) (* (nth 1 knob) u) (* (nth 2 knob) u)
                            :stroke color :stroke-width 1.5))))
            (if cropping
                (holtzman--crop-marks svg box u color)
              (dolist (handle handles)
                (if (memq (car handle) '(rotate west east))
                    (svg-circle svg (* (nth 1 handle) u) (* (nth 2 handle) u) 5
                                :fill (if (eq (car handle) 'rotate) color "white")
                                :stroke color :stroke-width 1.5)
                  (svg-rectangle svg (- (* (nth 1 handle) u) 4) (- (* (nth 2 handle) u) 4) 8 8
                                 :fill "white" :stroke color :stroke-width 1.5))))))
         (anchor
          (let ((ax (* (car anchor) u)) (ay (* (cdr anchor) u)))
            (svg-line svg (- ax 6) ay (+ ax 6) ay :stroke color :stroke-width 1.5)
            (svg-line svg ax (- ay 6) ax (+ ay 6) :stroke color :stroke-width 1.5))))
        (apply #'svg-image svg :scale 1.0
               (append (and file (list :base-uri file)) pointer map))))))

(defun holtzman--png-linkable (data)
  "The page's file, if it still holds DATA (Holtzman writes the next one there)."
  (let ((file holtzman--png-file))
    (and file (eql (file-attribute-size (file-attributes file)) (length data))
         file)))

(defun holtzman--hit (x y)
  "The object at X Y on the slide, the topmost: (K HANDLE), or nil.
HANDLE is one of `nw', `n', `ne', `e', `se', `s', `sw', `w', `rotate',
or a line's `west' or `east', for a handle of the object selected; nil
inside an object."
  (let* ((r (min 2.0 (max 0.8 (* 6 (holtzman--units-per-pixel)))))
         (boxes (holtzman--boxes))
         ;; several selected show no handles
         (selected (and (not (cdr (holtzman--selection)))
                        (cdr (assq holtzman--selected boxes))))
         (handle (and selected
                      (seq-find (lambda (c) (and (<= (abs (- x (nth 1 c))) r)
                                                 (<= (abs (- y (nth 2 c))) r)))
                                (holtzman--handles selected)))))
    (if handle
        (list holtzman--selected (car handle))
      (let (hit)
        (dolist (object boxes)
          (pcase-let* ((`(,k ,_ ,_ ,w ,h) object)
                       (p (holtzman--local (cdr object) x y)))
            ;; a line, or a box a line high, can still be caught
            (when (and (<= (abs (car p)) (max (/ w 2.0) r))
                       (<= (abs (cdr p)) (max (/ h 2.0) r)))
              (setq hit (list k nil)))))
        hit))))

(defvar holtzman--frame-start nil
  "The \\begin{frame} of the page on display: (SOURCE MARKER PAGE).
SOURCE is the `holtzman--page-source' it was found from, for page
PAGE: the marker follows the edits made until the next page comes.")

(defun holtzman--frame-marker ()
  "A marker at the \\begin{frame} of the page on display, or nil.
A page drawn again before TeX has seen the last edit may come with a line
the edit has moved out of its frame: the frame found for the same page
before is kept then."
  (let ((cached holtzman--frame-start))
    (if (and cached (eq (car cached) holtzman--page-source)
             (marker-buffer (nth 1 cached)))
        (nth 1 cached)
      (or (holtzman--find-frame)
          (and cached (eql (nth 2 cached) holtzman--page)
               (marker-buffer (nth 1 cached))
               (nth 1 cached))))))

(defun holtzman--find-frame ()
  "A marker at the \\begin{frame} holding the page on display's line, or nil."
  (pcase-let ((`(,file ,line) holtzman--page-source))
    (when (and file holtzman--root)
      (let* ((file (expand-file-name file (file-name-directory holtzman--root)))
             (buf (or (find-buffer-visiting file)
                      (and (file-exists-p file) (find-file-noselect file)))))
        (when buf
          (with-current-buffer buf
            (save-restriction
              (widen)
              (save-excursion
                (goto-char (point-min))
                (forward-line (1- line))
                (let ((here (point)))
                  (end-of-line)
                  ;; the page's line is in its frame: beamer gives its \end{frame};
                  ;; a frame that ends before it is another's, the page a macro's
                  (when (and (re-search-backward "^[ \t]*\\\\begin{frame}" nil t)
                             (save-excursion
                               (and (re-search-forward "\\\\end{frame}" nil t)
                                    (>= (point) here))))
                    (let ((marker (point-marker)))
                      (setq holtzman--frame-start
                            (list holtzman--page-source marker holtzman--page))
                      marker)))))))))))

(defun holtzman--frame ()
  "The frame of the page on display: (BUFFER BEG END), or nil.
BEG is at its \\begin{frame}, END after its \\end{frame}."
  (let ((start (holtzman--frame-marker)))
    (when start
      (with-current-buffer (marker-buffer start)
        (save-restriction
          (widen)
          (save-excursion
            (goto-char start)
            (when (re-search-forward "\\\\end{frame}" nil t)
              (list (current-buffer) (marker-position start) (point)))))))))

(defun holtzman--layer (beg end)
  "The tvlayer between BEG and END of this buffer: (FROM . TO), or nil.
FROM is after its \\begin{tvlayer}, TO at its \\end{tvlayer}."
  (save-excursion
    (goto-char beg)
    (when (re-search-forward "\\\\begin{tvlayer}" end t)
      (let ((from (point)))
        (when (re-search-forward "\\\\end{tvlayer}" end t)
          (cons from (match-beginning 0)))))))

(defun holtzman--statement-end (pos limit)
  "After the semicolon that ends the TikZ statement at POS, before LIMIT."
  (save-excursion
    (goto-char pos)
    (let ((depth 0) end)
      (while (and (not end) (< (point) limit))
        (let ((c (char-after)))
          (cond ((eq c ?\\) (forward-char 1))
                ((eq c ?%) (end-of-line))
                ((memq c '(?\{ ?\[)) (setq depth (1+ depth)))
                ((memq c '(?\} ?\])) (setq depth (1- depth)))
                ((and (eq c ?\;) (= depth 0)) (setq end (1+ (point))))))
        (forward-char 1))
      end)))

(defun holtzman--statements (from to)
  "The objects' nodes between FROM and TO of this buffer: ((BEG . END) …)."
  (save-excursion
    (goto-char from)
    (let (statements)
      (while (re-search-forward "\\\\node[ \t\n]*\\[tv[],]" to t)
        (let* ((beg (match-beginning 0))
               (end (holtzman--statement-end beg to)))
          (when end
            (push (cons beg end) statements)
            (goto-char end))))
      (nreverse statements))))

(defun holtzman--frame-statements ()
  "The objects' nodes on the page on display: ((BUFFER BEG END) …), in order."
  (pcase-let ((`(,buf ,beg ,end) (holtzman--frame)))
    (when buf
      (with-current-buffer buf
        (let ((layer (holtzman--layer beg end)))
          (and layer
               (mapcar (lambda (s) (list buf (car s) (cdr s)))
                       (holtzman--statements (car layer) (cdr layer)))))))))

(defun holtzman--statement (k)
  "Object K's node in the source: (BUFFER BEG END) with markers, or nil."
  (pcase-let ((`(,buf ,beg ,end) (holtzman--frame)))
    (when buf
      (with-current-buffer buf
        (let* ((layer (holtzman--layer beg end))
               (statement (and layer (nth (1- k) (holtzman--statements
                                                  (car layer) (cdr layer))))))
          (when statement
            (list buf (copy-marker (car statement)) (copy-marker (cdr statement) t))))))))

(defun holtzman--number (v)
  "V rounded to half a unit, as written in the source."
  (let ((r (/ (round (* v 2)) 2.0)))
    (if (= r (ftruncate r)) (format "%d" (truncate r)) (format "%.1f" r))))

(defconst holtzman--at-regexp "\\_<at[ \t\n]*(\\([^,()]*\\),\\([^()]*\\))"
  "A node's place in the source, its centre: at (X,Y).")

(defconst holtzman--keys
  '((width . "[[,][ \t\n]*\\(width\\)=")
    (height . "[[,][ \t\n]*\\(height\\)=")
    (text-width . "\\(text width\\)=")
    (min-width . "\\(minimum width\\)=")
    (min-height . "\\(minimum height\\)="))
  "Where a node gives each of its sizes: the key before its NUMBER\\tvu.
A picture's width and height are \\includegraphics's; a text box's width
its text width; a shape's or a line's its minimum width and height.")

(defun holtzman--kind (statement)
  "What STATEMENT, (BUFFER BEG END), puts on the slide.
One of `picture', `line', `shape' or `text'."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (cond ((search-forward "\\includegraphics" end t) 'picture)
              ((progn (goto-char beg) (search-forward "tv line" end t)) 'line)
              ((progn (goto-char beg) (search-forward "tv shape" end t)) 'shape)
              (t 'text))))))

(defun holtzman--key-value (statement key)
  "The size STATEMENT gives KEY (see `holtzman--keys'), or nil."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (when (re-search-forward (concat (cdr (assq key holtzman--keys))
                                         "\\(-?[0-9.]+\\)\\\\tvu")
                                 end t)
          (string-to-number (match-string 2)))))))

(defun holtzman--set-key (statement key value &optional after)
  "Make STATEMENT give KEY the size VALUE, when it gives KEY a size.
With AFTER, a key it lacks is added after the size it gives AFTER."
  (pcase-let ((`(,buf ,beg ,end) statement)
              (new (holtzman--number (max 1 value))))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (cond
         ((re-search-forward (concat (cdr (assq key holtzman--keys))
                                     "\\(-?[0-9.]+\\)\\\\tvu")
                             end t)
          (unless (equal (match-string 2) new)
            (replace-match new t t nil 2)))
         ((and after
               (progn (goto-char beg)
                      (re-search-forward (concat (cdr (assq after holtzman--keys))
                                                 "-?[0-9.]+\\\\tvu")
                                         end t)))
          (insert (format ",%s=%s\\tvu"
                          (pcase key ('min-height "minimum height") ('min-width "minimum width")
                                 ('text-width "text width") (_ (symbol-name key)))
                          new))))))))

(defun holtzman--centre (statement)
  "STATEMENT's place in the source, the centre of its object: (X . Y), or nil."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (when (re-search-forward holtzman--at-regexp end t)
          (let ((x (ignore-errors (string-to-number (match-string 1))))
                (y (ignore-errors (string-to-number (match-string 2)))))
            (and x y (cons x y))))))))

(defun holtzman--source-box (statement box)
  "STATEMENT's box, (X Y W H), as its source gives it.
BOX is what TeX reported, which lags behind an edit just made: the
source has the last word on the centre and on the sizes it writes down;
a text box's height, and a picture's when only its width is written,
come from BOX, scaled with the width.  Nil when neither knows the size."
  (pcase-let* ((`(,_ ,_ ,bw ,bh) box)
               (kind (holtzman--kind statement))
               (centre (holtzman--centre statement))
               ;; a cropped picture shows a part of its width and height
               (`(,cl ,cb ,cr ,ct) (if (eq kind 'picture) (holtzman--crop statement) '(0 0 0 0)))
               (w (let ((kw (holtzman--key-value
                             statement (pcase kind ('picture 'width) ('text 'text-width) (_ 'min-width)))))
                    (if kw (* kw (- 1 cl cr)) bw)))
               (h (pcase kind
                    ('picture (or (let ((kh (holtzman--key-value statement 'height)))
                                    (and kh (* kh (- 1 cb ct))))
                                  (and bh bw w (> bw 0) (* bh (/ w bw)))))
                    ('text (or bh (holtzman--key-value statement 'min-height)))
                    (_ (or (holtzman--key-value statement 'min-height) bh 0)))))
    (if (and centre w h)
        (list (- (car centre) (/ w 2.0)) (- (cdr centre) (/ h 2.0)) w h)
      box)))

(defun holtzman--set-box (statement box &optional handle)
  "Put STATEMENT's object in BOX, (X Y W H): its centre in the middle.
With HANDLE, the handle it was resized by, its size too: a picture
dragged by a side, or already stretched, gets a height of its own; a
text box dragged by its top or bottom a minimum height."
  (pcase-let ((`(,x ,y ,w ,h) box))
    (pcase-let ((`(,buf ,beg ,end) statement))
      (with-current-buffer buf
        (save-excursion
          (goto-char beg)
          (when (re-search-forward holtzman--at-regexp end t)
            (let ((new (format "at (%s,%s)" (holtzman--number (+ x (/ w 2.0)))
                               (holtzman--number (+ y (/ h 2.0))))))
              (unless (equal (match-string 0) new)
                (replace-match new t t)))))))
    (let ((angle (nth 4 box)))
      (when (and angle (/= angle (holtzman--angle statement)))
        (holtzman--put-option statement "rotate"
                                    (and (/= angle 0) (holtzman--number angle)))))
    (when (and handle (not (eq handle 'rotate)))
      (pcase (holtzman--kind statement)
        ('picture
         ;; a cropped picture's width and height are those of all of it
         (pcase-let ((`(,cl ,cb ,cr ,ct) (holtzman--crop statement)))
           (holtzman--set-key statement 'width (/ w (max 0.05 (- 1 cl cr))))
           (holtzman--set-key statement 'height (/ h (max 0.05 (- 1 cb ct)))
                                    (and (memq handle '(n e s w)) 'width))))
        ('text
         (holtzman--set-key statement 'text-width w)
         (holtzman--set-key statement 'min-height h
                                  (and (memq handle '(n s)) 'text-width)))
        (_
         (holtzman--set-key statement 'min-width w)
         (holtzman--set-key statement 'min-height h)
         (holtzman--set-key statement 'text-width
                                  (holtzman--shape-text-width
                                   (holtzman--option statement "tv shape") w h)))))))

(defun holtzman--shape-text-width (shape width &optional height)
  "The text width that fits in a SHAPE WIDTH wide, HEIGHT high, as TikZ sizes it.
TikZ makes a shape large enough to hold its text's box: an ellipse, a
bubble or a cloud encloses it, so its box is the shape's width over the
square root of two; a diamond's or a triangle's, half of it; a pointed
end takes half the height, a slanted side at 60 degrees 0.58 of it."
  (let ((h (or height 14)))
    (max 1 (pcase shape
             ((or "ellipse" "speech" "thought" "cloud") (- (/ width (sqrt 2)) 1))
             ((or "diamond" "triangle") (- (/ width 2.0) 1))
             ("hexagon" (- width h 1))
             ("arrow" (- width (/ h 2.0) 1))
             ("trapezium" (- width (* 1.16 h) 1))
             ("parallelogram" (- width (* 0.58 h) 1))
             ("snipped" (- width 4))
             (_ (- width 2))))))

(defun holtzman--resized (box handle mx my &optional aspect)
  "BOX, (X Y W H), with its HANDLE dragged to MX MY, the opposite side still.
HANDLE is one of `nw', `n', `ne', `e', `se', `s', `sw', `w'.  With ASPECT,
a corner keeps BOX's aspect: the larger of the two sizes the mouse asks
for wins."
  (pcase-let* ((`(,x ,y ,w ,h) box)
               (left (memq handle '(nw w sw)))
               (right (memq handle '(ne e se)))
               (top (memq handle '(nw n ne)))
               (bottom (memq handle '(sw s se)))
               (nw (cond (left (- (+ x w) mx)) (right (- mx x)) (t w)))
               (nh (cond (top (- (+ y h) my)) (bottom (- my y)) (t h))))
    (when (and aspect (or left right) (or top bottom) (> w 0) (> h 0))
      (let ((s (max (/ nw w) (/ nh h))))
        (setq nw (* w s) nh (* h s))))
    (setq nw (max 1 nw) nh (max 1 nh))
    (list (if left (- (+ x w) nw) x) (if top (- (+ y h) nh) y) nw nh)))

(defun holtzman--place-dragged (statement box handle crop)
  "Write STATEMENT's object dragged by HANDLE into BOX; with CROP, cropped so.
A crop keeps the picture's size: only its centre moves."
  (if crop
      (progn (holtzman--set-crop statement crop)
             (holtzman--set-box statement box))
    (holtzman--set-box statement box handle)))

(defun holtzman--dragged (box handle mx my x0 y0 aspect)
  "BOX, (X Y W H ANGLE KIND), after a drag by HANDLE from X0 Y0 to MX MY.
No HANDLE moves it; `rotate' turns it about its centre; a line's `west'
or `east' moves that end, the other one still; the others resize it in
its own frame, the opposite side still, a picture's corners keeping its
aspect with ASPECT.  An angle within 4 degrees of a multiple of 15 is
taken to it."
  (pcase-let ((`(,x ,y ,w ,h ,a ,kind) box))
    (cl-flet ((snap (deg) (let ((s (* 15 (round deg 15))))
                            (if (< (abs (- deg s)) 4) s deg))))
      (pcase handle
        ('nil (list (+ x (- mx x0)) (+ y (- my y0)) w h a kind))
        ('rotate
         (let ((c (holtzman--global box 0 0)))
           (list x y w h
                 (snap (radians-to-degrees (atan (- (car c) mx) (- (cdr c) my))))
                 kind)))
        ((or 'west 'east)
         (let* ((other (holtzman--global box (if (eq handle 'east) (- (/ w 2.0)) (/ w 2.0)) 0))
                (dx (- mx (car other))) (dy (- my (cdr other)))
                (len (max 1 (sqrt (+ (* dx dx) (* dy dy)))))
                ;; the line's angle points from its west end to its east end
                (deg (snap (radians-to-degrees (if (eq handle 'east) (atan (- dy) dx)
                                                 (atan dy (- dx))))))
                (dir (holtzman--turned 1 0 deg))
                (cx (+ (car other) (* (if (eq handle 'east) 0.5 -0.5) len (car dir))))
                (cy (+ (cdr other) (* (if (eq handle 'east) 0.5 -0.5) len (cdr dir)))))
           (list (- cx (/ len 2.0)) (- cy (/ h 2.0)) len h deg kind)))
        (_
         (let* ((p (holtzman--local box mx my))
                (local (holtzman--resized (list (- (/ w 2.0)) (- (/ h 2.0)) w h)
                                                handle (car p) (cdr p) aspect))
                (c (holtzman--global box (+ (nth 0 local) (/ (nth 2 local) 2.0))
                                           (+ (nth 1 local) (/ (nth 3 local) 2.0)))))
           (list (- (car c) (/ (nth 2 local) 2.0)) (- (cdr c) (/ (nth 3 local) 2.0))
                 (nth 2 local) (nth 3 local) a kind)))))))

(defun holtzman--resize-handle (statement handle)
  "The handle a drag of HANDLE resizes STATEMENT's object by.
A text box's height is its text's: its corners change its width only."
  (if (eq (holtzman--kind statement) 'text)
      (pcase handle ((or 'nw 'sw) 'w) ((or 'ne 'se) 'e) (_ handle))
    handle))

(defun holtzman--gui-page-p (win)
  "Non-nil if WIN shows the page as an image, in a graphical frame."
  (and (eq win (holtzman--window))
       (not (holtzman--tty-p win))
       holtzman--png))

(defun holtzman--event-units (event)
  "Where on the slide the mouse EVENT is, in slide units: (X . Y), or nil."
  (let* ((posn (event-start event))
         (xy (posn-object-x-y posn)))
    (when (and xy (holtzman--gui-page-p (posn-window posn)))
      (let ((u (holtzman--units-per-pixel)))
        (cons (* (car xy) u) (* (cdr xy) u))))))

(defun holtzman-mouse-down (event)
  "Select, move or resize the object under the mouse EVENT on the page.
A press on an object selects it; a drag moves it, or, from a handle of
the object selected, resizes it (a picture's corners keep its aspect);
the source follows as it moves, and the whole drag is one undo.  A
press on one of several selected, or of a group, drags them all.  A
double click types its text on the slide.  A press elsewhere takes the
selection away and marks where the next object goes; on a slide, a drag
from there frames the objects to select; a click, or elsewhere a drag,
does what it did before: jump to the source, copy text."
  (interactive "e")
  (let* ((posn (event-start event))
         (win (posn-window posn))
         ;; the slide tools off, a deck is as any document: nothing to select
         (at (and (or holtzman-slide-tools (not (holtzman--beamer-p)))
                  (holtzman--event-units event)))
         (hit (and at (holtzman--hit (car at) (cdr at)))))
    (holtzman-text-done)
    (unless (and hit (eql (car hit) holtzman--cropping))
      (setq holtzman--cropping nil))
    (when at
      (setq holtzman--anchor at))
    (cond
     ((and hit (cadr hit))
      (select-window win)
      (holtzman--drag event (car hit) (cadr hit)))
     (hit
      (select-window win)
      (let* ((now (holtzman--selection))
             (ks (if (and (cdr now) (memq (car hit) now))
                     now
                   (holtzman--group-of (car hit)))))
        (if (cdr ks)
            (progn
              (holtzman--select (cons (car hit) (delq (car hit) (copy-sequence ks))))
              (holtzman--drag-all event ks))
          (holtzman--drag event (car hit) nil))))
     (t
      (holtzman--select nil)
      (holtzman--draw-page)
      (when (and at (holtzman--deck-p))
        (select-window win)
        (let ((ev (holtzman--wait-drag event)))
          (cond
           ((memq 'double (event-modifiers event))
            ;; a double click on the slide's own title or text types it there
            (let ((what (holtzman--flow-hit (holtzman--flow-ready) (car at) (cdr at))))
              (if what
                  (holtzman--type-flow what)
                (when (and ev (not (eq ev 'moved))) (push ev unread-command-events)))))
           ((not (eq ev 'moved))
            (when ev (push ev unread-command-events)))
           ;; a drag on one of the slide's own pictures makes it a box and moves it
           ((let ((n (holtzman--flow-picture-at at)))
              (and n (progn (holtzman--flow-drag event n) t))))
           ;; a drag on the slide's own text makes it a box and moves it
           ((eq (holtzman--flow-hit (holtzman--flow-ready) (car at) (cdr at)) 'body)
            (holtzman--flow-drag event))
           (t (holtzman--band event)))))))))

(defun holtzman--drag-all (event ks)
  "Drag the objects KS together from the press EVENT until the release."
  (let* ((statements (mapcar #'holtzman--statement ks))
         (boxes (mapcar (lambda (k) (cdr (assq k (holtzman--boxes)))) ks))
         (posn (event-start event))
         (win (posn-window posn))
         (xy (posn-x-y posn))
         (oxy (posn-object-x-y posn))
         (origin (cons (- (car xy) (car oxy)) (- (cdr xy) (cdr oxy))))
         (u (holtzman--units-per-pixel))
         (x0 (* (car oxy) u))
         (y0 (* (cdr oxy) u))
         (mouse-fine-grained-tracking t)
         (group (and (car statements) (prepare-change-group (car (car statements)))))
         (done (make-list (length ks) (cons 0 0)))
         moved dx dy ev)
    (holtzman--draw-page)
    (when group
      (activate-change-group group))
    (cl-flet ((follow (p)
                (let ((pxy (posn-x-y p)))
                  (when (and pxy (eq (posn-window p) win))
                    (setq dx (- (* (- (car pxy) (car origin)) u) x0)
                          dy (- (* (- (cdr pxy) (cdr origin)) u) y0)
                          moved (or moved (> (abs dx) 0.3) (> (abs dy) 0.3))))))
              (place ()
                ;; each one moved by what it still lacks of the whole move
                (setq done (seq-mapn (lambda (statement d)
                                       (when statement
                                         (holtzman--shift statement (- dx (car d)) (- dy (cdr d))))
                                       (cons dx dy))
                                     statements done))))
      (unwind-protect
          (progn
            (track-mouse
              (setq track-mouse 'dragging)
              (while (mouse-movement-p (setq ev (read-event)))
                (follow (event-start ev))
                (when moved
                  (setq holtzman--outlines
                        (mapcar (lambda (b) (and b (append (list (+ (nth 0 b) dx) (+ (nth 1 b) dy))
                                                           (nthcdr 2 b))))
                                boxes))
                  (holtzman--draw-page)
                  (when (or (not holtzman--waiting)
                            (> (- (float-time) holtzman--waiting) 0.3))
                    (setq holtzman--waiting (float-time))
                    (place)))))
            (when (and (consp ev) (memq 'drag (event-modifiers ev)))
              (follow (event-end ev)))
            (when moved
              (place)))
        (when group
          (accept-change-group group)
          (undo-amalgamate-change-group group))
        (setq holtzman--outlines nil)
        (holtzman--draw-page)))))

(defun holtzman--drag (event k corner)
  "Drag object K from the press EVENT until the release, by handle CORNER if any."
  (let* ((statement (holtzman--statement k))
         (box (and statement
                   (let ((b (holtzman--source-box statement
                                                        (cdr (assq k (holtzman--objects))))))
                     (and b (append (seq-take b 4)
                                    (list (holtzman--angle statement)
                                          (holtzman--kind statement)))))))
         (pointer (and corner box (holtzman--handle-pointer box corner)))
         ;; a picture being cropped, moved: all of it moves with what shows
         (full (and (not corner) (eql holtzman--cropping k)
                    (eql (car holtzman--crop-full) k) (cdr holtzman--crop-full)))
         (corner (and corner statement (holtzman--resize-handle statement corner)))
         (aspect (and statement (eq (holtzman--kind statement) 'picture)
                      (not (holtzman--key-value statement 'height))))
         (crop (and corner (eql holtzman--cropping k) (holtzman--crop statement)))
         ;; a move snaps to the other objects' edges and middles, and the slide's
         (others (and (not corner)
                      (mapcar (lambda (o) (holtzman--extent (cdr o)))
                              (seq-remove (lambda (o) (eql (car o) k)) (holtzman--boxes)))))
         (posn (event-start event))
         (win (posn-window posn))
         (xy (posn-x-y posn))
         (oxy (posn-object-x-y posn))
         (origin (cons (- (car xy) (car oxy)) (- (cdr xy) (cdr oxy))))
         (u (holtzman--units-per-pixel))
         (x0 (* (car oxy) u))
         (y0 (* (cdr oxy) u))
         (double (memq 'double (event-modifiers event)))
         (mouse-fine-grained-tracking t)
         (group (and statement (prepare-change-group (car statement))))
         moved new new-crop ev)
    (setq holtzman--selected k)
    (holtzman--draw-page)
    (when group
      (activate-change-group group))
    (cl-flet ((follow (p)
                ;; the place and size for the mouse at P, a position in WIN
                (let ((pxy (posn-x-y p)))
                  (when (and box statement pxy (eq (posn-window p) win))
                    (let ((mx (* (- (car pxy) (car origin)) u))
                          (my (* (- (cdr pxy) (cdr origin)) u)))
                      (setq moved (or moved (> (abs (- mx x0)) 0.3) (> (abs (- my y0)) 0.3)))
                      (when moved
                        (setq new (if crop
                                      (let ((c (holtzman--cropped box crop corner mx my)))
                                        (setq new-crop (cdr c))
                                        (car c))
                                    (holtzman--dragged box corner mx my x0 y0 aspect)))
                        (unless corner
                          (pcase-let ((`(,gx ,gy ,guides) (holtzman--guides-for new others)))
                            (setq new (append (list (+ (nth 0 new) gx) (+ (nth 1 new) gy))
                                              (nthcdr 2 new))
                                  holtzman--guides guides)))
                        (when full
                          (let ((dx (- (nth 0 new) (nth 0 box))) (dy (- (nth 1 new) (nth 1 box))))
                            (setq holtzman--crop-full
                                  (cons k (mapcar (lambda (c) (cons (+ (car c) dx) (+ (cdr c) dy)))
                                                  full)))))))))))
      (unwind-protect
          (progn
            (track-mouse
              ;; the pointer keeps the shape it had at the press
              (setq track-mouse 'dragging
                    holtzman--drag-pointer pointer)
              (while (mouse-movement-p (setq ev (read-event)))
                (follow (event-start ev))
                (when new
                  (setq holtzman--outline new)
                  (holtzman--draw-page)
                  ;; one change at a time: the next once its page came
                  (when (or (not holtzman--waiting)
                            (> (- (float-time) holtzman--waiting) 0.3))
                    (setq holtzman--waiting (float-time))
                    (holtzman--place-dragged statement new corner new-crop)))))
            ;; the release has the last word, whether motion events came or not
            (when (and (consp ev) (memq 'drag (event-modifiers ev)))
              (follow (event-end ev)))
            (when new
              (holtzman--place-dragged statement new corner new-crop)))
        (when group
          (accept-change-group group)
          (undo-amalgamate-change-group group))
        (setq holtzman--outline nil
              holtzman--guides nil
              holtzman--drag-pointer nil)
        (holtzman--draw-page)))
    (cond
     ((and double (not moved))
      (holtzman-edit-text))
     ((not moved)
      (message "Drag it to move it, a handle to resize it; right-click it for more")))))

(defun holtzman--selected-statement ()
  "The node of the object selected: (BUFFER BEG END), or a user error."
  (or (and holtzman--selected
           (holtzman--statement holtzman--selected))
      (user-error "No object selected on the page")))

(defun holtzman-deselect ()
  "Take the selection away from the object selected, and end cropping it."
  (interactive)
  (setq holtzman--selected nil
        holtzman--cropping nil)
  (holtzman--draw-page))

(defun holtzman-edit-object ()
  "Show the node of the object selected in the source window, to edit it.
The cursor goes into its text: a text box's words, a picture's
\\includegraphics."
  (interactive)
  (pcase-let ((`(,buf ,beg ,end) (holtzman--selected-statement))
              (win (holtzman--source-window)))
    (unless (window-live-p win)
      (user-error "No source window"))
    (set-window-buffer win buf)
    (select-window win)
    (goto-char beg)
    (if (re-search-forward "\\_<at[ \t\n]*([^()]*)[ \t\n]*{" end t)
        (when (looking-at "\\(Text\\)}")
          (holtzman--select-placeholder (point) (match-end 1)))
      (goto-char beg))))

(defvar-local holtzman--placeholder-text nil
  "The placeholder word selected in this buffer, that typing replaces.")

(defun holtzman--select-placeholder (beg end)
  "Select the placeholder word from BEG to END: what is typed first replaces it.
Point goes to BEG."
  (goto-char beg)
  (push-mark end t t)
  (setq holtzman--placeholder-text (buffer-substring-no-properties beg end))
  (add-hook 'pre-command-hook #'holtzman--placeholder nil t))

(defun holtzman--placeholder ()
  "Delete the placeholder word selected before the first thing typed."
  (remove-hook 'pre-command-hook #'holtzman--placeholder t)
  (when (and (symbolp this-command)
             ;; self-insert-command, AUCTeX's TeX-insert-quote and the like, yank
             (string-match-p "insert\\|yank" (symbol-name this-command))
             (use-region-p)
             (equal (buffer-substring-no-properties (region-beginning) (region-end))
                    holtzman--placeholder-text))
    (delete-region (region-beginning) (region-end))))

(defun holtzman--shift (statement dx dy)
  "Move STATEMENT's object by DX DY slide units."
  (let ((centre (holtzman--centre statement)))
    (when centre
      (holtzman--set-box statement (list (+ (car centre) dx) (+ (cdr centre) dy) 0 0)))))

(defun holtzman--nudge (dx dy)
  "Move the object selected by DX DY slide units."
  (holtzman--shift (holtzman--selected-statement) dx dy))

(defun holtzman--arrow (dx dy page)
  "Move the object selected by DX DY, or turn PAGE pages if none is."
  (if holtzman--selected
      (holtzman--nudge dx dy)
    (holtzman--turn page)))

(defun holtzman-left (n)
  "Move the object selected left half a unit, N with a prefix; or turn back."
  (interactive "p")
  (holtzman--arrow (- (* 0.5 n)) 0 -1))

(defun holtzman-right (n)
  "Move the object selected right half a unit, N with a prefix; or turn on."
  (interactive "p")
  (holtzman--arrow (* 0.5 n) 0 1))

(defun holtzman-up (n)
  "Move the object selected up half a unit (N with a prefix), or turn back."
  (interactive "p")
  (holtzman--arrow 0 (- (* 0.5 n)) -1))

(defun holtzman-down (n)
  "Move the object selected down half a unit (N with a prefix), or turn the page."
  (interactive "p")
  (holtzman--arrow 0 (* 0.5 n) 1))

(defun holtzman-resize (factor)
  "Make the object selected FACTOR times as large, about its centre."
  (let* ((statement (holtzman--selected-statement))
         (box (holtzman--source-box
               statement (cdr (assq holtzman--selected (holtzman--objects))))))
    (pcase-let ((`(,x ,y ,w ,h) box))
      (when (and w h)
        (let ((nw (* factor w)) (nh (* factor h)))
          (holtzman--set-box statement
                                   (list (- (+ x (/ w 2.0)) (/ nw 2.0)) (- (+ y (/ h 2.0)) (/ nh 2.0))
                                         nw nh)
                                   'se))))))

(defun holtzman-larger ()
  "Make the object selected a tenth wider, its aspect kept."
  (interactive)
  (holtzman-resize 1.1))

(defun holtzman-smaller ()
  "Make the object selected a tenth narrower, its aspect kept."
  (interactive)
  (holtzman-resize (/ 1 1.1)))

(defun holtzman--statement-region (statement)
  "STATEMENT's whole lines: (BEG . END), END after its newline."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (cons (progn (goto-char beg) (line-beginning-position))
              (progn (goto-char end) (min (point-max) (1+ (line-end-position)))))))))

(defun holtzman--selected-statements ()
  "The nodes of the objects selected: ((BUFFER BEG END) …), markers, in order."
  (or (delq nil (mapcar #'holtzman--statement (holtzman--selection)))
      (list (holtzman--selected-statement))))

(defun holtzman--take-out (statements)
  "Delete the nodes STATEMENTS, whole lines, and return their text, in order."
  (let ((regions (mapcar (lambda (statement)
                           (let ((r (holtzman--statement-region statement)))
                             (with-current-buffer (car statement)
                               (list (current-buffer) (copy-marker (car r)) (copy-marker (cdr r))))))
                         statements)))
    (prog1 (mapconcat (lambda (r) (with-current-buffer (car r)
                                    (buffer-substring (nth 1 r) (nth 2 r))))
                      regions "")
      (dolist (r regions)
        (with-current-buffer (car r)
          (delete-region (nth 1 r) (nth 2 r))
          (set-marker (nth 1 r) nil)
          (set-marker (nth 2 r) nil))))))

(defun holtzman-delete-object ()
  "Delete the objects selected from their slide, onto the kill ring."
  (interactive)
  (kill-new (holtzman--take-out (holtzman--selected-statements)))
  (holtzman--select nil)
  (holtzman--draw-page)
  (message "Deleted (C-y pastes it back)"))

(defun holtzman-backspace ()
  "Delete the object selected, or turn back a page if none is."
  (interactive)
  (if holtzman--selected
      (holtzman-delete-object)
    (holtzman-previous)))

(defun holtzman-duplicate-object ()
  "Put a copy of the object selected over it, a little lower and to the right.
The copy is selected.  Several selected are copied over all the others."
  (interactive)
  (if (cdr (holtzman--selection))
      (let ((texts (mapcar (lambda (statement)
                             (with-current-buffer (car statement)
                               (buffer-substring-no-properties (nth 1 statement) (nth 2 statement))))
                           (holtzman--selected-statements)))
            ks)
        (dolist (text texts)
          (holtzman--shift (holtzman--insert-object text) 3 3)
          (push holtzman--selected ks))
        (holtzman--select (nreverse ks))
        (holtzman--draw-page))
    (holtzman--duplicate-one)))

(defun holtzman--duplicate-one ()
  "Put a copy of the object selected over it, and select it."
  (let* ((statement (holtzman--selected-statement))
         (region (holtzman--statement-region statement))
         copy)
    (with-current-buffer (car statement)
      (save-excursion
        (let ((text (buffer-substring (car region) (cdr region))))
          (goto-char (cdr region))
          (unless (bolp) (insert "\n"))
          (setq copy (list (current-buffer) (point-marker) nil))
          (insert text)
          (setcar (cddr copy) (point-marker)))))
    (holtzman--shift copy 3 3)
    (setq holtzman--selected (1+ holtzman--selected))))

(defun holtzman--swap-statements (k l)
  "Swap the nodes of objects K and L of the page on display, K before L."
  (let ((a (holtzman--statement k))
        (b (holtzman--statement l)))
    (when (and a b)
      (with-current-buffer (car a)
        (let ((ta (buffer-substring (nth 1 a) (nth 2 a)))
              (tb (buffer-substring (nth 1 b) (nth 2 b))))
          (save-excursion
            (goto-char (nth 1 b))
            (delete-region (nth 1 b) (nth 2 b))
            (insert ta)
            (goto-char (nth 1 a))
            (delete-region (nth 1 a) (nth 2 a))
            (insert tb))))
      t)))

(defun holtzman-raise-object ()
  "Bring the object selected one step forward, over the next one."
  (interactive)
  (holtzman--selected-statement)
  (when (holtzman--swap-statements holtzman--selected (1+ holtzman--selected))
    (setq holtzman--selected (1+ holtzman--selected))))

(defun holtzman-lower-object ()
  "Send the object selected one step back, under the one before."
  (interactive)
  (holtzman--selected-statement)
  (when (and (> holtzman--selected 1)
             (holtzman--swap-statements (1- holtzman--selected) holtzman--selected))
    (setq holtzman--selected (1- holtzman--selected))))

;;; New objects: a picture (picked, pasted or dropped) or a text box, at the
;;; last click on the slide.  The preamble's definitions and the frame's
;;; tvlayer are added the first time.

(defun holtzman--root-buffer ()
  "The buffer of the document's root file."
  (or (find-buffer-visiting holtzman--root)
      (find-file-noselect holtzman--root)))

(defun holtzman--input-files (buf)
  "The files BUF reads with \\input or \\include, that exist, in order."
  (with-current-buffer buf
    (save-excursion
      (goto-char (point-min))
      (let ((dir (file-name-directory holtzman--root)) files)
        (while (re-search-forward "^[ \t]*\\\\\\(?:input\\|include\\){\\([^}]+\\)}" nil t)
          (let ((file (expand-file-name (match-string 1) dir)))
            (setq file (seq-find #'file-exists-p (list (concat file ".tex") file)))
            (when (and file (not (file-directory-p file)))
              (push file files))))
        (nreverse files)))))

(defun holtzman--ensure-preamble ()
  "Put `holtzman-slides-preamble' before \\begin{document}, unless there.
Looked for in the root file and the files it reads; an older block,
between the same first and last lines, is replaced.  Non-nil when the
block was put in or replaced."
  (let* ((root (holtzman--root-buffer))
         (buffers (cons root (mapcar (lambda (f) (or (find-buffer-visiting f) (find-file-noselect f)))
                                     (holtzman--input-files root))))
         (marker "% holtzman slides: begin")
         (found nil)
         (changed nil))
    (dolist (b buffers)
      (with-current-buffer b
        (save-excursion
          (save-restriction
            (widen)
            (goto-char (point-min))
            (when (search-forward marker nil t)
              (setq found t)
              (let ((beg (match-beginning 0)))
                (when (search-forward "% holtzman slides: end" nil t)
                  (let ((end (min (point-max) (1+ (line-end-position)))))
                    (unless (equal (buffer-substring-no-properties beg end)
                                   holtzman-slides-preamble)
                      (goto-char beg)
                      (delete-region beg end)
                      (insert holtzman-slides-preamble)
                      (setq changed t))))))))))
    (unless found
      (let ((home (seq-find (lambda (b) (with-current-buffer b
                                          (save-excursion
                                            (goto-char (point-min))
                                            (re-search-forward "^[ \t]*\\\\begin{document}" nil t))))
                            buffers)))
        (unless home
          (user-error "No \\begin{document} in %s or the files it reads"
                      (file-name-nondirectory holtzman--root)))
        (with-current-buffer home
          (save-excursion
            (goto-char (point-min))
            (re-search-forward "^[ \t]*\\\\begin{document}")
            (goto-char (line-beginning-position))
            (insert holtzman-slides-preamble)
            (setq changed t)))))
    changed))

(defun holtzman--ensure-layer ()
  "The tvlayer of the frame on display, made if it has none: (BUFFER FROM TO)."
  (pcase-let ((`(,buf ,beg ,end) (or (holtzman--frame)
                                     (user-error "No frame found in the source for this page"))))
    (with-current-buffer buf
      (unless (holtzman--layer beg end)
        (save-excursion
          (goto-char end)
          (search-backward "\\end{frame}" beg)
          (let ((indent (buffer-substring (line-beginning-position)
                                          (save-excursion (back-to-indentation) (point)))))
            (if (looking-back "^[ \t]*" (line-beginning-position))
                (progn (goto-char (line-beginning-position))
                       (insert indent "  \\begin{tvlayer}\n" indent "  \\end{tvlayer}\n"))
              (insert "\n" indent "  \\begin{tvlayer}\n" indent "  \\end{tvlayer}\n" indent)))))
      (pcase-let* ((`(,_ ,beg2 ,end2) (holtzman--frame))
                   (layer (holtzman--layer beg2 end2)))
        (list buf (car layer) (cdr layer))))))

(defun holtzman--insert-object (node)
  "Add NODE, a TikZ statement, to the slide on display, over the others.
It is selected.  Returns its statement."
  (unless (process-live-p holtzman--process)
    (user-error "Holtzman is not running"))
  ;; the frame first: the page's line is stale once the preamble's lines are in
  (let ((start (or (holtzman--frame-marker)
                   (user-error "No \\begin{frame} in the source holds this slide (one a macro makes?): nothing can be placed on it"))))
    (unless (seq-find (lambda (f) (and (eq (nth 0 f) (marker-buffer start))
                                       (= (nth 1 f) start)))
                      (holtzman--deck-frames))
      (user-error "This slide comes from a macro or the preamble (%s): nothing can be placed on it"
                  (buffer-name (marker-buffer start)))))
  (holtzman--ensure-preamble)
  (pcase-let ((`(,buf ,from ,to) (holtzman--ensure-layer)))
    (with-current-buffer buf
      (let ((count (length (holtzman--statements from to))))
        (save-excursion
          (goto-char to)
          (let ((indent (if (looking-back "^\\([ \t]*\\)" (line-beginning-position))
                            (match-string 1) "")))
            (goto-char (line-beginning-position))
            (insert indent "  " node "\n")))
        (setq holtzman--selected (1+ count))
        (holtzman--statement (1+ count))))))

(defun holtzman--place ()
  "Where a new object goes: the last click on the slide, or near its middle."
  (or holtzman--anchor (cons 30 20)))

(defconst holtzman--image-regexp "\\.\\(?:png\\|jpe?g\\|pdf\\)\\'"
  "A picture TeX can include.")

(defun holtzman--image-path (file)
  "FILE as the document names it: relative to its folder.
A file from outside the folder is copied into its figures/ first."
  (let* ((dir (file-name-directory holtzman--root))
         (relative (file-relative-name file dir)))
    (if (not (string-prefix-p ".." relative))
        relative
      (let* ((figures (expand-file-name "figures" dir))
             (target (expand-file-name (file-name-nondirectory file) figures))
             (n 1))
        (make-directory figures t)
        (while (file-exists-p target)
          (setq n (1+ n)
                target (expand-file-name (format "%s-%d.%s" (file-name-base file) n
                                                 (file-name-extension file))
                                         figures)))
        (copy-file file target)
        (file-relative-name target dir)))))

(defun holtzman--insert-image (file)
  "Put the picture FILE on the slide on display, at the last click."
  (let ((place (holtzman--place))
        (path (holtzman--image-path (expand-file-name file))))
    (holtzman--insert-object
     (format "\\node[tv] at (%s,%s) {\\includegraphics[width=30\\tvu]{%s}};"
             (holtzman--number (car place)) (holtzman--number (cdr place))
             path))
    (holtzman--draw-page)
    (message "Picture %s placed: drag it, or a corner of it" path)))

(defun holtzman-insert-image (file)
  "Put the picture FILE (PNG, JPEG or PDF) on the slide, at the last click.
A file from outside the document's folder is copied into its figures/."
  (interactive
   (list (read-file-name "Picture: " nil nil t nil
                         (lambda (f) (or (file-directory-p f)
                                         (string-match-p holtzman--image-regexp (downcase f)))))))
  (holtzman--insert-image file))

(defun holtzman--clipboard-png ()
  "The PNG picture on the clipboard, as bytes, or nil."
  (or (let ((data (ignore-errors (gui-get-selection 'CLIPBOARD 'image/png))))
        (and (stringp data) (string-prefix-p "\x89PNG" data) data))
      (and (executable-find "wl-paste")
           (with-temp-buffer
             (set-buffer-multibyte nil)
             (and (eq 0 (let ((coding-system-for-read 'binary))
                          (call-process "wl-paste" nil t nil "--no-newline" "--type" "image/png")))
                  (string-prefix-p "\x89PNG" (buffer-string))
                  (buffer-string))))))

(defun holtzman-paste-image ()
  "Put the clipboard's picture (a screenshot) on the slide, at the last click.
It is saved in the document's figures/ as pasted-DATE-TIME.png."
  (interactive)
  (let ((data (or (holtzman--clipboard-png)
                  (user-error "No picture on the clipboard")))
        (file (expand-file-name (format-time-string "figures/pasted-%Y%m%d-%H%M%S.png")
                                (file-name-directory holtzman--root))))
    (make-directory (file-name-directory file) t)
    (let ((coding-system-for-write 'no-conversion))
      (write-region data nil file nil 'silent))
    (holtzman--insert-image file)))

(defun holtzman--drop (url _action)
  "Put the picture dropped on the page, URL, where it was dropped."
  (let ((file (dnd-get-local-file-name url t)))
    (when (and file (string-match-p holtzman--image-regexp (downcase file)))
      (pcase-let* ((`(,frame ,x . ,y) (mouse-pixel-position))
                   (posn (and frame x (posn-at-x-y x y frame)))
                   (at (and posn (holtzman--event-units (list 'mouse-movement posn)))))
        (when at
          (setq holtzman--anchor at)))
      (holtzman--insert-image file)
      'private)))

(defun holtzman-add-text ()
  "Put a text box on the slide, at the last click, and type its text there.
The word Text is selected in the small box under it: type over it."
  (interactive)
  (let ((place (holtzman--place)))
    (holtzman--insert-object
     (format "\\node[tv,text width=40\\tvu,align=left] at (%s,%s) {Text};"
             (holtzman--number (car place)) (holtzman--number (cdr place))))
    (holtzman--draw-page)
    (holtzman-edit-text)))

(defun holtzman--move-to-end (front)
  "Put the objects selected over all the others, or with FRONT nil under them.
They keep their order among themselves."
  (let* ((statements (holtzman--selected-statements))
         (count (length statements))
         (n (length (holtzman--frame-statements)))
         (buf (car (car statements)))
         (text (holtzman--take-out statements)))
    (with-current-buffer buf
      (pcase-let* ((`(,_ ,beg ,end) (holtzman--frame))
                   (layer (holtzman--layer beg end)))
        (save-excursion
          (if front
              (goto-char (save-excursion (goto-char (cdr layer)) (line-beginning-position)))
            (goto-char (car layer))
            (forward-line 1))
          (insert text))))
    (holtzman--select (number-sequence (if front (1+ (- n count)) 1) (if front n count)))
    (holtzman--draw-page)))

(defun holtzman-bring-to-front ()
  "Put the object selected over all the others on its slide."
  (interactive)
  (holtzman--move-to-end t))

(defun holtzman-send-to-back ()
  "Put the object selected under all the others on its slide."
  (interactive)
  (holtzman--move-to-end nil))

(defun holtzman-copy-object ()
  "Copy the objects selected, to paste them on this slide or another."
  (interactive)
  (kill-new (mapconcat (lambda (statement)
                         (let ((r (holtzman--statement-region statement)))
                           (with-current-buffer (car statement)
                             (buffer-substring-no-properties (car r) (cdr r)))))
                       (holtzman--selected-statements) ""))
  (message "Copied: paste it with a right click"))

(defun holtzman--copied-objects ()
  "The objects last copied or cut, their nodes, if that is what was copied last."
  (let ((text (ignore-errors (current-kill 0 t))))
    (when (and (stringp text) (string-match-p "\\`[ \t\n]*\\\\node[ \t\n]*\\[tv[],]" text))
      (with-temp-buffer
        (insert text)
        (let ((statements (holtzman--statements (point-min) (point-max))))
          (and statements
               (string-match-p "\\`[ \t\n]*\\'"
                               (buffer-substring (cdr (car (last statements))) (point-max)))
               (mapcar (lambda (s) (buffer-substring-no-properties (car s) (cdr s)))
                       statements)))))))

(defun holtzman-paste ()
  "Paste on the slide what was copied: a picture, or an object.
A picture on the clipboard (a screenshot) is saved in the document's
figures/ and put where the slide was last clicked; an object copied or
cut goes where it was, a little lower when that place is taken."
  (interactive)
  (let ((objects (holtzman--copied-objects)))
    (cond
     ((and (not objects) (holtzman--clipboard-png))
      (holtzman-paste-image))
     (objects
      (let* ((places (delq nil (mapcar #'holtzman--centre
                                       (holtzman--frame-statements))))
             (statements (mapcar #'holtzman--insert-object objects))
             (n (length (holtzman--frame-statements))))
        (while (seq-some (lambda (s) (member (holtzman--centre s) places)) statements)
          (dolist (s statements)
            (holtzman--shift s 3 3)))
        (holtzman--select (number-sequence (1+ (- n (length statements))) n))
        (holtzman--draw-page)))
     (t (user-error "Nothing to paste: no picture on the clipboard, no object copied")))))

(defun holtzman-undo ()
  "Undo the last change to the slide on display's source."
  (interactive)
  (let ((frame (holtzman--frame)))
    (with-current-buffer (if frame (car frame) (holtzman--root-buffer))
      (undo-only)))
  ;; an undo may move the picture being cropped: cropping ends, its outline taken afresh next time
  (when holtzman--cropping
    (setq holtzman--cropping nil)
    (holtzman--draw-page)))

(defun holtzman-redo ()
  "Redo the last change undone in the slide on display's source."
  (interactive)
  (let ((frame (holtzman--frame)))
    (with-current-buffer (if frame (car frame) (holtzman--root-buffer))
      (undo-redo)))
  ;; an undo may move the picture being cropped: cropping ends, its outline taken afresh next time
  (when holtzman--cropping
    (setq holtzman--cropping nil)
    (holtzman--draw-page)))

;;; The toolbar, the menus and the picture panel: everything above on the
;;; slide reached with the mouse, as in Google Slides.  The toolbar is the
;;; page window's header line on a Beamer deck: icons drawn as SVG, in the
;;; colours of the theme; a right click on the slide opens a menu of what
;;; can be done there; the menu bar has a Slides menu.

(defvar holtzman--deck nil
  "Whether the document on display is a Beamer deck: (ROOT . DECK-P).")

(defun holtzman--deck-p ()
  "Non-nil if the document on display is a Beamer deck with the slide tools.
The tools off (`holtzman-slide-tools'), it is shown as any document."
  (and holtzman-slide-tools (holtzman--beamer-p)))

(defun holtzman--beamer-p ()
  "Non-nil if the document on display is a Beamer deck."
  (when holtzman--root
    (unless (equal (car holtzman--deck) holtzman--root)
      (setq holtzman--deck
            (cons holtzman--root
                  (with-current-buffer (holtzman--root-buffer)
                    (save-excursion
                      (save-restriction
                        (widen)
                        (goto-char (point-min))
                        (and (re-search-forward
                              "^[ \t]*\\\\documentclass[ \t]*\\(?:\\[[^]]*\\]\\)?[ \t]*{beamer}" nil t)
                             t)))))))
    (cdr holtzman--deck)))

(defconst holtzman--icons
  '((undo "M8 5 L4 9 L8 13" "M4 9 H12 C15 9 17 11 17 14 C17 16 15 17 13 17")
    (redo "M12 5 L16 9 L12 13" "M16 9 H8 C5 9 3 11 3 14 C3 16 5 17 7 17")
    (text "M5 5 H15" "M10 5 V16" "M8 16 H12")
    (picture "M3 4 H17 V16 H3 Z" "M4 15 L8 10 L11 13 L13 11 L16 15" "M12.5 7 h1.5 v1.5 h-1.5 Z")
    (duplicate "M7 7 H17 V17 H7 Z" "M4 14 V4 H14")
    (delete "M4 6 H16" "M8 6 V4 H12 V6" "M6 6 L7 17 H13 L14 6" "M9 9 V14" "M11 9 V14")
    (front "M3 3 H11 V11 H3 Z" (fill "M8 8 H17 V17 H8 Z"))
    (back (fill "M3 3 H11 V11 H3 Z") "M8 8 H17 V17 H8 Z")
    (slides "M3 3 H17 V7 H3 Z" "M3 9 H17 V13 H3 Z" "M3 15 H17 V17")
    (shape "M3 9 H11 V17 H3 Z" "M9.5 8 A4.5 4.5 0 1 1 18.5 8 A4.5 4.5 0 1 1 9.5 8 Z")
    (line "M4 16 L16 4")
    (bold "M6 4 H11 C14 4 14 9.5 11 9.5 H6 Z" "M6 9.5 H12 C15.5 9.5 15.5 16 12 16 H6 Z")
    (italic "M9 4 H15" "M5 16 H11" "M12 4 L8 16")
    (align-left "M3 5 H17" "M3 9 H12" "M3 13 H17" "M3 17 H10")
    (align-center "M3 5 H17" "M6 9 H14" "M3 13 H17" "M7 17 H13")
    (align-right "M3 5 H17" "M8 9 H17" "M3 13 H17" "M10 17 H17")
    (rotate-left "M5 8 A6 6 0 1 1 6 14" "M2 5 L5 8 L8 5")
    (rotate-right "M15 8 A6 6 0 1 0 14 14" "M18 5 L15 8 L12 5")
    (weight (fill "M3 4 H17 V5 H3 Z") (fill "M3 8 H17 V10 H3 Z") (fill "M3 13 H17 V16 H3 Z"))
    (dash "M3 5 H17" "M3 10 H6 M9 10 H12 M15 10 H17" "M3 15 H4 M7 15 H8 M11 15 H12 M15 15 H16")
    (new-slide "M3 5 H17 V15 H3 Z" "M10 7.5 V12.5" "M7.5 10 H12.5")
    (bullets (fill "M3 4 H5 V6 H3 Z") (fill "M3 9 H5 V11 H3 Z") (fill "M3 14 H5 V16 H3 Z")
             "M8 5 H17" "M8 10 H17" "M8 15 H17")
    (numbers "M3 3.5 L4.5 3 V7" "M3 9.5 C3 8.2 6 8.2 5.5 10 L3 12.5 H6" "M3 14 H5.5 L4 15.5 C6.5 15.5 6 18.5 3 17.5"
             "M8 5 H17" "M8 10 H17" "M8 15 H17")
    (underline "M6 4 V9 C6 14 14 14 14 9 V4" "M5 17 H15")
    (size "M2 16 L6.5 4 L11 16" "M3.8 12 H9.2" "M12 16 L15 9 L18 16" "M12.9 14 H17.1")
    (arrange "M4 3 V17" "M7 5 H16 V9 H7 Z" "M7 11 H13 V15 H7 Z")
    (power "M10 3 V10" "M6 5.5 A6.5 6.5 0 1 0 14 5.5"))
  "The toolbar's icons, on a 20 x 20 grid: (NAME PATH …).
A path is a string of SVG path data, stroked; (fill PATH) is filled too,
and drawn over what comes before it.")

(defun holtzman--icon (name color)
  "The toolbar icon NAME drawn in COLOR, as an image."
  (let* ((size (max 16 (round (* 1.1 (frame-char-height)))))
         (svg (svg-create size size :viewBox "0 0 20 20" :stroke color :stroke-width 1.5
                          :fill "none" :stroke-linecap "round" :stroke-linejoin "round")))
    (dolist (path (cdr (assq name holtzman--icons)))
      (if (consp path)
          (svg-node svg 'path :d (cadr path) :fill color)
        (svg-node svg 'path :d path)))
    (svg-image svg :ascent 'center :scale 1.0)))

(defvar holtzman--toolbar-cache nil
  "The toolbar last made, and what it was made from: (KEY . STRING).")

(defvar holtzman--toolbar-map (make-sparse-keymap)
  "The keys of a toolbar button, in the tab line or the header line.")

;; given at each load, as `holtzman--define-keys' gives the page's: a
;; package loaded again brings its new keys to the map a running Emacs has,
;; which the bars' buttons hold
(define-key holtzman--toolbar-map [header-line down-mouse-1] #'ignore)
(define-key holtzman--toolbar-map [header-line mouse-1] #'holtzman-toolbar-click)
(define-key holtzman--toolbar-map [tab-line down-mouse-1] #'ignore)
(define-key holtzman--toolbar-map [tab-line mouse-1] #'holtzman-toolbar-click)

(defvar holtzman--compact nil
  "Non-nil while a bar is made narrow: its buttons' icons without their words.")

(defun holtzman--separator ()
  "A bar's separator: a thin line, a few pixels apart in a narrow bar."
  (if holtzman--compact
      (propertize "│" 'face 'shadow)
    (propertize " │" 'face 'shadow)))

(defun holtzman--fit (make)
  "The bar MAKE makes, made again narrow if it is wider than the page's window."
  (let ((bar (funcall make))
        (win (holtzman--window)))
    (if (and win (display-graphic-p (window-frame win))
             (> (string-pixel-width bar) (window-pixel-width win)))
        (let ((holtzman--compact t))
          (funcall make))
      bar)))

(defun holtzman--button (icon label help action &optional off active)
  "A toolbar button: ICON (a name in `holtzman--icons', or nil) and LABEL.
ICON may also be an image.  HELP is its tooltip; ACTION the command a
click runs (with the click as its event when it takes one); OFF greys it
out and makes it do nothing; ACTIVE shows it pressed.  In a narrow bar
\(`holtzman--compact') a button with an icon keeps only its ▾."
  (let* ((label (if (and holtzman--compact icon label)
                    (and (string-suffix-p "▾" label) "▾")
                  label))
         (color (face-attribute (if off 'shadow 'default) :foreground nil t))
         (color (if (and (stringp color) (not (string-prefix-p "unspecified" color))) color "gray50"))
         ;; a narrow bar's buttons are a few pixels apart
         (pad (if holtzman--compact (propertize " " 'display '(space :width (3))) " "))
         (text (concat pad
                       (cond ((null icon) "")
                             ((symbolp icon) (propertize " " 'display (holtzman--icon icon color)))
                             (t (propertize " " 'display icon)))
                       (if (and icon label (not holtzman--compact)) " " "")
                       (or label "")
                       pad)))
    (if off
        (propertize text 'face 'shadow 'help-echo help)
      (propertize text
                  'face (and active 'holtzman-button-on)
                  ;; a list of its own: Emacs lights up all the text around the
                  ;; mouse whose mouse-face is the same object, the next buttons too
                  'mouse-face (list 'highlight)
                  'help-echo help
                  'pointer 'hand
                  'holtzman-action action
                  'local-map holtzman--toolbar-map))))

(defun holtzman-toolbar-click (event)
  "Run the action of the toolbar button clicked in EVENT."
  (interactive "e")
  (let* ((posn (event-start event))
         (string (posn-string posn))
         (action (and string (get-text-property (cdr string) 'holtzman-action
                                                (car string)))))
    (when action
      (if (and (commandp action)
               (let ((spec (cadr (interactive-form action))))
                 (and (stringp spec) (string-prefix-p "e" spec))))
          (funcall action event)
        (call-interactively action)))))

(defun holtzman--toolbar ()
  "The slide toolbar, for the page window's header line, on a Beamer deck."
  (when (and (holtzman--deck-p) holtzman--png
             (not (holtzman--tty-p (holtzman--window))))
    (let ((key (list (null holtzman--selected)
                     (face-attribute 'default :foreground nil t)
                     (frame-char-height)
                     (window-pixel-width (holtzman--window)))))
      (if (equal key (car holtzman--toolbar-cache))
          (cdr holtzman--toolbar-cache)
        (let* ((off (null holtzman--selected))
               (bar (holtzman--fit
                     (lambda ()
                       (concat
                     (holtzman--button 'undo nil "Undo" #'holtzman-undo)
                     (holtzman--button 'redo nil "Redo" #'holtzman-redo)
                     (holtzman--separator)
                     (holtzman--button 'text "Text" "Add a text box where you last clicked"
                                             #'holtzman-add-text)
                     (holtzman--button 'picture "Picture ▾" "Insert a picture"
                                             #'holtzman-picture-menu)
                     (holtzman--button 'shape "Shape ▾" "Insert a shape"
                                             #'holtzman-shape-menu)
                     (holtzman--button 'line "Line ▾" "Insert a line or an arrow"
                                             #'holtzman-line-menu)
                     (holtzman--separator)
                     (holtzman--button 'duplicate nil "Duplicate the object selected"
                                             #'holtzman-duplicate-object off)
                     (holtzman--button 'delete nil "Delete the object selected"
                                             #'holtzman-delete-object off)
                     (holtzman--button 'front nil "Bring to front"
                                             #'holtzman-bring-to-front off)
                     (holtzman--button 'back nil "Send to back"
                                             #'holtzman-send-to-back off)
                     (holtzman--separator)
                     (holtzman--button 'slides "Slides" "Show or hide the slide strip"
                                             #'holtzman-slides)
                     (holtzman--button 'new-slide "▾" "Add, duplicate or delete a slide"
                                             #'holtzman-slide-menu)
                     ;; an icon alone: with words the bar no longer fits half a screen
                     (holtzman--button 'power nil
                                             "Turn the slide tools off: the deck shown as any document"
                                             #'holtzman-toggle-slide-tools))))))
          (setq holtzman--toolbar-cache (cons key bar))
          bar)))))

(defun holtzman--tools-off-bar ()
  "The page window's tab line while the slide tools are off: one button."
  (concat (holtzman--button 'power "Slide tools" "Turn the slide tools on again"
                                  #'holtzman-toggle-slide-tools)
          (propertize "  off: the deck is shown as any document" 'face 'shadow)))

(defun holtzman-toggle-slide-tools ()
  "Turn the slide tools of a Beamer deck's page off, or on again.
Off, the deck is shown as any document: no toolbar, no format bar, no
slide strip, no objects to select, a click jumps to the source.  The
deck's source is not changed.  `holtzman-slide-tools' holds the
choice, for this Emacs; customize it to keep it."
  (interactive)
  (setq holtzman-slide-tools (not holtzman-slide-tools))
  (unless holtzman-slide-tools
    (holtzman-text-done)
    (let ((strip (holtzman--strip-window)))
      (when strip
        (delete-window strip)
        (holtzman--thumbs-stop)))
    (holtzman--select nil)
    (setq holtzman--anchor nil
          holtzman--palette nil
          holtzman--cropping nil))
  (setq holtzman--toolbar-cache nil
        holtzman--format-cache nil)
  (holtzman--header-update)
  (holtzman--draw-page)
  (message "Slide tools %s" (if holtzman-slide-tools "on" "off")))

(defvar holtzman-layouts)
(defvar holtzman-slides-buffer-name)
(defvar holtzman--strip-frames)

(defun holtzman--layout-items (command)
  "Menu items running COMMAND with each of `holtzman-layouts'."
  (mapcar (lambda (layout)
            (vector (car layout)
                    (lambda () (interactive) (funcall command (car layout)))
                    t))
          holtzman-layouts))

(defun holtzman--picture-items ()
  "The menu items that put a picture on the slide."
  '(["From your computer…" holtzman-insert-image t]
    ["Recent pictures…" holtzman-pictures t]
    ["Paste from the clipboard" holtzman-paste-image t]))

(defun holtzman--slide-items ()
  "The menu items about the slide on display."
  `(("New slide after this one" ,@(holtzman--layout-items #'holtzman-new-slide))
    ["Duplicate this slide" holtzman-duplicate-slide t]
    ["Delete this slide" holtzman-delete-slide t]
    ["Show or hide the slide strip" holtzman-slides t]
    "---"
    ,@(holtzman--deck-items)))

(defun holtzman--object-items ()
  "The menu items about the object selected."
  (let ((on holtzman--selected))
    `(["Cut" holtzman-cut-object ,on]
      ["Copy" holtzman-copy-object ,on]
      ["Paste" holtzman-paste t]
      ["Duplicate" holtzman-duplicate-object ,on]
      ["Delete" holtzman-delete-object ,on]
      "---"
      ("Order"
       ["Bring to front" holtzman-bring-to-front ,on]
       ["Bring forward" holtzman-raise-object ,on]
       ["Send backward" holtzman-lower-object ,on]
       ["Send to back" holtzman-send-to-back ,on])
      ("Size"
       ["Larger" holtzman-larger ,on]
       ["Smaller" holtzman-smaller ,on])
      ("Arrange" ,@(holtzman--arrange-items))
      ("Rotate"
       ["A quarter to the left" holtzman-rotate-left ,on]
       ["A quarter to the right" holtzman-rotate-right ,on]
       ["Upright" (lambda () (interactive) (holtzman-rotate-by
                                            (- (holtzman--angle
                                                (holtzman--selected-statement)))))
        ,on])
      "---"
      ["Edit text" holtzman-edit-text ,on]
      ["Crop" holtzman-crop ,on]
      ["Show all of the picture" holtzman-uncrop ,on]
      ["Replace the picture…" holtzman-replace-picture ,on]
      ["Edit in the source" holtzman-edit-object ,on])))

(defun holtzman-picture-menu (event)
  "The toolbar's picture menu, at the click EVENT."
  (interactive "e")
  (popup-menu (easy-menu-create-menu "Picture" (holtzman--picture-items)) event))

(defun holtzman-slide-menu (event)
  "The toolbar's slide menu, at the click EVENT."
  (interactive "e")
  (popup-menu (easy-menu-create-menu "Slide" (holtzman--slide-items)) event))

(defun holtzman-context-menu (event)
  "The menu of what can be done where the slide was right-clicked, EVENT.
On an object, it is selected and the menu is about it; elsewhere, the
spot is where a new object goes, and the menu inserts one."
  (interactive "e")
  (if (and (not holtzman-slide-tools) (holtzman--beamer-p))
      (popup-menu (easy-menu-create-menu
                   "Slide" '(["Turn the slide tools on" holtzman-toggle-slide-tools t]))
                  event)
    (holtzman--context-menu event)))

(defun holtzman--context-menu (event)
  "The menu of what can be done where the slide was right-clicked, EVENT."
  (let* ((at (holtzman--event-units event))
         (hit (and at (holtzman--hit (car at) (cdr at)))))
    (select-window (posn-window (event-start event)))
    (cond
     ((and hit (memq (car hit) (holtzman--selection))))
     (hit (holtzman--select (holtzman--group-of (car hit))))
     (t (holtzman--select nil)
        (setq holtzman--anchor (or at holtzman--anchor))))
    (holtzman--draw-page)
    (popup-menu
     (easy-menu-create-menu
      "Slide"
      (if hit
          (holtzman--object-items)
        `(["Paste" holtzman-paste t]
          ["Select all" holtzman-select-all t]
          ["Make the slide's text a box" holtzman-flow-to-box t]
          ["Make this picture a box" holtzman-picture-to-box
           ,(and at (holtzman--picture-hit (holtzman--flow-pictures) (car at) (cdr at)) t)]
          ["Text box" holtzman-add-text t]
          ("Picture" ,@(holtzman--picture-items))
          ("Shape" ,@(holtzman--shape-items))
          ("Line" ,@(holtzman--line-items))
          ("Table" ,@(holtzman--table-items))
          "---"
          ,@(holtzman--slide-items))))
     event)))

;;; A picture panel, as Google Slides' "Insert image": the pictures of the
;;; document's folder and of the user's picture folders, newest first, as
;;; small previews made once by ImageMagick (pdftoppm for a PDF) and kept
;;; in the cache; a click puts one on the slide.

(defcustom holtzman-picture-folders
  '("~/Pictures" "~/Pictures/Screenshots" "~/Downloads" "~/Desktop")
  "Folders whose pictures the picture panel offers, after the document's own."
  :type '(repeat directory)
  :group 'tex)

(defconst holtzman-pictures-buffer-name "*Slide pictures*"
  "The buffer of the picture panel.")

(defconst holtzman--pictures-max 40
  "How many pictures the panel offers at most.")

(defun holtzman--recent-pictures ()
  "The pictures to offer, newest first: the document's, then the user's."
  (let* ((dir (file-name-directory holtzman--root))
         (folders (delete-dups (mapcar #'expand-file-name
                                       (append (list dir (expand-file-name "figures" dir))
                                               holtzman-picture-folders))))
         (case-fold-search t)
         files)
    (dolist (folder folders)
      (when (file-directory-p folder)
        (dolist (file (directory-files folder t holtzman--image-regexp t))
          (when (file-regular-p file)
            (push (cons file (file-attribute-modification-time (file-attributes file))) files)))))
    (mapcar #'car
            (seq-take (sort (delete-dups files) (lambda (a b) (time-less-p (cdr b) (cdr a))))
                      holtzman--pictures-max))))

(defun holtzman--thumbnail (file &optional size)
  "A small PNG preview of the picture FILE, made once: its path, or nil.
It is 200 x 130 pixels at most, or SIZE a side, never larger than FILE."
  (let* ((dir (expand-file-name "holtzman/previews"
                                (or (getenv "XDG_CACHE_HOME") "~/.cache")))
         (thumb (expand-file-name
                 (concat (md5 (format "%s %s%s" file (file-attribute-modification-time
                                                      (file-attributes file))
                                      (if size (format " %d" size) "")))
                         ".png")
                 dir)))
    (unless (file-exists-p thumb)
      (make-directory dir t)
      (if (string-match-p "\\.pdf\\'" (downcase file))
          (call-process "pdftoppm" nil nil nil "-png" "-singlefile" "-f" "1" "-l" "1"
                        "-scale-to" (number-to-string (or size 200))
                        file (file-name-sans-extension thumb))
        (call-process "magick" nil nil nil (concat file "[0]") "-thumbnail"
                      (if size (format "%dx%d>" size size) "200x130") thumb)))
    (and (file-exists-p thumb) thumb)))

(defvar holtzman-pictures-mode-map (make-sparse-keymap)
  "Keys of the picture panel.")

(define-key holtzman-pictures-mode-map [mouse-1] #'holtzman-pictures-click)
(define-key holtzman-pictures-mode-map (kbd "RET") #'holtzman-pictures-click)
(define-key holtzman-pictures-mode-map (kbd "q") #'holtzman-pictures-close)

(define-derived-mode holtzman-pictures-mode special-mode "Pictures"
  "Pictures to put on the slide: a click puts one there.
\\{holtzman-pictures-mode-map}"
  (setq-local cursor-type nil)
  (setq-local display-line-numbers nil))

(defvar holtzman--pictures-timer nil
  "The timer adding the panel's next preview.")

(defun holtzman-pictures ()
  "Show the pictures to put on the slide, newest first: a click puts one there.
They are the document's folder's, its figures/'s, and those of
`holtzman-picture-folders'."
  (interactive)
  (unless holtzman--root
    (user-error "No Holtzman open"))
  (let ((buf (get-buffer-create holtzman-pictures-buffer-name))
        (files (holtzman--recent-pictures)))
    (with-current-buffer buf
      (holtzman-pictures-mode)
      (let ((inhibit-read-only t))
        (erase-buffer)
        (insert (propertize "Click a picture to put it on the slide" 'face 'bold) "   ")
        (insert-text-button "From your computer…"
                            'action (lambda (_) (call-interactively #'holtzman-insert-image)))
        (insert "   ")
        (insert-text-button "Close" 'action (lambda (_) (holtzman-pictures-close)))
        (insert "\n\n")
        (unless files
          (insert "No pictures in the document's folder or in "
                  (string-join holtzman-picture-folders ", ") "\n"))))
    (display-buffer-in-side-window buf '((side . bottom) (slot . 0) (window-height . 0.3)))
    (when (timerp holtzman--pictures-timer)
      (cancel-timer holtzman--pictures-timer))
    ;; the previews come one at a time, the first ones made at once
    (cl-labels ((next (files)
                  (when (and files (buffer-live-p buf))
                    (let ((thumb (holtzman--thumbnail (car files))))
                      (when thumb
                        (with-current-buffer buf
                          (let ((inhibit-read-only t))
                            (save-excursion
                              (goto-char (point-max))
                              (insert (propertize
                                       " " 'display (create-image thumb 'png nil :max-height 110
                                                                  :margin 4)
                                       'holtzman-picture (car files)
                                       'mouse-face 'highlight
                                       'pointer 'hand
                                       'help-echo (abbreviate-file-name (car files)))))))))
                    (setq holtzman--pictures-timer
                          (run-with-timer 0.01 nil #'next (cdr files))))))
      (next files))))

(defun holtzman-pictures-close ()
  "Close the picture panel."
  (interactive)
  (let ((buf (get-buffer holtzman-pictures-buffer-name)))
    (when buf
      (let ((win (get-buffer-window buf t)))
        (when win (delete-window win)))
      (kill-buffer buf))))

(defun holtzman-pictures-click (&optional event)
  "Put the picture clicked in EVENT, or at point, on the slide."
  (interactive (list last-nonmenu-event))
  (let* ((mouse (mouse-event-p event))
         (pos (if mouse (posn-point (event-start event)) (point)))
         (file (and pos (get-text-property pos 'holtzman-picture
                                           (if mouse (window-buffer (posn-window (event-start event)))
                                             (current-buffer))))))
    (when file
      (holtzman-pictures-close)
      (let ((page (holtzman--window)))
        (when page (select-window page)))
      (holtzman--insert-image file))))

;;; The slide on display, from the toolbar and the menus: what the strip
;;; does to the slide at its point, done to this one.

(defun holtzman--on-slide (command &rest args)
  "Run the strip's COMMAND with ARGS on the slide on display.
The strip opens if it is closed, to show what changes."
  (unless (holtzman--strip-window)
    (holtzman-slides))
  (let* ((start (holtzman--frame-marker))
         (i (and start (seq-position holtzman--strip-frames start
                                     (lambda (f m) (and (eq (nth 0 f) (marker-buffer m))
                                                        (= (nth 1 f) m)))))))
    (unless i
      (user-error "This slide has no \\begin{frame} of its own in the deck (a macro makes it?)"))
    (with-current-buffer holtzman-slides-buffer-name
      (holtzman--strip-goto i)
      (apply command args))))

(defun holtzman-new-slide (layout)
  "Add a slide from LAYOUT after the one on display."
  (interactive (list (completing-read "Layout: " holtzman-layouts nil t nil nil
                                      (caar holtzman-layouts))))
  (holtzman--on-slide #'holtzman-slides-new layout))

(defun holtzman-duplicate-slide ()
  "Put a copy of the slide on display after it."
  (interactive)
  (holtzman--on-slide #'holtzman-slides-duplicate))

(defun holtzman-delete-slide ()
  "Delete the slide on display, onto the kill ring."
  (interactive)
  (holtzman--on-slide #'holtzman-slides-delete))

;;; The objects' look, written as TikZ keys in the node's [ ]: its fill,
;;; its border (draw), the border's weight and dashes, the text's colour,
;;; size, bold, italic and alignment, its opacity and angle; a line's
;;; colour, weight, dashes and arrow heads in its `tv line={…}'.  The
;;; format bar over the page, the header line under the toolbar, shows
;;; them for the object selected and changes them; a colour is picked from
;;; a palette that takes the bar's place, as xcolor expressions (red!40).

(defun holtzman--options-region (statement)
  "Where STATEMENT's node options are: (BEG . END) inside its [ ], or nil."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (when (re-search-forward "\\\\node[ \t\n]*\\[" end t)
          (let ((close (holtzman--group-end (1- (point)) ?\[ ?\])))
            (and close (<= close end) (cons (point) (1- close)))))))))

(defun holtzman--split-options (text)
  "TEXT, a TikZ option list, as its items: trimmed strings, empty ones left out."
  (let ((depth 0) (start 0) items)
    (dotimes (i (length text))
      (let ((c (aref text i)))
        (cond ((memq c '(?\{ ?\[)) (setq depth (1+ depth)))
              ((memq c '(?\} ?\])) (setq depth (1- depth)))
              ((and (eq c ?,) (= depth 0))
               (push (string-trim (substring text start i)) items)
               (setq start (1+ i))))))
    (push (string-trim (substring text start)) items)
    (seq-remove #'string-empty-p (nreverse items))))

(defun holtzman--item-key (item)
  "The key of the option ITEM: what comes before its =, or all of it."
  (string-trim (if (string-match "=" item) (substring item 0 (match-beginning 0)) item)))

(defun holtzman--item-value (item)
  "The value of the option ITEM, after its =, or t for a key alone."
  (if (string-match "=" item) (string-trim (substring item (match-end 0))) t))

(defun holtzman--unbrace (value)
  "VALUE without the braces around all of it, if it has them."
  (if (and (> (length value) 1) (eq (aref value 0) ?\{)
           (let ((depth 0) (i 0) (whole t))
             (while (and whole (< i (length value)))
               (pcase (aref value i)
                 (?\{ (setq depth (1+ depth)))
                 (?\} (setq depth (1- depth))
                      (when (and (= depth 0) (< i (1- (length value))))
                        (setq whole nil))))
               (setq i (1+ i)))
             whole))
      (substring value 1 -1)
    value))

(defun holtzman--items (statement &optional line)
  "STATEMENT's node options as items; with LINE, its tv line's."
  (let* ((region (holtzman--options-region statement))
         (items (and region
                     (with-current-buffer (car statement)
                       (holtzman--split-options
                        (buffer-substring-no-properties (car region) (cdr region)))))))
    (if line
        (let ((item (seq-find (lambda (i) (equal (holtzman--item-key i) "tv line")) items)))
          (and item (stringp (holtzman--item-value item))
               (holtzman--split-options
                (holtzman--unbrace (holtzman--item-value item)))))
      items)))

(defun holtzman--option (statement key &optional line)
  "The value STATEMENT gives KEY: a string, t for the key alone, or nil.
With LINE, among the options of its tv line."
  (let ((item (seq-find (lambda (i) (equal (holtzman--item-key i) key))
                        (holtzman--items statement line))))
    (and item (holtzman--item-value item))))

(defun holtzman--edit-items (statement fn &optional line)
  "Rewrite STATEMENT's node options as FN makes them from the items it has.
With LINE, the options of its tv line."
  (let ((region (holtzman--options-region statement)))
    (when region
      (with-current-buffer (car statement)
        (let* ((old (buffer-substring-no-properties (car region) (cdr region)))
               (items (holtzman--split-options old))
               (new (if line
                        (mapcar (lambda (i)
                                  (if (not (equal (holtzman--item-key i) "tv line"))
                                      i
                                    (let ((v (holtzman--item-value i)))
                                      (format "tv line={%s}"
                                              (string-join
                                               (funcall fn (holtzman--split-options
                                                            (if (stringp v) (holtzman--unbrace v) "")))
                                               ",")))))
                                items)
                      (funcall fn items)))
               (text (string-join new ",")))
          (unless (equal text old)
            (save-excursion
              (goto-char (car region))
              (delete-region (car region) (cdr region))
              (insert text))))))))

(defun holtzman--put-option (statement key value &optional line)
  "Give KEY the VALUE in STATEMENT's options; with LINE, its tv line's.
VALUE is a string, t for the key alone, or nil to take the key away."
  (holtzman--edit-items
   statement
   (lambda (items)
     (let* ((item (cond ((null value) nil) ((eq value t) key) (t (format "%s=%s" key value))))
            (found nil)
            (new (delq nil (mapcar (lambda (i)
                                     (if (equal (holtzman--item-key i) key)
                                         (unless found (setq found t) item)
                                       i))
                                   items))))
       (if (or found (null item)) new (append new (list item)))))
   line))

(defun holtzman--angle (statement)
  "STATEMENT's angle, in degrees counter-clockwise, or 0."
  (let ((v (holtzman--option statement "rotate")))
    (or (and (stringp v) (string-match-p "\\`-?[0-9.]+\\'" v) (string-to-number v)) 0)))

(defconst holtzman--dashes
  '("solid" "dashed" "dotted" "densely dashed" "densely dotted" "loosely dashed"
    "loosely dotted" "dash dot")
  "TikZ's dash keys: one at most in an object's options.")

(defun holtzman--arrow-item-p (item)
  "Non-nil if the option ITEM gives a line's arrow heads, as -{Stealth}."
  (string-match-p "\\`\\(?:{[^}]*}\\|[<>|]*\\)-\\(?:{[^}]*}\\|[<>|]*\\)\\'" item))

(defun holtzman--font (statement)
  "STATEMENT's text style: (SIZE BOLD ITALIC FAMILY), SIZE in points or nil.
FAMILY is \"rm\", \"sf\" or \"tt\", or nil for the slide's."
  (let ((v (holtzman--option statement "font")))
    (if (stringp v)
        (list (and (string-match "\\\\fontsize{\\([0-9.]+\\)}" v)
                   (string-to-number (match-string 1 v)))
              (and (string-match-p "\\\\bfseries" v) t)
              (and (string-match-p "\\\\itshape" v) t)
              (and (string-match "\\\\\\(rm\\|sf\\|tt\\)family" v) (match-string 1 v)))
      (list nil nil nil nil))))

(defun holtzman--set-font (statement size bold italic &optional family)
  "Give STATEMENT's text the SIZE in points (nil: the slide's), BOLD and ITALIC.
FAMILY is \"rm\", \"sf\" or \"tt\"; nil: the slide's."
  (let ((v (concat (if family (format "\\%sfamily" family) "")
                   (if size
                       (format "\\fontsize{%s}{%s}\\selectfont" (holtzman--number size)
                               (holtzman--number (* 1.2 size)))
                     "")
                   (if bold "\\bfseries" "")
                   (if italic "\\itshape" ""))))
    (holtzman--put-option statement "font" (and (not (string-empty-p v)) (concat "{" v "}")))))

(defun holtzman--format (fn)
  "Call FN with each object selected's node and kind, then draw the page again."
  (dolist (statement (holtzman--selected-statements))
    (funcall fn statement (holtzman--kind statement)))
  (setq holtzman--format-cache nil)
  (holtzman--draw-page))

(defun holtzman-set-color (target color)
  "Give the object selected's TARGET the COLOR, an xcolor expression; nil: none.
TARGET is `fill', `border', `text', or `line' for a line's colour."
  (holtzman--format
   (lambda (statement _kind)
     (pcase target
       ('fill (holtzman--put-option statement "fill" color))
       ('text (holtzman--put-option statement "text" color))
       ('line (holtzman--put-option statement "color" (or color "black") t))
       ('border
        (holtzman--put-option statement "draw" color)
        (if color
            (unless (holtzman--option statement "line width")
              (holtzman--put-option statement "line width" "1pt"))
          (holtzman--put-option statement "line width" nil)))))))

(defun holtzman-set-weight (points)
  "Make the object selected's border, or its line, POINTS thick; 0: no border."
  (holtzman--format
   (lambda (statement kind)
     (cond
      ((eq kind 'line)
       (holtzman--put-option statement "line width"
                                   (format "%spt" (holtzman--number (max 0.5 points))) t))
      ((zerop points)
       (holtzman--put-option statement "draw" nil)
       (holtzman--put-option statement "line width" nil))
      (t
       (holtzman--put-option statement "line width"
                                   (format "%spt" (holtzman--number points)))
       (unless (holtzman--option statement "draw")
         (holtzman--put-option statement "draw" "black")))))))

(defun holtzman-set-dash (style)
  "Draw the object selected's border, or its line, in STYLE.
STYLE is one of `holtzman--dashes': solid, dashed, dotted…"
  (holtzman--format
   (lambda (statement kind)
     (holtzman--edit-items
      statement
      (lambda (items)
        (append (seq-remove (lambda (i) (member i holtzman--dashes)) items)
                (unless (equal style "solid") (list style))))
      (eq kind 'line))
     (unless (or (eq kind 'line) (holtzman--option statement "draw"))
       (holtzman--put-option statement "draw" "black")))))

(defun holtzman-set-arrows (spec)
  "Give the line selected the arrow heads SPEC, as -{Stealth}; - for none."
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--edit-items
      statement
      (lambda (items) (cons spec (seq-remove #'holtzman--arrow-item-p items)))
      t))))

(defun holtzman-set-size (points)
  "Make the text of the object selected POINTS large; nil: the slide's size."
  (holtzman--format
   (lambda (statement _kind)
     (pcase-let ((`(,_ ,bold ,italic ,family) (holtzman--font statement)))
       (holtzman--set-font statement points bold italic family)))))

(defun holtzman-toggle-bold ()
  "Make the text of the object selected bold, or bold no more."
  (interactive)
  (holtzman--format
   (lambda (statement _kind)
     (pcase-let ((`(,size ,bold ,italic ,family) (holtzman--font statement)))
       (holtzman--set-font statement size (not bold) italic family)))))

(defun holtzman-toggle-italic ()
  "Make the text of the object selected italic, or italic no more."
  (interactive)
  (holtzman--format
   (lambda (statement _kind)
     (pcase-let ((`(,size ,bold ,italic ,family) (holtzman--font statement)))
       (holtzman--set-font statement size bold (not italic) family)))))

(defun holtzman-set-family (family)
  "Set the text of the object selected in FAMILY: \"rm\", \"sf\" or \"tt\".
Nil: the slide's."
  (holtzman--format
   (lambda (statement _kind)
     (pcase-let ((`(,size ,bold ,italic) (holtzman--font statement)))
       (holtzman--set-font statement size bold italic family)))))

(defconst holtzman--text-wrappers '("uline" "sout" "reflectbox" "tvflipv")
  "The commands put round all of an object's text: underline, strike, flips.")

(defun holtzman--wrappers (statement)
  "The commands round all of STATEMENT's text: ((NAME BEG . END) …).
They come outermost first.  BEG is where \\NAME starts, END after its
closing brace; the text inside is the next one's, or the text itself."
  (pcase-let ((`(,buf . ,_) statement)
              (region (holtzman--text-region statement))
              (found nil))
    (when region
      (with-current-buffer buf
        (save-excursion
          (let ((beg (car region)) (end (cdr region)) (more t))
            (while more
              (goto-char beg)
              (skip-chars-forward " \t\n" end)
              (let ((at (point)) close)
                (if (and (looking-at (concat "\\\\\\(" (regexp-opt holtzman--text-wrappers)
                                             "\\)[ \t]*{"))
                         (setq close (holtzman--group-end (1- (match-end 0)) ?\{ ?\}))
                         (save-excursion (goto-char close)
                                         (skip-chars-forward " \t\n" end)
                                         (>= (point) end)))
                    (progn (push (cons (match-string-no-properties 1) (cons at close)) found)
                           (setq beg (match-end 0) end (1- close)))
                  (setq more nil))))))))
    (nreverse found)))

(defun holtzman--toggle-wrapper (statement name)
  "Put STATEMENT's text in \\NAME{…}, innermost, or take it out if it is."
  (let ((w (assoc name (holtzman--wrappers statement))))
    (with-current-buffer (car statement)
      (save-excursion
        (if w
            (pcase-let ((`(,_ ,beg . ,end) w))
              (goto-char beg)
              (re-search-forward "[ \t]*{")
              (let ((open-end (point)))
                (delete-region (1- end) end)
                (delete-region beg open-end)))
          (let* ((ws (holtzman--wrappers statement))
                 (region (holtzman--text-region statement))
                 (inner (car (last ws)))
                 (beg (if inner
                          (save-excursion (goto-char (cadr inner)) (re-search-forward "{") (point))
                        (car region)))
                 (end (if inner (1- (cddr inner)) (cdr region))))
            (goto-char end)
            (insert "}")
            (goto-char beg)
            (insert "\\" name "{")))))))

(defun holtzman--list-p (statement)
  "The list STATEMENT's text is, \"itemize\" or \"enumerate\", or nil."
  (let ((region (holtzman--text-region statement)))
    (and region
         (with-current-buffer (car statement)
           (let ((text (buffer-substring-no-properties (car region) (cdr region))))
             (and (string-match "\\\\begin{\\(itemize\\|enumerate\\)}" text)
                  (match-string 1 text)))))))

(defun holtzman--set-list (statement kind)
  "Make STATEMENT's text a list of KIND, \"itemize\" or \"enumerate\".
KIND nil makes it lines.  Each line, ended by \\\\, is an item; the
items become lines again."
  (let* ((region (holtzman--text-region statement))
         (ws (holtzman--wrappers statement))
         (inner (car (last ws))))
    (when (and kind (seq-some (lambda (w) (member (car w) '("uline" "sout"))) ws))
      (user-error "An underlined or struck-through text cannot be a list: take that away first"))
    (when region
      (with-current-buffer (car statement)
        (let* ((beg (if inner
                        (save-excursion (goto-char (cadr inner)) (re-search-forward "{") (point))
                      (car region)))
               (end (if inner (1- (cddr inner)) (cdr region)))
               (text (string-trim (buffer-substring-no-properties beg end)))
               (lines (if (string-match "\\`\\\\begin{\\(?:itemize\\|enumerate\\)}\\(\\(?:.\\|\n\\)*\\)\\\\end{\\(?:itemize\\|enumerate\\)}\\'" text)
                          (mapcar #'string-trim
                                  (cdr (split-string (match-string 1 text) "\\\\item\\>")))
                        (mapcar #'string-trim (split-string text "\\\\\\\\[ \t]*\n?"))))
               (lines (seq-remove #'string-empty-p lines))
               (new (if kind
                        (concat "\\begin{" kind "}\n"
                                (mapconcat (lambda (l) (concat "\\item " l "\n")) (or lines '("")) "")
                                "\\end{" kind "}")
                      (string-join lines "\\\\\n"))))
          (save-excursion
            (goto-char beg)
            (delete-region beg end)
            (insert new)))))))

(defun holtzman-set-list (kind)
  "Make the text of the object selected a list of KIND.
KIND is \"itemize\" or \"enumerate\"; nil makes its items lines again."
  (holtzman--format
   (lambda (statement kind-of)
     (when (memq kind-of '(text shape))
       (holtzman--set-list statement kind)))))

(defun holtzman-toggle-underline ()
  "Underline the text of the object selected, or take the line away."
  (interactive)
  (holtzman--format
   (lambda (statement kind)
     (when (memq kind '(text shape))
       (when (holtzman--list-p statement)
         (user-error "A list cannot be underlined: make it lines first"))
       (holtzman--toggle-wrapper statement "uline")))))

(defun holtzman-toggle-strike ()
  "Strike the text of the object selected through, or take that away."
  (interactive)
  (holtzman--format
   (lambda (statement kind)
     (when (memq kind '(text shape))
       (when (holtzman--list-p statement)
         (user-error "A list cannot be struck through: make it lines first"))
       (holtzman--toggle-wrapper statement "sout")))))

(defun holtzman-set-spacing (spacing)
  "Space the lines of the object selected's text SPACING times; 1: as usual."
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--put-option statement "tv spacing"
                                 (and (/= spacing 1) (holtzman--number spacing))))))

(defun holtzman-clear-formatting ()
  "Take away the object selected's text style.
Its size, bold, italic, font, colour, underline, strikethrough and
spacing go back to the slide's."
  (interactive)
  (holtzman--format
   (lambda (statement kind)
     (when (memq kind '(text shape))
       (dolist (key '("font" "text" "tv spacing"))
         (holtzman--put-option statement key nil))
       (dolist (name '("uline" "sout"))
         (when (assoc name (holtzman--wrappers statement))
           (holtzman--toggle-wrapper statement name)))))))

(defun holtzman-flip (across)
  "Flip the object selected ACROSS: `horizontally' or `vertically'.
A picture is mirrored; a line's ends change places across; an arrow
points the other way, a triangle down or up; other shapes look the same."
  (holtzman--format
   (lambda (statement kind)
     (pcase kind
       ('picture (holtzman--toggle-wrapper
                  statement (if (eq across 'horizontally) "reflectbox" "tvflipv")))
       ('line (let* ((a (holtzman--angle statement))
                     (b (mod (if (eq across 'horizontally) (- 180 a) (- a)) 360)))
                (when (> b 180) (setq b (- b 360)))
                (holtzman--put-option statement "rotate" (and (/= b 0) (holtzman--number b)))))
       ('shape
        (pcase (holtzman--option statement "tv shape")
          ("arrow" (when (eq across 'horizontally)
                     (holtzman--put-option
                      statement "signal to"
                      (and (not (equal (holtzman--option statement "signal to") "west")) "west"))))
          ("triangle" (when (eq across 'vertically)
                        (holtzman--put-option
                         statement "shape border rotate"
                         (and (not (equal (holtzman--option statement "shape border rotate") "270"))
                              "270"))))))))))

(defun holtzman-toggle-shadow ()
  "Give the object selected a drop shadow, or take it away."
  (interactive)
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--put-option statement "drop shadow"
                                 (and (not (holtzman--option statement "drop shadow"))
                                      "{opacity=0.35}")))))

(defun holtzman-lists-menu (event)
  "The format bar's lists menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Lists"
                          '(("Bulleted list" . "itemize") ("Numbered list" . "enumerate")
                            ("No list" . none))
                          (lambda (v) (holtzman-set-list (and (stringp v) v)))))

(defun holtzman-text-style-menu (event)
  "The format bar's text style menu, at the click EVENT: font, lines, spacing."
  (interactive "e")
  (let* ((statement (holtzman--selected-statement))
         (family (nth 3 (holtzman--font statement)))
         (ws (mapcar #'car (holtzman--wrappers statement)))
         (spacing (holtzman--option statement "tv spacing")))
    (popup-menu
     (easy-menu-create-menu
      "Text style"
      `(("Font"
         ,@(mapcar (lambda (f)
                     (vector (car f) (lambda () (interactive) (holtzman-set-family (cdr f)))
                             :style 'radio :selected (equal family (cdr f))))
                   '(("The slide's" . nil) ("Sans serif" . "sf") ("Serif" . "rm")
                     ("Monospace" . "tt"))))
        ["Underline" holtzman-toggle-underline
         :style toggle :selected ,(and (member "uline" ws) t)]
        ["Strikethrough" holtzman-toggle-strike
         :style toggle :selected ,(and (member "sout" ws) t)]
        ("Line spacing"
         ,@(mapcar (lambda (n)
                     (vector (holtzman--number n)
                             (lambda () (interactive) (holtzman-set-spacing n))
                             :style 'radio
                             :selected (equal (or spacing "1") (holtzman--number n))))
                   '(1 1.15 1.5 2)))
        "---"
        ["Clear formatting" holtzman-clear-formatting t]))
     event)))

(defun holtzman-set-align (where)
  "Align the text of the object selected WHERE: left, center or right."
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--put-option statement "align" where))))

(defun holtzman-set-opacity (opacity)
  "Make the object selected OPACITY opaque, from 0 to 1."
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--put-option statement "opacity"
                                 (and (< opacity 1) (format "%s" opacity))))))

(defun holtzman-rotate-by (degrees)
  "Turn the object selected by DEGREES, counter-clockwise, about its centre."
  (holtzman--format
   (lambda (statement _kind)
     (let ((a (mod (+ (holtzman--angle statement) degrees) 360)))
       (when (> a 180) (setq a (- a 360)))
       (holtzman--put-option statement "rotate"
                                   (and (/= a 0) (holtzman--number a)))))))

(defun holtzman-rotate-left ()
  "Turn the object selected a quarter turn to the left."
  (interactive)
  (holtzman-rotate-by 90))

(defun holtzman-rotate-right ()
  "Turn the object selected a quarter turn to the right."
  (interactive)
  (holtzman-rotate-by -90))

;;; Colours: a palette of xcolor expressions, and their RGB to draw them.

(defconst holtzman--base-colors
  '(("red" 1 0 0) ("green" 0 1 0) ("blue" 0 0 1) ("cyan" 0 1 1) ("magenta" 1 0 1)
    ("yellow" 1 1 0) ("black" 0 0 0) ("white" 1 1 1) ("gray" 0.5 0.5 0.5)
    ("darkgray" 0.25 0.25 0.25) ("lightgray" 0.75 0.75 0.75) ("brown" 0.75 0.5 0.25)
    ("lime" 0.75 1 0) ("olive" 0.5 0.5 0) ("orange" 1 0.5 0) ("pink" 1 0.75 0.75)
    ("purple" 0.75 0 0.25) ("teal" 0 0.5 0.5) ("violet" 0.5 0 0.5))
  "The base colours of xcolor, with their RGB.")

(defconst holtzman--hues
  '("red" "orange" "yellow" "green!70!black" "cyan!80!black" "blue" "violet" "magenta")
  "The palette's hues, each in four shades.")

(defun holtzman--palette-colors ()
  "The colours the palette offers, as xcolor expressions."
  (append '("black" "black!70" "black!45" "black!20" "white")
          (apply #'append
                 (mapcar (lambda (h) (list (concat h "!60!black") h (concat h "!40") (concat h "!15")))
                         holtzman--hues))))

(defun holtzman--color-hex (expr)
  "The colour of the xcolor expression EXPR as #RRGGBB, or nil if unknown.
EXPR is a base colour, mixed in turn with others: red!40, blue!60!black."
  (let* ((parts (split-string expr "!"))
         (rgb (cdr (assoc (car parts) holtzman--base-colors))))
    (setq parts (cdr parts))
    (while (and rgb parts)
      (let ((share (/ (string-to-number (car parts)) 100.0))
            (other (if (cdr parts) (cdr (assoc (cadr parts) holtzman--base-colors)) '(1 1 1))))
        (setq rgb (and other (seq-mapn (lambda (a b) (+ (* share a) (* (- 1 share) b))) rgb other))
              parts (cddr parts))))
    (and rgb (apply #'format "#%02x%02x%02x" (mapcar (lambda (v) (round (* 255 v))) rgb)))))

(defun holtzman--chip (color)
  "A small square of COLOR, an xcolor expression (nil: none), as an image."
  (let* ((size (max 14 (round (* 0.9 (frame-char-height)))))
         (svg (svg-create size size))
         (hex (and color (holtzman--color-hex color))))
    (svg-rectangle svg 1 1 (- size 2) (- size 2) :fill (or hex "white")
                   :stroke "gray50" :stroke-width 1)
    (unless color
      (svg-line svg 2 (- size 2) (- size 2) 2 :stroke "red" :stroke-width 1.5))
    (svg-image svg :ascent 'center :scale 1.0 :margin 1)))

;;; The format bar.

(defface holtzman-button-on
  '((t :inherit region))
  "A toolbar button that is on: bold for bold text, the text's alignment."
  :group 'tex)

(defun holtzman--choose (event title choices fn)
  "Pop up the menu TITLE at EVENT of CHOICES, ((LABEL . VALUE) …).
FN gets the value picked."
  (let ((value (x-popup-menu event (list title (cons title choices)))))
    (when value
      (funcall fn value))))

(defun holtzman-weight-menu (event)
  "The format bar's border or line weight menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Weight"
                          '(("None" . 0) ("0.5 pt" . 0.5) ("1 pt" . 1) ("1.5 pt" . 1.5) ("2 pt" . 2)
                            ("3 pt" . 3) ("4 pt" . 4) ("6 pt" . 6))
                          #'holtzman-set-weight))

(defun holtzman-dash-menu (event)
  "The format bar's dash menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Dashes"
                          '(("Solid" . "solid") ("Dashed" . "dashed") ("Dotted" . "dotted")
                            ("Dense dashes" . "densely dashed") ("Dash and dot" . "dash dot"))
                          #'holtzman-set-dash))

(defun holtzman-arrows-menu (event)
  "The format bar's arrow heads menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Arrow heads"
                          '(("None" . "-") ("At the end" . "-{Stealth}") ("At the start" . "{Stealth}-")
                            ("At both ends" . "{Stealth}-{Stealth}"))
                          #'holtzman-set-arrows))

(defun holtzman-size-menu (event)
  "The format bar's text size menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Text size"
                          (cons '("The slide's" . none)
                                (mapcar (lambda (n) (cons (format "%d pt" n) n))
                                        '(8 9 10 11 12 14 16 18 20 24 28 32 36 44)))
                          (lambda (v) (holtzman-set-size (and (numberp v) v)))))

(defun holtzman-opacity-menu (event)
  "The format bar's opacity menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Opacity"
                          '(("100%" . 1) ("75%" . 0.75) ("50%" . 0.5) ("25%" . 0.25))
                          #'holtzman-set-opacity))

(defun holtzman--palette-action (color)
  "What a click on COLOR in the palette does."
  (lambda ()
    (interactive)
    (let ((target holtzman--palette))
      (setq holtzman--palette nil)
      (if (not (eq target 'background))
          (holtzman-set-color target color)
        (holtzman-set-background color)
        (setq holtzman--format-cache nil)
        (force-mode-line-update t)))))

(defun holtzman-palette-cancel ()
  "Close the palette, the colour as it was."
  (interactive)
  (setq holtzman--palette nil
        holtzman--format-cache nil)
  (force-mode-line-update t))

(defun holtzman--open-palette (target)
  "What a click on a colour button for TARGET does: the palette for it."
  (lambda ()
    (interactive)
    (setq holtzman--palette target
          holtzman--format-cache nil)
    (force-mode-line-update t)))

(defun holtzman--swatch (color)
  "A colour of the palette: its chip, a click picking COLOR."
  (propertize " " 'display (holtzman--chip color)
              'mouse-face (list 'highlight)
              'help-echo (or color "None")
              'pointer 'hand
              'holtzman-action (holtzman--palette-action color)
              'local-map holtzman--toolbar-map))

(defun holtzman--palette-bar ()
  "The palette, in the format bar's place."
  (concat (propertize (format " %s: " (pcase holtzman--palette
                                        ('fill "Fill") ('border "Border") ('text "Text colour")
                                        ('background "Background")
                                        (_ "Line colour")))
                      'face 'bold)
          (unless (memq holtzman--palette '(text line))
            (holtzman--swatch nil))
          (mapconcat #'holtzman--swatch (holtzman--palette-colors) "")
          " "
          (holtzman--button nil "Cancel" "Keep the colour as it is"
                                  #'holtzman-palette-cancel)))

(defun holtzman--color-button (target label color)
  "The format bar's button for TARGET's colour: LABEL and COLOR's chip."
  (holtzman--button (holtzman--chip (and (stringp color) color))
                          (concat label " ▾") (format "%s colour" label)
                          (holtzman--open-palette target)))

(defun holtzman--format-buttons (statement kind)
  "The format bar's buttons for STATEMENT, an object of KIND."
  (let* ((sep (holtzman--separator))
         (font (holtzman--font statement))
         (align (holtzman--option statement "align"))
         (fill (holtzman--option statement "fill"))
         (draw (holtzman--option statement "draw")))
    (concat
     (if (eq kind 'line)
         (concat (holtzman--color-button
                  'line "Colour" (or (holtzman--option statement "color" t) "black"))
                 (holtzman--button 'weight "▾" "Line weight" #'holtzman-weight-menu)
                 (holtzman--button 'dash "▾" "Solid, dashed or dotted"
                                         #'holtzman-dash-menu)
                 (holtzman--button nil "Arrows ▾" "Arrow heads" #'holtzman-arrows-menu))
       (concat (when (eq kind 'picture)
                 (holtzman--button nil "Crop" "Crop the picture with its handles"
                                         #'holtzman-crop nil
                                         (eql holtzman--cropping holtzman--selected)))
               (unless (eq kind 'picture)
                 (holtzman--color-button 'fill "Fill" fill))
               (holtzman--color-button 'border "Border" (and draw (if (stringp draw) draw "black")))
               (holtzman--button 'weight "▾" "Border weight" #'holtzman-weight-menu)
               (holtzman--button 'dash "▾" "Solid, dashed or dotted border"
                                       #'holtzman-dash-menu)))
     (when (memq kind '(text shape))
       (concat sep
               (holtzman--color-button 'text "Text" (or (holtzman--option statement "text")
                                                             "black"))
               (holtzman--button (and holtzman--compact 'size)
                                       (if (car font)
                                           (format "%s pt ▾" (holtzman--number (car font)))
                                         "Size ▾")
                                       "Text size" #'holtzman-size-menu)
               (holtzman--button 'bold nil "Bold" #'holtzman-toggle-bold nil (nth 1 font))
               (holtzman--button 'italic nil "Italic" #'holtzman-toggle-italic nil
                                       (nth 2 font))
               (holtzman--button (pcase align ("center" 'align-center) ("right" 'align-right)
                                         (_ 'align-left))
                                       "▾" "Text alignment" #'holtzman-align-text-menu)
               (holtzman--button (if (equal (holtzman--list-p statement) "enumerate")
                                           'numbers 'bullets)
                                       "▾" "Bulleted or numbered list" #'holtzman-lists-menu)
               (holtzman--button 'underline "▾"
                                       "Font, underline, strikethrough, line spacing, clear formatting"
                                       #'holtzman-text-style-menu)))
     sep
     (holtzman--button (and holtzman--compact 'arrange) "Arrange ▾"
                             "Align, centre, spread, group, turn, flip, opacity"
                             #'holtzman-arrange-menu))))

(defun holtzman-align-text-menu (event)
  "The format bar's text alignment menu, at the click EVENT."
  (interactive "e")
  (holtzman--choose event "Text alignment"
                          '(("Left" . "left") ("Centre" . "center") ("Right" . "right"))
                          #'holtzman-set-align))

(defun holtzman--format-bar ()
  "The format bar, for the page window's header line, on a Beamer deck.
It formats the object selected; while a colour is being picked, it is
the palette."
  (cond
   (holtzman--palette (holtzman--palette-bar))
   ((not holtzman--selected)
    (propertize "  Click an object to format it, right-click for more" 'face 'shadow))
   (t
    (let ((statement (nth (1- holtzman--selected) (holtzman--frame-statements))))
      (when statement
        (let ((key (list (holtzman--selection) holtzman--cropping
                         (with-current-buffer (car statement)
                           (buffer-substring-no-properties (nth 1 statement) (nth 2 statement)))
                         (face-attribute 'default :foreground nil t)
                         (frame-char-height)
                         (window-pixel-width (holtzman--window)))))
          (if (equal key (car holtzman--format-cache))
              (cdr holtzman--format-cache)
            (let ((bar (holtzman--fit
                        (lambda ()
                          (concat (let ((n (length (holtzman--selection))))
                                    (and (> n 1) (propertize (format " %d objects │" n) 'face 'bold)))
                                  (holtzman--format-buttons statement
                                                                  (holtzman--kind statement)))))))
              (setq holtzman--format-cache (cons key bar))
              bar))))))))

;;; Shapes and lines.

(defconst holtzman-shapes
  '(("Rectangle" . "rectangle") ("Rounded rectangle" . "rounded") ("Ellipse" . "ellipse")
    ("Diamond" . "diamond") ("Triangle" . "triangle") ("Hexagon" . "hexagon")
    ("Snipped rectangle" . "snipped") ("Trapezium" . "trapezium")
    ("Parallelogram" . "parallelogram") ("Cylinder" . "cylinder") ("Arrow" . "arrow")
    ("Callout" . "callout") ("Speech bubble" . "speech") ("Thought bubble" . "thought")
    ("Cloud" . "cloud") ("Banner" . "banner"))
  "The shapes the toolbar offers: (NAME . TV-SHAPE).")

(defconst holtzman--shape-groups
  '(("Basic shapes" "rectangle" "rounded" "ellipse" "diamond" "triangle" "hexagon" "snipped"
     "trapezium" "parallelogram" "cylinder")
    ("Arrows" "arrow")
    ("Callouts" "callout" "speech" "thought")
    ("More" "cloud" "banner"))
  "The shape menu's submenus: (NAME TV-SHAPE …).")

(defconst holtzman-line-kinds
  '(("Line" . "-") ("Arrow" . "-{Stealth}") ("Double arrow" . "{Stealth}-{Stealth}"))
  "The lines the toolbar offers: (NAME . ARROW-HEADS).")

(defun holtzman-insert-shape (shape)
  "Put the SHAPE, a `tv shape' name, on the slide where it was last pressed."
  (interactive (list (cdr (assoc (completing-read "Shape: " holtzman-shapes nil t)
                                 holtzman-shapes))))
  (let ((place (holtzman--place)))
    (holtzman--insert-object
     (format "\\node[tv,tv shape=%s,minimum width=24\\tvu,minimum height=14\\tvu,text width=%s\\tvu,align=center,draw=blue!60!black,fill=blue!15,line width=1pt] at (%s,%s) {};"
             shape (holtzman--number (holtzman--shape-text-width shape 24))
             (holtzman--number (car place)) (holtzman--number (cdr place))))
    (holtzman--draw-page)))

(defun holtzman-insert-line (heads)
  "Put a line with the arrow HEADS (- for none) where the slide was last pressed.
It lies flat; drag its ends where they go."
  (interactive (list (cdr (assoc (completing-read "Line: " holtzman-line-kinds nil t)
                                 holtzman-line-kinds))))
  (let ((place (holtzman--place)))
    (holtzman--insert-object
     (format "\\node[tv,tv line={%s,line width=1.5pt},minimum width=24\\tvu] at (%s,%s) {};"
             heads (holtzman--number (car place)) (holtzman--number (cdr place))))
    (holtzman--draw-page)))

(defun holtzman--shape-items ()
  "The menu items that put a shape on the slide, in submenus."
  (mapcar (lambda (group)
            (cons (car group)
                  (mapcar (lambda (shape)
                            (vector (car (rassoc shape holtzman-shapes))
                                    (lambda () (interactive) (holtzman-insert-shape shape))
                                    t))
                          (cdr group))))
          holtzman--shape-groups))

(defun holtzman--line-items ()
  "The menu items that put a line on the slide."
  (mapcar (lambda (l) (vector (car l) (lambda () (interactive) (holtzman-insert-line (cdr l))) t))
          holtzman-line-kinds))

(defun holtzman-shape-menu (event)
  "The toolbar's shape menu, at the click EVENT: shapes, and tables."
  (interactive "e")
  (popup-menu (easy-menu-create-menu "Shape" (append (holtzman--shape-items)
                                                     (list "---" (cons "Table" (holtzman--table-items)))))
              event))

(defun holtzman-line-menu (event)
  "The toolbar's line menu, at the click EVENT."
  (interactive "e")
  (popup-menu (easy-menu-create-menu "Line" (holtzman--line-items)) event))

;;; Text typed on the slide: a small frame under the object, whose text
;;; goes into the node's braces in the source as it is typed, so the slide
;;; shows it at once.  It is LaTeX: RET ends a line with \\.  Esc, C-g or
;;; a press on the page ends.  Where no child frame can be made (a text
;;; terminal), the same buffer opens in a window under the page.

(defconst holtzman-text-buffer-name " *holtzman text*"
  "The buffer the text of an object is typed in.")

(defvar-local holtzman--text-target nil
  "Where the text typed here goes: (BUFFER BEG END), markers in BUFFER.")

(defun holtzman--text-region (statement)
  "Where STATEMENT's text is: (BEG . END) inside the braces after its place."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (when (and (re-search-forward holtzman--at-regexp end t)
                   (re-search-forward "\\=[ \t\n]*{" end t))
          (let ((close (holtzman--group-end (1- (point)) ?\{ ?\})))
            (and close (<= close end) (cons (point) (1- close)))))))))

(defun holtzman-text-newline ()
  "End the line of text here: \\\\ in the source, and a new line.
In a list, a new item."
  (interactive)
  (if (save-excursion
        (and (re-search-backward "\\\\\\(begin\\|end\\){\\(?:itemize\\|enumerate\\)}" nil t)
             (equal (match-string 1) "begin")))
      (insert "\n\\item ")
    (insert "\\\\\n")))

(defvar holtzman-text-mode-map (make-sparse-keymap)
  "Keys of the text typed on the slide.")

(define-key holtzman-text-mode-map (kbd "RET") #'holtzman-text-newline)
(define-key holtzman-text-mode-map (kbd "<escape>") #'holtzman-text-done)
(define-key holtzman-text-mode-map (kbd "C-g") #'holtzman-text-done)
(define-key holtzman-text-mode-map (kbd "C-c C-c") #'holtzman-text-done)

(define-derived-mode holtzman-text-mode text-mode "Slide text"
  "The text of an object on the slide, typed into its source as it is typed.
\\{holtzman-text-mode-map}"
  (setq-local mode-line-format nil)
  (setq-local header-line-format
              (propertize " Type: the slide shows it.  Esc: done" 'face 'shadow)))

(defun holtzman--text-changed (&rest _)
  "Put the text typed into the node it belongs to, in the source.
It runs in `after-change-functions', where Emacs runs no change hooks:
those of the source are run again, so that the client sends Holtzman
the change."
  (pcase-let ((`(,src ,beg ,end) holtzman--text-target)
              (text (buffer-substring-no-properties (point-min) (point-max)))
              (inhibit-modification-hooks nil))
    (when (and (buffer-live-p src) (marker-buffer beg))
      (with-current-buffer src
        (unless (equal text (buffer-substring-no-properties beg end))
          (save-excursion
            (goto-char beg)
            (delete-region beg end)
            (insert text)))))))

(defun holtzman--image-xy (win)
  "Where the page's image is in WIN, in pixels from its text area: (X . Y)."
  (with-current-buffer (window-buffer win)
    (let ((posn (posn-at-point (1- (point-max)) win)))
      (or (and posn (posn-x-y posn)) (cons 0 0)))))

(defun holtzman--text-frame (buf)
  "A small frame showing BUF under the object selected; nil where none can be."
  (let ((win (holtzman--window))
        (box (holtzman--box)))
    (when (and win box (display-graphic-p (window-frame win)))
      (pcase-let* ((parent (window-frame win))
                   (`(,ex ,ey . ,_) (window-inside-pixel-edges win))
                   (`(,ix . ,iy) (holtzman--image-xy win))
                   (px (/ (nth 1 holtzman--png) 100.0))
                   (bottom (apply #'max (mapcar (lambda (c) (cdr (holtzman--global box (car c) (cdr c))))
                                                (list (cons (- (/ (nth 2 box) 2.0)) (/ (nth 3 box) 2.0))
                                                      (cons (/ (nth 2 box) 2.0) (/ (nth 3 box) 2.0))
                                                      (cons (- (/ (nth 2 box) 2.0)) (- (/ (nth 3 box) 2.0)))
                                                      (cons (/ (nth 2 box) 2.0) (- (/ (nth 3 box) 2.0)))))))
                   (width (max 300 (round (* (nth 2 box) px))))
                   (height (* 5 (frame-char-height parent)))
                   (left (max 0 (min (- (frame-inner-width parent) width 20)
                                     (round (+ ex ix (* (nth 0 box) px))))))
                   (top (max 0 (min (- (frame-inner-height parent) height 20)
                                    (round (+ ey iy (* bottom px) 8)))))
                   (frame (make-frame
                           `((parent-frame . ,parent) (minibuffer . nil) (undecorated . t)
                             (left . ,left) (top . ,top)
                             (width . (text-pixels . ,width)) (height . (text-pixels . ,height))
                             (no-other-frame . t) (unsplittable . t) (no-special-glyphs . t)
                             (child-frame-border-width . 1) (internal-border-width . 6)
                             (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                             (left-fringe . 0) (right-fringe . 0) (menu-bar-lines . 0)
                             (tool-bar-lines . 0) (tab-bar-lines . 0) (desktop-dont-save . t)
                             (visibility . nil)))))
        (let ((w (frame-root-window frame)))
          (set-window-buffer w buf)
          (set-window-dedicated-p w t))
        (make-frame-visible frame)
        (select-frame-set-input-focus frame)
        frame))))

(defun holtzman-edit-text ()
  "Type the text of the object selected on the slide, in a small box under it.
What is typed goes into the source at once, and the slide shows it;
Esc ends.  A picture is cropped instead."
  (interactive)
  (let* ((statement (holtzman--selected-statement))
         (region (and (memq (holtzman--kind statement) '(text shape))
                      (holtzman--text-region statement))))
    (cond
     ((eq (holtzman--kind statement) 'picture)
      ;; a double click on a picture being cropped goes on cropping it
      (unless (eql holtzman--cropping holtzman--selected)
        (holtzman-crop)))
     ((not region)
      (holtzman-edit-object))
     (t
      (holtzman-text-done)
      (holtzman--type-region (car statement) (car region) (cdr region))))))

(defun holtzman--type-region (src from to)
  "Type the text from FROM to TO of the buffer SRC, in a small box.
The box is under the outline drawn; what is typed goes into SRC at
once; Esc ends."
  (let* ((beg (with-current-buffer src (copy-marker from)))
         (end (with-current-buffer src (copy-marker to t)))
         (text (with-current-buffer src (buffer-substring-no-properties beg end)))
         (buf (get-buffer-create holtzman-text-buffer-name))
         frame)
    (with-current-buffer buf
      (holtzman-text-mode)
      (let ((inhibit-modification-hooks t))
        (erase-buffer)
        (insert text))
      (setq holtzman--text-target (list src beg end))
      (add-hook 'after-change-functions #'holtzman--text-changed nil t)
      (if (equal text "Text")
          (holtzman--select-placeholder (point-min) (point-max))
        (goto-char (point-max))))
    (setq frame (condition-case nil (holtzman--text-frame buf) (error nil)))
    (unless (or frame noninteractive)
      (select-window (display-buffer-in-side-window buf '((side . bottom) (slot . 1)
                                                          (window-height . 5)))))
    (setq holtzman--editor (list frame buf beg end))))

(defun holtzman-text-done ()
  "End typing the text of an object on the slide."
  (interactive)
  (when holtzman--typing-flow
    (setq holtzman--typing-flow nil
          holtzman--outline nil)
    (holtzman--draw-page))
  (when holtzman--editor
    (pcase-let ((`(,frame ,buf ,beg ,end) holtzman--editor))
      (setq holtzman--editor nil)
      (when (frame-live-p frame)
        (delete-frame frame))
      (when (buffer-live-p buf)
        (let ((win (get-buffer-window buf t)))
          (when (window-live-p win) (delete-window win)))
        (kill-buffer buf))
      (set-marker beg nil)
      (set-marker end nil)
      (let ((win (holtzman--window)))
        (when (window-live-p win)
          (unless noninteractive
            (select-frame-set-input-focus (window-frame win)))
          (select-window win))))))

;;; A slide's own title and text, as Beamer sets them, as Google Slides'
;;; placeholders: where they are comes from TeX (the preamble block's flow
;;; marks, "holtzman: flow PAGE WHAT X Y", in hundredths of a unit);
;;; a double click types either where it is, and a drag on the text makes
;;; it a text box first, at the same place, the whole in one undo.  The
;;; title stays where the theme puts it.  A text with overlays (\pause,
;;; <2->…), or a fragile or verbatim frame, stays as it is.

(defun holtzman--flow ()
  "Where the slide on display's own title and text are, from TeX's marks.
An alist: (title X Y W H) and (body X Y W H), in slide units; either
missing when TeX wrote no marks for it."
  (when (and holtzman--page (buffer-live-p holtzman--log))
    (with-current-buffer holtzman--log
      (save-excursion
        (goto-char (point-min))
        (let ((re (format "^holtzman: flow %d \\([a-z-]+\\) \\(-?[0-9]+\\) \\(-?[0-9]+\\)"
                          (1+ holtzman--page)))
              marks)
          (while (re-search-forward re nil t)
            (setf (alist-get (intern (match-string 1)) marks)
                  (cons (/ (string-to-number (match-string 2)) 100.0)
                        (/ (string-to-number (match-string 3)) 100.0))))
          (let ((tt (alist-get 'title-top marks)) (tb (alist-get 'title-bottom marks))
                (bt (alist-get 'body-top marks)) (bb (alist-get 'body-bottom marks)))
            (delq nil
                  (list (and tt tb (> (cdr tb) (cdr tt))
                             (list 'title 0 (cdr tt) 100 (- (cdr tb) (cdr tt))))
                        (and bt bb (> (cdr bb) (+ (cdr bt) 1)) (< (car bt) 50)
                             (list 'body (car bt) (cdr bt) (- 100 (* 2 (car bt)))
                                   (- (cdr bb) (cdr bt))))))))))))

(defun holtzman--flow-hit (flow x y)
  "What of FLOW is at X Y: `title', `body' or nil.
FLOW is as `holtzman--flow' gives it."
  (seq-some (lambda (f)
              (pcase-let ((`(,what ,fx ,fy ,fw ,fh) f))
                (and (<= fx x (+ fx fw)) (<= fy y (+ fy fh)) what)))
            flow))

(defun holtzman--flow-ready ()
  "The flow of the slide on display, the preamble block put in first if missing.
TeX writes where a slide's title and text are only with the block: then
it is waited for, a few seconds at most."
  (or (holtzman--flow)
      (progn
        (holtzman--frame-marker)
        (holtzman--ensure-preamble)
        (let ((end (+ (float-time) 5)) flow)
          (while (and (not (setq flow (holtzman--flow))) (< (float-time) end))
            (accept-process-output nil 0.05))
          flow))))

(defun holtzman--skip-args (end)
  "Move past the <…>, […] and {…} arguments at point, up to END."
  (let ((more t))
    (while more
      (skip-chars-forward " \t" end)
      (cond ((and (eq (char-after) ?<) (search-forward ">" end t)))
            ((eq (char-after) ?\[)
             (goto-char (or (holtzman--group-end (point) ?\[ ?\]) end)))
            ((eq (char-after) ?\{)
             (goto-char (or (holtzman--group-end (point) ?\{ ?\}) end)))
            (t (setq more nil))))))

(defun holtzman--title-region (buf beg end)
  "Where the title of the frame from BEG to END of BUF is: (FROM . TO), or nil.
It is its \\frametitle's, or the first braces after \\begin{frame}."
  (with-current-buffer buf
    (save-excursion
      (goto-char beg)
      (cond
       ((re-search-forward "\\\\frametitle\\(?:<[^>\n]*>\\)?\\(?:\\[[^]\n]*\\]\\)?[ \t]*{" end t)
        (let ((close (holtzman--group-end (1- (point)) ?\{ ?\})))
          (and close (cons (point) (1- close)))))
       ((progn (goto-char beg) (re-search-forward "\\\\begin{frame}" end t))
        (let ((more t) found)
          (while (and more (not found))
            (skip-chars-forward " \t" end)
            (cond ((and (eq (char-after) ?<) (search-forward ">" end t)))
                  ((eq (char-after) ?\[)
                   (goto-char (or (holtzman--group-end (point) ?\[ ?\]) end)))
                  ((eq (char-after) ?\{)
                   (let ((close (holtzman--group-end (point) ?\{ ?\})))
                     (setq found (and close (cons (1+ (point)) (1- close))))))
                  (t (setq more nil))))
          found))))))

(defconst holtzman--flow-keep-regexp
  (concat "^[ \t]*\\\\\\(frametitle\\|framesubtitle\\|trans[a-z]+\\|tvbackground\\|note"
          "\\|transduration\\)\\>")
  "The lines of a frame's body that are not its text: they stay.")

(defun holtzman--flow-pieces (buf beg end)
  "The frame from BEG to END of BUF's own text, in pieces: ((FROM . TO) …).
It starts after the frame's header and ends before its tvlayer or
\\end{frame}; the title, notes, transitions and background are left out."
  (with-current-buffer buf
    (save-excursion
      (goto-char beg)
      (re-search-forward "\\\\begin{frame}" end)
      (holtzman--skip-args end)
      (when (looking-at "[ \t]*$")
        (forward-line 1))
      (let* ((from (point))
             (to (save-excursion
                   (or (and (re-search-forward "^[ \t]*\\\\begin{tvlayer}" end t) (match-beginning 0))
                       (and (re-search-forward "^[ \t]*\\\\end{frame}" end t) (match-beginning 0))
                       (progn (goto-char end) (search-backward "\\end{frame}" from t))
                       end)))
             (pieces nil)
             (at from))
        (goto-char from)
        (while (re-search-forward holtzman--flow-keep-regexp to t)
          (let ((keep-from (line-beginning-position)))
            (goto-char (match-end 0))
            (holtzman--skip-args to)
            (let ((keep-to (min to (1+ (line-end-position)))))
              (when (< at keep-from) (push (cons at keep-from) pieces))
              (setq at keep-to)
              (goto-char keep-to))))
        (when (< at to) (push (cons at to) pieces))
        (seq-filter (lambda (p) (string-match-p "[^ \t\n]" (buffer-substring-no-properties (car p) (cdr p))))
                    (nreverse pieces))))))

(defun holtzman--flow-refusal (buf beg end text)
  "Why the frame from BEG to END of BUF cannot make its TEXT a box, or nil."
  (let ((header (with-current-buffer buf
                  (save-excursion
                    (goto-char beg)
                    (buffer-substring-no-properties beg (min end (line-end-position)))))))
    (cond
     ((string-match-p "fragile\\|allowframebreaks" header)
      "a fragile frame, or one that breaks over several slides")
     ((string-match-p "\\\\begin{\\(?:verbatim\\|lstlisting\\|minted\\|semiverbatim\\)}" text)
      "verbatim text")
     ((string-match-p (concat "\\\\\\(?:pause\\|only\\|uncover\\|onslide\\|visible\\|invisible"
                              "\\|alt\\|temporal\\|framebreak\\)\\>\\|<[0-9+.|-][0-9+.|, -]*>")
                      text)
      "steps of its own (\\pause, \\only, <2->…)"))))

(defun holtzman--flow-to-box ()
  "Make the slide on display's own text a text box where it was: its number.
The text leaves the frame's flow for a node of the tvlayer, the width of
the slide's text, centred where the text was."
  (pcase-let* ((`(,buf ,beg ,end) (or (holtzman--frame)
                                      (user-error "No frame found in the source for this slide")))
               (body (cdr (assq 'body (holtzman--flow))))
               (pieces (holtzman--flow-pieces buf beg end))
               (text (string-trim (mapconcat (lambda (p) (with-current-buffer buf
                                                           (buffer-substring-no-properties (car p) (cdr p))))
                                             pieces "\n"))))
    (unless (and body pieces (not (string-empty-p text)))
      (user-error "This slide has no text of its own to move"))
    (let ((why (holtzman--flow-refusal buf beg end text)))
      (when why
        (user-error "This slide's text stays as it is: %s" why)))
    (with-current-buffer buf
      (dolist (p (reverse pieces))
        (delete-region (car p) (cdr p))))
    (pcase-let ((`(,x ,y ,w ,h) body))
      (holtzman--insert-object
       (format "\\node[tv,text width=%s\\tvu,align=left] at (%s,%s) {%s};"
               (holtzman--number w)
               (holtzman--number (+ x (/ w 2.0))) (holtzman--number (+ y (/ h 2.0)))
               text)))
    (length (holtzman--frame-statements))))

(defun holtzman-flow-to-box ()
  "Make the slide on display's own text a text box, to move, size and format."
  (interactive)
  (holtzman--flow-ready)
  (let ((k (holtzman--flow-to-box)))
    (holtzman--select (list k))
    (holtzman--draw-page)))

(defun holtzman--wait-drag (event)
  "Wait for the mouse pressed in EVENT to move a few pixels, or be released.
Returns `moved', or the event that came instead."
  (let* ((start (posn-x-y (event-start event)))
         (mouse-fine-grained-tracking t)
         ev)
    (track-mouse
      (while (and (mouse-movement-p (setq ev (read-event)))
                  (let ((xy (posn-x-y (event-start ev))))
                    (or (null xy) (null start)
                        (and (< (abs (- (car xy) (car start))) 4)
                             (< (abs (- (cdr xy) (cdr start))) 4)))))))
    (if (mouse-movement-p ev) 'moved ev)))

(defun holtzman--flow-drag (event &optional picture)
  "Drag the slide's own text from the press EVENT: a text box first.
With PICTURE, the number of one of its own pictures, that picture
instead.  Made a box and dragged in one undo."
  (pcase-let* ((`(,buf . ,_) (holtzman--frame))
               (group (and buf (prepare-change-group buf))))
    (when group (activate-change-group group))
    (unwind-protect
        (let ((k (if picture
                     (holtzman--picture-to-box picture)
                   (holtzman--flow-to-box)))
              (end (+ (float-time) 5)))
          (while (and (not (assq k (holtzman--objects))) (< (float-time) end))
            (accept-process-output nil 0.05))
          (holtzman--select (list k))
          (holtzman--drag event k nil))
      (when group
        (accept-change-group group)
        (undo-amalgamate-change-group group)))))

(defun holtzman--type-flow (what)
  "Type the slide on display's own WHAT, `title' or `body', where it is."
  (pcase-let* ((`(,buf ,beg ,end) (or (holtzman--frame)
                                      (user-error "No frame found in the source for this slide")))
               (box (cdr (assq what (holtzman--flow))))
               (region (if (eq what 'title)
                           (holtzman--title-region buf beg end)
                         (let ((pieces (holtzman--flow-pieces buf beg end)))
                           (car (sort pieces (lambda (a b) (> (- (cdr a) (car a)) (- (cdr b) (car b))))))))))
    (unless (and box region)
      (user-error "This slide has no %s of its own" (if (eq what 'title) "title" "text")))
    (setq holtzman--outline (append box (list 0 'text))
          holtzman--typing-flow t)
    (holtzman--draw-page)
    (holtzman--type-region buf (car region) (cdr region))))

;;; A slide's own pictures, \includegraphics in its flow (in a center, a
;;; minipage, a table cell, a TikZ node): TeX writes where each one is
;;; ("holtzman: picture PAGE N X Y W H", in hundredths of a unit, N
;;; its order in the slide's text); a drag on one makes it a picture of the
;;; tvlayer first, the same size at the same place, the whole in one undo.
;;; Its \includegraphics leaves a \tvhole of its size behind, so that the
;;; rest of the slide stays where it was.  A picture in a TikZ node is
;;; placed by PDF's own moves, which TeX does not see: the node's place
;;; comes from pgf when it puts the node, the picture's origin on the page
;;; when the picture ends.  A picture a command of the deck's own draws
;;; (\ritratto{file}{caption}) is counted, and stays.

(defun holtzman--flow-pictures ()
  "The pictures in the flow of the slide on display, from TeX's marks.
\((N X Y W H) …), N their order in the slide's text from 1, in slide units."
  (when (and holtzman--page (buffer-live-p holtzman--log))
    (with-current-buffer holtzman--log
      (save-excursion
        (goto-char (point-min))
        (let ((re (format (concat "^holtzman: picture %d \\([0-9]+\\)"
                                  "\\( -?[0-9]+\\)\\( -?[0-9]+\\)\\( [0-9]+\\)\\( [0-9]+\\)$")
                          (1+ holtzman--page)))
              pictures)
          (while (re-search-forward re nil t)
            (let ((n (string-to-number (match-string 1))))
              (setq pictures (cons (cons n (mapcar (lambda (i) (/ (string-to-number (match-string i)) 100.0))
                                                   '(2 3 4 5)))
                                   (assq-delete-all n pictures)))))
          (sort pictures (lambda (a b) (< (car a) (car b)))))))))

(defun holtzman--picture-hit (pictures x y)
  "The number of the picture of PICTURES at X Y, or nil.
PICTURES is as `holtzman--flow-pictures' gives it."
  (seq-some (lambda (p)
              (pcase-let ((`(,n ,px ,py ,pw ,ph) p))
                (and (> pw 0) (<= px x (+ px pw)) (<= py y (+ py ph)) n)))
            pictures))

(defun holtzman--flow-picture-at (at)
  "The number of the slide's own picture at AT, (X . Y) in units, or nil.
The preamble block is put in first if missing, as for the slide's text;
a block older than the pictures' marks is replaced, and TeX waited for."
  (when at
    (holtzman--flow-ready)
    (or (holtzman--picture-hit (holtzman--flow-pictures) (car at) (cdr at))
        (and (null (holtzman--flow-pictures))
             (holtzman--ensure-preamble)
             (let ((end (+ (float-time) 5)))
               (while (and (null (holtzman--flow-pictures)) (< (float-time) end))
                 (accept-process-output nil 0.05))
               (holtzman--picture-hit (holtzman--flow-pictures) (car at) (cdr at)))))))

(defun holtzman--commented-p (pos)
  "Whether POS of this buffer is in a comment: after a % not escaped."
  (save-excursion
    (goto-char pos)
    (string-match-p "\\(?:^\\|[^\\]\\)\\(?:\\\\\\\\\\)*%"
                    (buffer-substring-no-properties (line-beginning-position) pos))))

(defun holtzman--picture-macros ()
  "The deck's own commands that draw pictures: ((NAME . HOW-MANY) …).
Read from the root file's preamble and the files it reads there, as a
course's \\ritratto[4cm]{file}{caption} holding one \\includegraphics."
  (let (macros seen)
    (cl-labels
        ((scan (buf preamble)
           (unless (memq buf seen)
             (push buf seen)
             (with-current-buffer buf
               (save-restriction
                 (widen)
                 (save-excursion
                   (let ((limit (or (and preamble
                                         (save-excursion
                                           (goto-char (point-min))
                                           (re-search-forward "^[ \t]*\\\\begin{document}" nil t)))
                                    (point-max)))
                         inputs)
                     (goto-char (point-min))
                     (while (re-search-forward
                             (concat "^[^%\n]*?\\\\\\(?:\\(?:re\\|provide\\)?newcommand\\*?[ \t]*{?\\\\"
                                     "\\([a-zA-Z]+\\)}?\\|input[ \t]*{\\([^{}\n]+\\)}\\)")
                             limit t)
                       (if (match-beginning 2)
                           (push (match-string-no-properties 2) inputs)
                         (let ((name (match-string-no-properties 1)))
                           (skip-chars-forward " \t\n")
                           (while (eq (char-after) ?\[)
                             (goto-char (or (holtzman--group-end (point) ?\[ ?\]) limit))
                             (skip-chars-forward " \t\n"))
                           (when (eq (char-after) ?\{)
                             (let* ((close (or (holtzman--group-end (point) ?\{ ?\}) limit))
                                    (body (buffer-substring-no-properties (point) close))
                                    (n 0) (start 0))
                               (while (string-match "\\\\includegraphics\\(?:[^a-zA-Z@]\\|$\\)" body start)
                                 (setq n (1+ n) start (match-end 0)))
                               (when (> n 0)
                                 (setf (alist-get name macros nil nil #'equal) n))
                               (goto-char close))))))
                     (dolist (name (nreverse inputs))
                       (let ((file (holtzman--input-target name)))
                         (when (and file (string-suffix-p ".tex" file) (< (length seen) 20))
                           (scan (or (find-buffer-visiting file) (find-file-noselect file)) nil)))))))))))
      (when holtzman--root
        (scan (holtzman--root-buffer) t)))
    macros))

(defun holtzman--flow-graphics (buf beg end)
  "Where each picture of the frame from BEG to END of BUF's text is.
A list of (POS . MACRO), in order: MACRO is nil for an \\includegraphics,
else the name of the deck's own command that draws it (as many entries
as pictures it draws).  Those in comments are left out."
  (let* ((macros (holtzman--picture-macros))
         (re (concat "\\\\\\(includegraphics"
                     (if macros (concat "\\|" (regexp-opt (mapcar #'car macros))) "")
                     "\\)\\(?:[^a-zA-Z@]\\|$\\)")))
    (with-current-buffer buf
      (save-excursion
        (let ((case-fold-search nil) found)
          (dolist (p (holtzman--flow-pieces buf beg end))
            (goto-char (car p))
            (while (re-search-forward re (cdr p) t)
              (let ((at (match-beginning 0))
                    (name (match-string-no-properties 1)))
                (goto-char (match-end 1))
                (unless (holtzman--commented-p at)
                  (if (equal name "includegraphics")
                      (push (cons at nil) found)
                    (dotimes (_ (alist-get name macros nil nil #'equal))
                      (push (cons at name) found)))))))
          (nreverse found))))))

(defun holtzman--graphics-parts (pos)
  "The \\includegraphics at POS of this buffer, read: (END STAR SPEC OPTIONS FILE).
SPEC is its overlay specification or nil, OPTIONS the text of its
brackets or \"\".  Nil for the old form with two pairs of brackets."
  (save-excursion
    (goto-char (+ pos (length "\\includegraphics")))
    (let ((star (when (eq (char-after) ?*) (forward-char 1) t))
          spec options)
      (skip-chars-forward " \t\n")
      (when (and (eq (char-after) ?<) (looking-at "<\\([^>]*\\)>"))
        (setq spec (match-string-no-properties 1))
        (goto-char (match-end 0))
        (skip-chars-forward " \t\n"))
      (when (eq (char-after) ?\[)
        (let ((close (holtzman--group-end (point) ?\[ ?\])))
          (setq options (buffer-substring-no-properties (1+ (point)) (1- close)))
          (goto-char close)
          (skip-chars-forward " \t\n")))
      (unless (eq (char-after) ?\[)
        (when (eq (char-after) ?\{)
          (let ((close (holtzman--group-end (point) ?\{ ?\})))
            (when close
              (list close star spec (or options "")
                    (buffer-substring-no-properties (1+ (point)) (1- close))))))))))

(defun holtzman--picture-options (options star)
  "The keys of OPTIONS a picture keeps once in a box: all but its size.
STAR, \\includegraphics*, is clip."
  (append (seq-remove (lambda (o)
                        (string-match-p (concat "\\`\\(?:width\\|height\\|totalheight\\|scale\\|keepaspectratio\\)"
                                                "[ \t]*\\(?:=\\|\\'\\)")
                                        o))
                      (split-string options "," t "[ \t\n]+"))
          (and star (list "clip"))))

(defun holtzman--picture-to-box (n)
  "Make the slide on display's own picture N a picture of its tvlayer: its number.
It keeps its size and place; its \\includegraphics leaves a hole its size."
  (pcase-let* ((`(,buf ,beg ,end) (or (holtzman--frame)
                                      (user-error "No frame found in the source for this slide")))
               (pictures (holtzman--flow-pictures))
               (box (cdr (assq n pictures)))
               (sources (holtzman--flow-graphics buf beg end))
               (text (mapconcat (lambda (p) (with-current-buffer buf
                                              (buffer-substring-no-properties (car p) (cdr p))))
                                (holtzman--flow-pieces buf beg end) "\n")))
    (unless box
      (user-error "No picture of the slide's own there"))
    (let ((why (holtzman--flow-refusal buf beg end text)))
      (when why
        (user-error "This slide's pictures stay as they are: %s" why)))
    (unless (= (length sources) (length pictures))
      (user-error "This slide's pictures stay as they are: TeX shows %d, its source has %d"
                  (length pictures) (length sources)))
    (when (cdr (nth (1- n) sources))
      (user-error "This picture is drawn by \\%s, a command of the deck's own: it stays as it is"
                  (cdr (nth (1- n) sources))))
    (holtzman--insert-object
     (with-current-buffer buf
       (holtzman--take-picture (car (nth (1- n) sources)) box)))
    (length (holtzman--frame-statements))))

(defun holtzman--picture-node (from to)
  "The TikZ node whose text is only the picture from FROM to TO, or nil.
It is (OPEN CLOSE OPTIONS): where its options' brackets are, and their text."
  (save-excursion
    (goto-char to)
    (skip-chars-forward " \t\n")
    (when (eq (char-after) ?\})
      (goto-char from)
      (skip-chars-backward " \t\n")
      (when (and (eq (char-before) ?\{)
                 (re-search-backward ";\\|\\\\node\\_>" nil t)
                 (looking-at "\\\\node[ \t\n]*\\["))
        (let* ((open (1- (match-end 0)))
               (close (holtzman--group-end open ?\[ ?\])))
          (and close (< close from)
               (list open (1- close) (buffer-substring-no-properties (1+ open) (1- close)))))))))

(defun holtzman--hundredths (v)
  "V to a hundredth, as written in the source: 12.5, 8.33, 10."
  (let ((s (format "%.2f" v)))
    (if (string-match "\\.?0+\\'" s) (substring s 0 (match-beginning 0)) s)))

(defun holtzman--take-picture (from box)
  "Take the picture at FROM out of this buffer's flow: its node for the tvlayer.
BOX is where TeX put it, (X Y W H).  It leaves a \\tvhole of its size, so
that nothing else on the slide moves.  A TikZ node holding only the
picture gives its frame (draw, line width, rounded corners) to the new
node, and draws none of it any more."
  (let ((parts (or (holtzman--graphics-parts from)
                   (user-error "This picture stays as it is: \\includegraphics with two pairs of brackets"))))
    (pcase-let* ((`(,to ,star ,_ ,options ,file) parts)
                 (`(,x ,y ,w ,h) box)
                 (holder (holtzman--picture-node from to))
                 (frame (and holder
                             (seq-filter (lambda (o)
                                           (string-match-p (concat "\\`\\(?:draw\\|line width\\|rounded corners\\)"
                                                                   "[ \t]*\\(?:=\\|\\'\\)")
                                                           o))
                                         (split-string (nth 2 holder) "," t "[ \t\n]+")))))
      (delete-region from to)
      (save-excursion
        (goto-char from)
        (insert (format "\\tvhole{%s}{%s}" (holtzman--hundredths w) (holtzman--hundredths h))))
      (when frame
        (save-excursion
          (goto-char (nth 1 holder))
          (insert ",draw=none,fill=none")))
      (format "\\node[%s] at (%s,%s) {\\includegraphics[%s]{%s}};"
              (string-join (cons "tv" frame) ",")
              (holtzman--hundredths (+ x (/ w 2.0))) (holtzman--hundredths (+ y (/ h 2.0)))
              (string-join (cons (format "width=%s\\tvu" (holtzman--hundredths w))
                                 (holtzman--picture-options options star))
                           ",")
              file))))

(defun holtzman-picture-to-box ()
  "Make the slide's own picture at the last click a picture to move and size."
  (interactive)
  (let ((n (or (holtzman--flow-picture-at (holtzman--place))
               (user-error "No picture of the slide's own where the slide was last clicked"))))
    (let ((k (holtzman--picture-to-box n)))
      (holtzman--select (list k))
      (holtzman--draw-page))))

;;; Arranging: several objects selected (shift and a click, or a frame
;;; dragged around them on an empty spot), moved, formatted, copied and
;;; deleted together; aligned, spread evenly, centred on the slide; grouped,
;;; so that a click on one selects them all (a `tv group' key each); and
;;; guides that a dragged object snaps to: the slide's edges and middle,
;;; the other objects' edges and middles.

(defun holtzman--selection ()
  "The objects selected, in order: their numbers.
The others than `holtzman--selected' count only while it is the
one they were selected with."
  (and holtzman--selected
       (sort (delete-dups (cons holtzman--selected
                                (and (eql (car holtzman--also) holtzman--selected)
                                     (copy-sequence (cdr holtzman--also)))))
             #'<)))

(defun holtzman--select (ks)
  "Select the objects KS, the first of them the one the format bar shows."
  (setq holtzman--selected (car ks)
        holtzman--also (and ks (cons (car ks) (cdr ks)))
        holtzman--format-cache nil
        holtzman--toolbar-cache nil))

(defun holtzman--extent (box)
  "BOX's extent on the slide, turned as it is: (LEFT TOP RIGHT BOTTOM)."
  (pcase-let* ((`(,_ ,_ ,w ,h) box)
               (points (mapcar (lambda (c) (holtzman--global box (car c) (cdr c)))
                               (list (cons (- (/ w 2.0)) (- (/ h 2.0))) (cons (/ w 2.0) (- (/ h 2.0)))
                                     (cons (/ w 2.0) (/ h 2.0)) (cons (- (/ w 2.0)) (/ h 2.0))))))
    (list (apply #'min (mapcar #'car points)) (apply #'min (mapcar #'cdr points))
          (apply #'max (mapcar #'car points)) (apply #'max (mapcar #'cdr points)))))

(defun holtzman--slide-height ()
  "The slide's height in slide units, 100 being its width."
  (* 100.0 (/ (float (nth 2 holtzman--png)) (nth 1 holtzman--png))))

(defun holtzman--group-of (k)
  "The objects grouped with object K, itself included: their numbers."
  (let* ((statements (holtzman--frame-statements))
         (group (let ((s (nth (1- k) statements))) (and s (holtzman--option s "tv group")))))
    (if (not (stringp group))
        (list k)
      (let ((i 0) ks)
        (dolist (s statements)
          (setq i (1+ i))
          (when (equal (holtzman--option s "tv group") group)
            (push i ks)))
        (nreverse ks)))))

(defun holtzman-mouse-down-add (event)
  "Add the object under the mouse EVENT to those selected, or take it away."
  (interactive "e")
  (let* ((at (and (or holtzman-slide-tools (not (holtzman--beamer-p)))
                  (holtzman--event-units event)))
         (hit (and at (holtzman--hit (car at) (cdr at)))))
    (holtzman-text-done)
    (when (and hit (null (cadr hit)))
      (select-window (posn-window (event-start event)))
      (let* ((group (holtzman--group-of (car hit)))
             (now (holtzman--selection)))
        (holtzman--select
         (if (memq (car hit) now)
             (seq-difference now group)
           (append now group))))
      (holtzman--draw-page))))

(defun holtzman--band (event)
  "Select the objects a frame dragged from the press EVENT touches.
Nil if the mouse was released without moving: the release is left to
its command then."
  (let* ((posn (event-start event))
         (win (posn-window posn))
         (xy (posn-x-y posn))
         (oxy (posn-object-x-y posn))
         (origin (cons (- (car xy) (car oxy)) (- (cdr xy) (cdr oxy))))
         (u (holtzman--units-per-pixel))
         (x0 (* (car oxy) u)) (y0 (* (cdr oxy) u))
         (mouse-fine-grained-tracking t)
         band ev)
    (cl-flet ((follow (p)
                (let ((pxy (posn-x-y p)))
                  (when (and pxy (eq (posn-window p) win))
                    (let ((mx (* (- (car pxy) (car origin)) u))
                          (my (* (- (cdr pxy) (cdr origin)) u)))
                      (when (or band (> (abs (- mx x0)) 0.5) (> (abs (- my y0)) 0.5))
                        (setq band (list (min x0 mx) (min y0 my) (abs (- mx x0)) (abs (- my y0))))))))))
      (unwind-protect
          (track-mouse
            (setq track-mouse 'dragging)
            (while (mouse-movement-p (setq ev (read-event)))
              (follow (event-start ev))
              (when band
                (setq holtzman--band band)
                (holtzman--draw-page))))
        (setq holtzman--band nil))
      (when (and (consp ev) (memq 'drag (event-modifiers ev)))
        (follow (event-end ev)))
      (if (not band)
          (progn (when ev (push ev unread-command-events)) nil)
        (pcase-let ((`(,bx ,by ,bw ,bh) band)
                    (ks nil))
          (dolist (object (holtzman--boxes))
            (pcase-let ((`(,l ,top ,r ,b) (holtzman--extent (cdr object))))
              (when (and (< l (+ bx bw)) (> r bx) (< top (+ by bh)) (> b by))
                (setq ks (append ks (holtzman--group-of (car object)))))))
          (holtzman--select (delete-dups ks))
          (holtzman--draw-page)
          t)))))

(defun holtzman--move-all (ks dx dy)
  "Move the objects KS by DX DY slide units."
  (dolist (statement (mapcar #'holtzman--statement ks))
    (when statement
      (holtzman--shift statement dx dy))))

(defun holtzman--guides-for (box others)
  "Where BOX, moved, snaps to the guides of OTHERS and of the slide.
OTHERS are extents, as `holtzman--extent' gives them.  Returns
\(DX DY GUIDES): the shift that snaps BOX, and the guides it snaps to,
\(x . X) or (y . Y)."
  (pcase-let* ((`(,l ,top ,r ,b) (holtzman--extent box))
               (reach 0.8)
               (height (holtzman--slide-height))
               (xs (append (list 0 50 100)
                           (apply #'append (mapcar (lambda (e) (list (nth 0 e) (/ (+ (nth 0 e) (nth 2 e)) 2.0) (nth 2 e)))
                                                   others))))
               (ys (append (list 0 (/ height 2) height)
                           (apply #'append (mapcar (lambda (e) (list (nth 1 e) (/ (+ (nth 1 e) (nth 3 e)) 2.0) (nth 3 e)))
                                                   others))))
               (best-x nil) (best-y nil))
    (dolist (mine (list l (/ (+ l r) 2.0) r))
      (dolist (x xs)
        (let ((d (- x mine)))
          (when (and (< (abs d) reach) (or (null best-x) (< (abs d) (abs (car best-x)))))
            (setq best-x (cons d x))))))
    (dolist (mine (list top (/ (+ top b) 2.0) b))
      (dolist (y ys)
        (let ((d (- y mine)))
          (when (and (< (abs d) reach) (or (null best-y) (< (abs d) (abs (car best-y)))))
            (setq best-y (cons d y))))))
    (list (if best-x (car best-x) 0) (if best-y (car best-y) 0)
          (append (and best-x (list (cons 'x (cdr best-x))))
                  (and best-y (list (cons 'y (cdr best-y))))))))

(defun holtzman-align (how)
  "Align the objects selected HOW: left, center, right, top, middle or bottom.
Several are aligned with each other; one alone with the slide."
  (let* ((ks (or (holtzman--selection) (user-error "No object selected on the page")))
         (boxes (holtzman--boxes))
         (extents (mapcar (lambda (k) (cons k (holtzman--extent (cdr (assq k boxes))))) ks))
         (whole (if (cdr ks)
                    (list (apply #'min (mapcar (lambda (e) (nth 1 e)) extents))
                          (apply #'min (mapcar (lambda (e) (nth 2 e)) extents))
                          (apply #'max (mapcar (lambda (e) (nth 3 e)) extents))
                          (apply #'max (mapcar (lambda (e) (nth 4 e)) extents)))
                  (list 0 0 100 (holtzman--slide-height)))))
    (dolist (e extents)
      (pcase-let ((`(,k ,l ,top ,r ,b) e)
                  (`(,wl ,wt ,wr ,wb) whole))
        (let ((dx (pcase how
                    ("left" (- wl l)) ("right" (- wr r))
                    ("center" (- (/ (+ wl wr) 2.0) (/ (+ l r) 2.0))) (_ 0)))
              (dy (pcase how
                    ("top" (- wt top)) ("bottom" (- wb b))
                    ("middle" (- (/ (+ wt wb) 2.0) (/ (+ top b) 2.0))) (_ 0))))
          (holtzman--move-all (list k) dx dy))))
    (holtzman--draw-page)))

(defun holtzman-center-on-slide (across)
  "Put the objects selected, together, in the middle of the slide.
With ACROSS `horizontally' or `vertically', in that direction only."
  (let* ((ks (or (holtzman--selection) (user-error "No object selected on the page")))
         (boxes (holtzman--boxes))
         (extents (mapcar (lambda (k) (holtzman--extent (cdr (assq k boxes)))) ks))
         (l (apply #'min (mapcar #'car extents)))
         (top (apply #'min (mapcar #'cadr extents)))
         (r (apply #'max (mapcar #'caddr extents)))
         (b (apply #'max (mapcar #'cadddr extents)))
         (dx (if (eq across 'vertically) 0 (- 50 (/ (+ l r) 2.0))))
         (dy (if (eq across 'horizontally) 0 (- (/ (holtzman--slide-height) 2) (/ (+ top b) 2.0)))))
    (holtzman--move-all ks dx dy)
    (holtzman--draw-page)))

(defun holtzman-distribute (across)
  "Spread the objects selected evenly, ACROSS `horizontally' or `vertically'.
The first and the last stay; the gaps between them become equal."
  (let* ((ks (holtzman--selection))
         (boxes (holtzman--boxes))
         (h (eq across 'horizontally))
         (extents (sort (mapcar (lambda (k) (cons k (holtzman--extent (cdr (assq k boxes))))) ks)
                        (lambda (a b) (< (if h (nth 1 a) (nth 2 a)) (if h (nth 1 b) (nth 2 b)))))))
    (unless (cddr extents)
      (user-error "Select three objects or more to spread them"))
    (let* ((lo (lambda (e) (if h (nth 1 e) (nth 2 e))))
           (hi (lambda (e) (if h (nth 3 e) (nth 4 e))))
           (sizes (apply #'+ (mapcar (lambda (e) (- (funcall hi e) (funcall lo e))) extents)))
           (span (- (funcall hi (car (last extents))) (funcall lo (car extents))))
           (gap (/ (- span sizes) (1- (length extents))))
           (pos (funcall lo (car extents))))
      (dolist (e extents)
        (let ((d (- pos (funcall lo e))))
          (holtzman--move-all (list (car e)) (if h d 0) (if h 0 d)))
        (setq pos (+ pos (- (funcall hi e) (funcall lo e)) gap))))
    (holtzman--draw-page)))

(defun holtzman-group ()
  "Group the objects selected: a click on one of them selects them all."
  (interactive)
  (let ((ks (holtzman--selection))
        (name (format "g%d" (random 100000))))
    (unless (cdr ks)
      (user-error "Select two objects or more to group them"))
    (dolist (statement (mapcar #'holtzman--statement ks))
      (holtzman--put-option statement "tv group" name))
    (setq holtzman--format-cache nil)
    (holtzman--draw-page)))

(defun holtzman-ungroup ()
  "Ungroup the objects selected."
  (interactive)
  (dolist (statement (mapcar #'holtzman--statement (holtzman--selection)))
    (holtzman--put-option statement "tv group" nil))
  (setq holtzman--format-cache nil)
  (holtzman--draw-page))

(defun holtzman--arrange-items ()
  "The menu items that arrange the objects selected."
  (let* ((ks (holtzman--selection))
         (grouped (seq-some (lambda (k) (let ((st (nth (1- k) (holtzman--frame-statements))))
                                          (and st (holtzman--option st "tv group"))))
                            ks)))
    (cl-flet ((item (name fn &optional on)
                (vector name (lambda () (interactive) (funcall fn)) (and ks (or on t)))))
      `(("Align"
         ,(item "Left" (lambda () (holtzman-align "left")))
         ,(item "Centre" (lambda () (holtzman-align "center")))
         ,(item "Right" (lambda () (holtzman-align "right")))
         "---"
         ,(item "Top" (lambda () (holtzman-align "top")))
         ,(item "Middle" (lambda () (holtzman-align "middle")))
         ,(item "Bottom" (lambda () (holtzman-align "bottom"))))
        ("Centre on the slide"
         ,(item "Both ways" (lambda () (holtzman-center-on-slide nil)))
         ,(item "Horizontally" (lambda () (holtzman-center-on-slide 'horizontally)))
         ,(item "Vertically" (lambda () (holtzman-center-on-slide 'vertically))))
        ("Spread evenly"
         ,(item "Horizontally" (lambda () (holtzman-distribute 'horizontally)) (cddr ks))
         ,(item "Vertically" (lambda () (holtzman-distribute 'vertically)) (cddr ks)))
        ("Order"
         ,(item "Bring to front" #'holtzman-bring-to-front)
         ,(item "Send to back" #'holtzman-send-to-back))
        ("Appear" ,@(holtzman--appear-items))
        ("Rotate"
         ,(item "A quarter to the left" #'holtzman-rotate-left)
         ,(item "A quarter to the right" #'holtzman-rotate-right)
         ,(item "Upright" (lambda () (holtzman-rotate-by
                                       (- (holtzman--angle (holtzman--selected-statement))))))
         "---"
         ,(item "Flip horizontally" (lambda () (holtzman-flip 'horizontally)))
         ,(item "Flip vertically" (lambda () (holtzman-flip 'vertically))))
        ,(item "Drop shadow" #'holtzman-toggle-shadow)
        ("Opacity"
         ,@(mapcar (lambda (o) (item (format "%d%%" (* 100 o)) (lambda () (holtzman-set-opacity o))))
                   '(1 0.75 0.5 0.25)))
        ,(item "Group" #'holtzman-group (cdr ks))
        ,(item "Ungroup" #'holtzman-ungroup grouped)))))

(defun holtzman-arrange-menu (event)
  "The format bar's arrange menu, at the click EVENT."
  (interactive "e")
  (popup-menu (easy-menu-create-menu "Arrange" (holtzman--arrange-items)) event))

;;; The deck and its slides: presenting it full screen from the slide on
;;; display, skipping a slide (\begin{frame}<0>, so it makes no page), a
;;; slide's transition (beamer's \trans… commands, which viewers that
;;; know PDF transitions play), the deck's theme and colours (\usetheme,
;;; \usecolortheme); and objects that appear one step after another: a
;;; `tv appear' key on each, the steps registered by the layer's optional
;;; argument, \begin{tvlayer}[3], so that Beamer makes a page for each.

(defcustom holtzman-present-command
  "latexmk -pdf -synctex=1 -interaction=nonstopmode %s"
  "The command that makes the deck's PDF to present; %s is the root file.
It runs in the root file's folder, and the PDF is taken next to it."
  :type 'string
  :group 'tex)

(defcustom holtzman-present-viewer nil
  "The command that shows the deck's PDF full screen; nil picks one.
%f is the PDF, %p the page to start from.  Nil: pdfpc where it is
installed (a presenter view: the next slide, a clock), else Evince, which
plays transitions and animations, else zathura."
  :type '(choice (const :tag "Pick one" nil) string)
  :group 'tex)

(defun holtzman--present-viewer ()
  "The command that shows the deck's PDF full screen: the user's, or one picked."
  (or holtzman-present-viewer
      (cond ((executable-find "pdfpc") "pdfpc --page=%p %f")
            ((executable-find "evince") "evince --presentation --page-index=%p %f")
            (t "zathura --mode=presentation --page=%p %f"))))

(defconst holtzman--notes-pretex
  "\\AddToHook{class/beamer/after}{\\usepackage{pgfpages}\\setbeameroption{show notes on second screen=right}}"
  "What makes Beamer put each slide's notes on a second screen, to the right.")

(defconst holtzman-present-buffer-name "*holtzman present*"
  "The buffer of the command making the PDF to present.")

(defun holtzman-present-with-notes ()
  "Present the deck from the slide on display, the speaker notes on the laptop.
It needs pdfpc: the slides go to the projector, the notes, the next
slide and a clock to the speaker."
  (interactive)
  (unless (executable-find "pdfpc")
    (user-error "Presenting with notes needs pdfpc, which is not installed"))
  (holtzman-present t))

(defun holtzman-present (&optional notes)
  "Present the deck full screen, from the slide on display.
The deck's files are saved first (each one asked), then the PDF is made
with `holtzman-present-command' and shown with
`holtzman-present-viewer'.  With NOTES, a PDF with each slide's
notes on its right half is made beside it, ROOT-notes.pdf, and shown by
pdfpc, the notes to the speaker alone."
  (interactive)
  (unless holtzman--root
    (user-error "No Holtzman open"))
  (let* ((root holtzman--root)
         (dir (file-name-directory root))
         (base (file-name-base root))
         (pdf (concat (file-name-sans-extension root) (if notes "-notes" "") ".pdf"))
         (page (1+ (or holtzman--page 0)))
         (start (current-time))
         (default-directory dir)
         (log (get-buffer-create holtzman-present-buffer-name)))
    (save-some-buffers nil (lambda () (and buffer-file-name
                                           (file-in-directory-p buffer-file-name dir))))
    (with-current-buffer log
      (let ((inhibit-read-only t))
        (erase-buffer)))
    (message "Making the PDF to present…")
    (make-process
     :name "holtzman-present"
     :buffer log
     :command (list shell-file-name shell-command-switch
                    (if notes
                        (format "latexmk -pdf -interaction=nonstopmode -jobname=%s -usepretex=%s %s"
                                (shell-quote-argument (concat base "-notes"))
                                (shell-quote-argument holtzman--notes-pretex)
                                (shell-quote-argument (file-name-nondirectory root)))
                      (format holtzman-present-command
                              (shell-quote-argument (file-name-nondirectory root)))))
     :sentinel
     (lambda (process _event)
       (when (memq (process-status process) '(exit signal))
         (if (and (file-exists-p pdf)
                  (or (eql (process-exit-status process) 0)
                      (time-less-p start (file-attribute-modification-time
                                          (file-attributes pdf)))))
             (let ((default-directory dir))
               (message "Presenting %s from page %d" (file-name-nondirectory pdf) page)
               (start-process-shell-command
                "holtzman-viewer" nil
                (format-spec (if notes "pdfpc --notes=right --page=%p %f"
                               (holtzman--present-viewer))
                             `((?f . ,(shell-quote-argument pdf)) (?p . ,page)))))
           (message "The PDF could not be made: see the buffer %s" (buffer-name log))))))))

;;; Presenting in Emacs (F5): the slide alone, full screen, black around
;;; it, in a frame of its own (in a text terminal, the view's frame,
;;; taken whole until the end), its steps one page after another as
;;; Beamer makes them.  The source stays where it was, so a fix typed
;;; there shows on the slide at once.  The keys are a clicker's too:
;;; PageDown and PageUp, B or . for a black screen, Esc to end.

(defconst holtzman-slideshow-buffer-name "*Holtzman presenting*"
  "The buffer shown where the page was, while the slide is in its own frame.")

(defvar holtzman--slideshow-number ""
  "The digits typed while presenting: the slide to go to on RET.")

(defvar holtzman--slideshow-start nil
  "When the presentation started, as `float-time'.")

(defvar holtzman--clock-timer nil
  "The timer that moves the presenter's clock on each second.")

(defvar holtzman--presenter-where ""
  "Where the presentation is, for the presenter's header: slide and page.")

(defvar holtzman-slideshow-mode-map (make-sparse-keymap)
  "Keys of a presentation in Emacs.")

(defun holtzman--define-slideshow-keys (map)
  "Give MAP the keys of a presentation, a clicker's among them."
  (dolist (key '("<right>" "<down>" "SPC" "<next>" "n" "<mouse-1>"))
    (define-key map (kbd key) #'holtzman-next))
  (dolist (key '("<left>" "<up>" "<prior>" "p" "DEL" "<backspace>" "<mouse-3>"))
    (define-key map (kbd key) #'holtzman-previous))
  (define-key map [down-mouse-1] #'ignore)
  (define-key map [drag-mouse-1] #'ignore)
  (define-key map [down-mouse-3] #'ignore)
  (define-key map (kbd "b") #'holtzman-slideshow-black)
  (define-key map (kbd ".") #'holtzman-slideshow-black)
  (dotimes (d 10)
    (define-key map (kbd (number-to-string d)) #'holtzman-slideshow-digit))
  (define-key map (kbd "RET") #'holtzman-slideshow-return)
  (define-key map (kbd "<escape>") #'holtzman-slideshow-end)
  (define-key map (kbd "q") #'holtzman-slideshow-end)
  ;; a clicker's present button sends F5 and Esc in turn
  (define-key map (kbd "<f5>") #'ignore)
  map)

(holtzman--define-slideshow-keys holtzman-slideshow-mode-map)

(define-minor-mode holtzman-slideshow-mode
  "The keys of a presentation in Emacs, in the page's buffer while it lasts.
\\{holtzman-slideshow-mode-map}"
  :lighter nil
  :keymap holtzman-slideshow-mode-map)

(defun holtzman-slideshow ()
  "Present the deck in Emacs, full screen, from the slide on display.
In a graphical frame the slide goes to a frame of its own, full screen
where it opens (move it to the projector as any window); in a text
terminal it takes the view's frame until the end.  The arrows, Space,
PageDown and PageUp (a clicker's) go a step forward or back; B or . makes
the screen black and back; a slide's number and RET goes to it; Esc or
q ends.  The source stays where it was: what is typed there shows on the
slide at once."
  (interactive)
  (let ((page (get-buffer holtzman-buffer-name))
        (win (holtzman--window)))
    (unless (and page win (process-live-p holtzman--process))
      (user-error "No Holtzman open"))
    (when holtzman--presenting
      (user-error "Already presenting: Esc there ends it"))
    (setq holtzman--selected nil
          holtzman--also nil
          holtzman--cropping nil
          holtzman--blank nil
          holtzman--slideshow-number "")
    (if (display-graphic-p (window-frame win))
        (let* ((frame (with-selected-window win
                        (make-frame `((name . "Holtzman presenting") (fullscreen . fullboth)
                                      ;; its messages go to the speaker's frame
                                      (minibuffer . ,(minibuffer-window (window-frame win)))
                                      (background-color . "black") (menu-bar-lines . 0)
                                      (tool-bar-lines . 0) (tab-bar-lines . 0)
                                      (vertical-scroll-bars . nil) (horizontal-scroll-bars . nil)
                                      ;; a window short of a fringe on either side keeps
                                      ;; its last column free: the slide lost its right edge
                                      (left-fringe . 1) (right-fringe . 1)
                                      (internal-border-width . 0) (unsplittable . t)))))
               (shown (frame-root-window frame))
               (holder (get-buffer-create holtzman-slideshow-buffer-name)))
          (set-face-background 'fringe "black" frame)
          (with-current-buffer holder
            (holtzman-presenter-mode))
          (set-window-dedicated-p win nil)
          (set-window-buffer win holder)
          (set-window-dedicated-p win t)
          (set-window-buffer shown page)
          (set-window-dedicated-p shown t)
          (setq holtzman--presenting
                (list shown frame (lambda ()
                                    (when (window-live-p win)
                                      (set-window-dedicated-p win nil)
                                      (set-window-buffer win page)
                                      (set-window-dedicated-p win t)))))
          (select-frame-set-input-focus frame))
      (let ((config (current-window-configuration (window-frame win)))
            (ignore-window-parameters t))
        (select-window win)
        (delete-other-windows win)
        (setq holtzman--presenting
              (list win nil (lambda () (set-window-configuration config))))))
    (dolist (p '(mode-line-format header-line-format tab-line-format))
      (set-window-parameter (car holtzman--presenting) p 'none))
    (add-hook 'delete-frame-functions #'holtzman--slideshow-frame-deleted)
    (with-current-buffer page
      (holtzman-slideshow-mode 1))
    (setq holtzman--slideshow-start (float-time)
          holtzman--clock-timer (run-with-timer 1 1 #'holtzman--presenter-tick))
    (holtzman--send-size)
    (holtzman--draw-page)
    (holtzman--thumbs-schedule 0)
    (message "Presenting: PageDown and PageUp go a step, B makes the screen black, Esc ends")))

(defun holtzman-slideshow-end ()
  "End the presentation in Emacs: the slide goes back beside the source."
  (interactive)
  (pcase-let ((`(,win ,frame ,restore) holtzman--presenting))
    (setq holtzman--presenting nil
          holtzman--blank nil)
    (when (timerp holtzman--clock-timer)
      (cancel-timer holtzman--clock-timer))
    (setq holtzman--clock-timer nil)
    (remove-hook 'delete-frame-functions #'holtzman--slideshow-frame-deleted)
    (let ((page (get-buffer holtzman-buffer-name)))
      (when page
        (with-current-buffer page
          (holtzman-slideshow-mode -1))))
    (when (window-live-p win)
      (dolist (p '(mode-line-format header-line-format tab-line-format))
        (set-window-parameter win p nil)))
    (when restore
      (funcall restore))
    (when (frame-live-p frame)
      (delete-frame frame))
    (when (get-buffer holtzman-slideshow-buffer-name)
      (kill-buffer holtzman-slideshow-buffer-name))
    ;; the pages' pictures were the presenter's view's alone: TeX back to the page
    (unless (holtzman--strip-window)
      (holtzman--thumbs-stop))
    ;; the page's window is the speaker's again: its size, once Emacs has
    ;; redrawn what changed
    (run-at-time 0 nil (lambda ()
                         (holtzman--send-size)
                         (holtzman--draw-page)
                         (holtzman--strip-schedule)))))

(defun holtzman--slideshow-frame-deleted (frame)
  "End the presentation when its FRAME is closed."
  (when (and frame (eq frame (nth 1 holtzman--presenting)))
    (setf (nth 1 holtzman--presenting) nil)
    (holtzman-slideshow-end)))

(defun holtzman-slideshow-black ()
  "Make the screen black during a presentation, or show the slide again."
  (interactive)
  (setq holtzman--blank (not holtzman--blank))
  (holtzman--draw-page))

(defun holtzman-slideshow-digit ()
  "Add the digit typed to the number of the slide to go to."
  (interactive)
  (setq holtzman--slideshow-number
        (concat holtzman--slideshow-number (string last-command-event)))
  (message "Slide %s: RET goes there" holtzman--slideshow-number))

(defun holtzman-slideshow-return ()
  "Go to the slide whose number was typed; with none, a step forward.
Slides are counted as the strip shows them: the frames not skipped, a
frame a macro makes not counted."
  (interactive)
  (let ((n (string-to-number holtzman--slideshow-number)))
    (setq holtzman--slideshow-number "")
    (if (< n 1)
        (holtzman-next)
      (let* ((all (holtzman--deck-frames))
             (frames (seq-remove (lambda (f) (holtzman--frame-skipped-p (nth 0 f) (nth 1 f)))
                                 all)))
        (if (> n (length frames))
            (message "The deck has %d slides" (length frames))
          (holtzman--goto-frame (nth (1- n) frames)))
        (dolist (f all)
          (when (markerp (nth 1 f))
            (set-marker (nth 1 f) nil)))))))

;;; The presenter's view: while the slide is in its own frame, the window
;;; where the page was shows the speaker the slide on display, the next
;;; page (the next click), the slide's notes, and a clock.

(define-derived-mode holtzman-presenter-mode special-mode "Presenter"
  "The presenter's view: the slide on display, the next one, the notes, a clock."
  (setq-local cursor-type nil)
  (setq-local word-wrap t)
  (setq-local fringe-indicator-alist '((continuation nil nil)))
  (setq-local line-prefix " ")
  (setq-local wrap-prefix " ")
  (setq-local header-line-format '(:eval (holtzman--presenter-header)))
  ;; the frame is tiled at half its width while the slide's shares its
  ;; workspace, and grows back once the slide goes to the projector
  (add-hook 'window-size-change-functions #'holtzman--presenter-resized nil t))

(defun holtzman--presenter-resized (_win)
  "Draw the presenter's view again at its window's new size.
The pages' pictures are asked again when the next one's would be blurred."
  (when holtzman--presenting
    (holtzman--presenter-draw)
    (let ((win (holtzman--presenter-window))
          (th (car holtzman--thumbs)))
      (when (and win th (> (cdr (holtzman--presenter-widths win)) (nth 2 th)))
        (holtzman--thumbs-schedule)))))

(defun holtzman--presenter-window ()
  "The window of the presenter's view, if a presentation shows one."
  (let ((buf (get-buffer holtzman-slideshow-buffer-name)))
    (and buf holtzman--presenting (get-buffer-window buf t))))

(defun holtzman--presenter-widths (win)
  "The widths of the slide on display and of the next one in WIN: (NOW . NEXT)."
  (let ((w (- (window-body-width win t) (* 4 (frame-char-width (window-frame win))))))
    (cons (max 120 (round (* 0.58 w))) (max 80 (min 900 (round (* 0.38 w)))))))

(defun holtzman--presenter-header ()
  "The presenter's header: where the presentation is, the time taken, the hour."
  (let* ((secs (if holtzman--slideshow-start
                   (floor (- (float-time) holtzman--slideshow-start))
                 0))
         (clock (format "%d:%02d:%02d" (/ secs 3600) (% (/ secs 60) 60) (% secs 60))))
    (concat " " holtzman--presenter-where
            (propertize " " 'display '(space :align-to (- right 22)))
            (propertize clock 'face 'bold) "   " (format-time-string "%H:%M"))))

(defun holtzman--presenter-tick ()
  "Move the presenter's clock on."
  (let ((win (holtzman--presenter-window)))
    (when win
      (with-current-buffer (window-buffer win)
        (force-mode-line-update)))))

(defun holtzman--presenter-place ()
  "Where the presentation is: \"Slide N of M · page P of C\", or the page alone."
  (let* ((page (get-buffer holtzman-buffer-name))
         (pages (and page (buffer-local-value 'holtzman--page-text page)))
         (start (holtzman--frame-marker))
         (all (holtzman--deck-frames))
         (frames (seq-remove (lambda (f) (holtzman--frame-skipped-p (nth 0 f) (nth 1 f))) all))
         (i (and start (holtzman--frame-index frames (marker-buffer start) (marker-position start)))))
    (prog1 (concat (if i (format "Slide %d of %d" (1+ i) (length frames)) "")
                   (and i pages " · ")
                   (and pages (apply #'format "page %s of %s" (split-string pages "/" t " "))))
      (dolist (f all)
        (when (markerp (nth 1 f))
          (set-marker (nth 1 f) nil))))))

(defun holtzman--presenter-notes ()
  "The notes of the slide on display, its first \\note{…}, or nil."
  (let* ((start (holtzman--frame-marker))
         (frame (and start (holtzman--frame-at start)))
         (region (and frame (apply #'holtzman--note-region frame))))
    (and region
         (string-trim (with-current-buffer (car frame)
                        (buffer-substring-no-properties (car region) (cdr region)))))))

(defun holtzman--presenter-draw ()
  "Draw the presenter's view: the slide on display, the next page, the notes."
  (let ((win (holtzman--presenter-window)))
    (when win
      (pcase-let* ((`(,now-w . ,next-w) (holtzman--presenter-widths win))
                   (next (and holtzman--page
                              (seq-find (lambda (th) (eql (nth 1 th) (1+ holtzman--page)))
                                        holtzman--thumbs)))
                   (notes (holtzman--presenter-notes)))
        (setq holtzman--presenter-where (holtzman--presenter-place))
        (with-current-buffer (window-buffer win)
          (let ((inhibit-read-only t)
                (gap (propertize " " 'display '(space :width (20)))))
            (erase-buffer)
            (insert "\n" (propertize "Now" 'face 'shadow)
                    (propertize " " 'display `(space :align-to (,(+ now-w 40))))
                    (propertize "Next" 'face 'shadow) "\n")
            (cond
             (holtzman--blank
              (insert (propertize "(the screen is black: b shows the slide)" 'face 'shadow)))
             (holtzman--png
              (pcase-let ((`(,data ,w ,h) holtzman--png))
                (insert-image (holtzman--bordered-image data w h now-w)))))
            (insert gap)
            (cond
             (next
              (insert-image (holtzman--slide-picture (list (nth 0 next) (nth 2 next) (nth 3 next))
                                                           next-w)))
             ((and holtzman--thumbs holtzman--page
                   (not (seq-find (lambda (th) (> (nth 1 th) holtzman--page)) holtzman--thumbs)))
              (insert (propertize "The end of the deck" 'face 'shadow)))
             (t (insert (propertize "…" 'face 'shadow))))
            (insert "\n\n" (propertize "Notes" 'face 'shadow) "\n\n")
            (let ((from (point)))
              (insert (or notes (propertize "(none: the slide menu's Speaker notes adds them)" 'face 'shadow)))
              (add-face-text-property from (point) '(:height 1.4)))
            (goto-char (point-min))))))))

(defun holtzman--frame-skipped-p (buf pos)
  "Non-nil if the frame at POS of BUF is skipped: \\begin{frame}<0>."
  (with-current-buffer buf
    (save-excursion
      (goto-char pos)
      (looking-at "\\\\begin{frame}<0>"))))

(defun holtzman--toggle-skip (buf pos)
  "Skip the frame at POS of BUF, or show it again if it is skipped."
  (with-current-buffer buf
    (save-excursion
      (goto-char pos)
      (if (looking-at "\\\\begin{frame}\\(<0>\\)")
          (delete-region (match-beginning 1) (match-end 1))
        (when (looking-at "\\\\begin{frame}")
          (goto-char (match-end 0))
          (insert "<0>"))))))

(defun holtzman-skip-slide ()
  "Skip the slide on display.
It stays in the source and in the strip, not in the deck.  Done again
from the strip, it shows the slide again."
  (interactive)
  (let ((start (or (holtzman--frame-marker)
                   (user-error "This slide has no \\begin{frame} of its own in the deck"))))
    (holtzman--toggle-skip (marker-buffer start) start)
    (holtzman--strip-schedule)
    (message "Slide skipped: the strip shows it again (right click)")))

(defun holtzman-slides-skip ()
  "Skip the strip's slide at point, or show it again if it is skipped."
  (interactive)
  (let ((frame (nth (holtzman--slide-at) holtzman--strip-frames)))
    (holtzman--toggle-skip (nth 0 frame) (nth 1 frame))
    (holtzman--strip-draw)))

(defconst holtzman-transitions
  '(("None" . nil) ("Fade" . "\\transfade") ("Dissolve" . "\\transdissolve")
    ("Wipe" . "\\transwipe") ("Push" . "\\transpush") ("Cover" . "\\transcover")
    ("Split" . "\\transsplitverticalout") ("Box" . "\\transboxout") ("Glitter" . "\\transglitter"))
  "The transitions a slide can have: (NAME . BEAMER-COMMAND).")

(defun holtzman-set-transition (command)
  "Give the slide on display the transition COMMAND, as \\transfade; nil: none.
It is a line right after the frame's first."
  (pcase-let ((`(,buf ,beg ,end) (or (holtzman--frame)
                                     (user-error "No frame found in the source for this slide"))))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        ;; the slide's own: a step's has <N> after it (an object's effect,
        ;; which earlier versions wrote)
        (if (re-search-forward "^[ \t]*\\\\trans[a-z]+\\(?:\\[[^]\n]*\\]\\)?[ \t]*\n" end t)
            (replace-match (if command (concat "  " command "\n") "") t t)
          (when command
            (goto-char beg)
            (forward-line 1)
            (insert "  " command "\n")))))))

(defconst holtzman-themes
  '("default" "AnnArbor" "Antibes" "Bergen" "Berkeley" "Berlin" "Boadilla" "CambridgeUS"
    "Copenhagen" "Darmstadt" "Dresden" "Frankfurt" "Goettingen" "Hannover" "Ilmenau"
    "JuanLesPins" "Luebeck" "Madrid" "Malmoe" "Marburg" "Montpellier" "PaloAlto" "Pittsburgh"
    "Rochester" "Singapore" "Szeged" "Warsaw" "metropolis")
  "Beamer's themes, and Metropolis.")

(defconst holtzman-color-themes
  '("default" "albatross" "beaver" "beetle" "crane" "dolphin" "dove" "fly" "lily" "orchid"
    "rose" "seagull" "seahorse" "whale" "wolverine")
  "Beamer's colour themes.")

(defun holtzman--set-preamble-command (command value)
  "Make the deck's \\COMMAND{VALUE}: replace the first, or add one.
It is looked for in the root file and the files it reads; a new one goes
right before \\begin{document}."
  (let* ((root (holtzman--root-buffer))
         (buffers (cons root (mapcar (lambda (f) (or (find-buffer-visiting f) (find-file-noselect f)))
                                     (holtzman--input-files root))))
         (re (concat "^[ \t]*\\\\" command "\\(?:\\[[^]\n]*\\]\\)?{\\([^}\n]*\\)}")))
    (unless (seq-some (lambda (b)
                        (with-current-buffer b
                          (save-excursion
                            (goto-char (point-min))
                            (when (re-search-forward re nil t)
                              (replace-match value t t nil 1)
                              t))))
                      buffers)
      (with-current-buffer root
        (save-excursion
          (goto-char (point-min))
          (unless (re-search-forward "^[ \t]*\\\\begin{document}" nil t)
            (user-error "No \\begin{document} in %s" (file-name-nondirectory holtzman--root)))
          (goto-char (line-beginning-position))
          (insert (format "\\%s{%s}\n" command value)))))))

(defun holtzman-set-theme (theme)
  "Give the deck Beamer's THEME."
  (interactive (list (completing-read "Theme: " holtzman-themes nil t)))
  (holtzman--set-preamble-command "usetheme" theme))

(defun holtzman-set-color-theme (theme)
  "Give the deck Beamer's colour THEME."
  (interactive (list (completing-read "Colours: " holtzman-color-themes nil t)))
  (holtzman--set-preamble-command "usecolortheme" theme))

(defun holtzman--update-steps ()
  "Give the layer of the slide on display as many steps as its objects appear in."
  (pcase-let ((`(,buf ,beg ,end) (holtzman--frame)))
    (when buf
      (let ((steps (apply #'max 1 (mapcar (lambda (s)
                                            (let ((v (holtzman--option s "tv appear")))
                                              (if (stringp v) (string-to-number v) 1)))
                                          (holtzman--frame-statements)))))
        (with-current-buffer buf
          (save-excursion
            (goto-char beg)
            (when (re-search-forward "\\\\begin{tvlayer}\\(?:\\[[0-9]+\\]\\)?" end t)
              (replace-match (if (> steps 1) (format "\\begin{tvlayer}[%d]" steps)
                               "\\begin{tvlayer}")
                             t t))))))))

(defun holtzman-set-appear (step)
  "Make the objects selected appear at STEP of their slide: 1 with it.
Each step is a click of the presentation, a page of the deck."
  (holtzman--format
   (lambda (statement _kind)
     (holtzman--put-option statement "tv appear" (and (> step 1) (number-to-string step)))))
  (holtzman--update-steps))

(defun holtzman--appear-items ()
  "The menu items that make the objects selected appear at a step."
  (mapcar (lambda (step)
            (vector (if (= step 1) "With the slide" (format "At click %d" (1- step)))
                    (lambda () (interactive) (holtzman-set-appear step))
                    'holtzman--selected))
          '(1 2 3 4 5 6)))

;;; A slide's own background: a colour or a picture, a \tvbackground line
;;; in its frame, which the preamble block draws in Beamer's background
;;; canvas; the theme's for the other slides.

(defconst holtzman--background-regexp
  "^[ \t]*\\\\tvbackground\\(?:\\[[^]\n]*\\]\\)?{[^}\n]*}[ \t]*\n"
  "A slide's own background, its line in the frame.")

(defun holtzman--set-frame-line (re line)
  "Make the slide on display's line matching RE be LINE, or add LINE.
LINE goes right after the frame's first line; nil takes the line away."
  (pcase-let ((`(,buf ,beg ,end) (or (holtzman--frame)
                                     (user-error "No frame found in the source for this slide"))))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (if (re-search-forward re end t)
            (replace-match (if line (concat "  " line "\n") "") t t)
          (when line
            (goto-char beg)
            (forward-line 1)
            (insert "  " line "\n")))))))

(defun holtzman-set-background (color &optional picture)
  "Give the slide on display the background COLOR, an xcolor expression.
With PICTURE, a file, that picture stretched over the slide instead.
Neither: the theme's background again."
  (holtzman--frame-marker)
  (when (or color picture)
    (holtzman--ensure-preamble))
  (holtzman--set-frame-line
   holtzman--background-regexp
   (cond (picture (format "\\tvbackground[picture]{%s}"
                          (holtzman--image-path (expand-file-name picture))))
         (color (format "\\tvbackground{%s}" color)))))

(defun holtzman-background-colour ()
  "Pick the slide's background colour in the format bar's palette."
  (interactive)
  (setq holtzman--palette 'background
        holtzman--format-cache nil)
  (force-mode-line-update t))

(defun holtzman-background-picture (file)
  "Stretch the picture FILE over the slide on display, as its background."
  (interactive
   (list (read-file-name "Background picture: " nil nil t nil
                         (lambda (f) (or (file-directory-p f)
                                         (string-match-p holtzman--image-regexp (downcase f)))))))
  (holtzman-set-background nil file))

(defun holtzman--background-items ()
  "The menu items that give the slide on display its background."
  '(["The theme's" (lambda () (interactive) (holtzman-set-background nil)) t]
    ["A colour…" holtzman-background-colour t]
    ["A picture…" holtzman-background-picture t]))

;;; Speaker notes, as under a Google Slides slide: a window under the page
;;; shows the slide's \note{…}, and what is typed there goes into it (a
;;; \note is made before \end{frame} at the first letter).  Beamer leaves
;;; notes out of the slides; presenting with notes shows them to the
;;; speaker alone (`holtzman-present-with-notes').

(defconst holtzman-notes-buffer-name "*Speaker notes*"
  "The buffer of the slide's speaker notes.")

(defvar-local holtzman--notes-target nil
  "The frame whose notes this buffer holds: a marker at its \\begin{frame}.")

(defun holtzman--note-region (buf beg end)
  "Where the text of the first \\note{…} between BEG and END of BUF is.
Returns (FROM . TO), or nil."
  (with-current-buffer buf
    (save-excursion
      (goto-char beg)
      (when (re-search-forward "\\\\note[ \t]*{" end t)
        (let ((close (holtzman--group-end (1- (point)) ?\{ ?\})))
          (and close (<= close end) (cons (point) (1- close))))))))

(defun holtzman--frame-at (start)
  "The frame whose \\begin{frame} is at the marker START: (BUFFER BEG END)."
  (let ((buf (marker-buffer start)))
    (when buf
      (with-current-buffer buf
        (save-excursion
          (goto-char start)
          (when (and (looking-at "\\\\begin{frame}")
                     (re-search-forward "^[ \t]*\\\\end{frame}" nil t))
            (list buf (marker-position start) (point))))))))

(define-derived-mode holtzman-notes-mode text-mode "Notes"
  "The speaker notes of the slide on display.
What is typed goes into the slide's \\note{…} in the source at once."
  (setq-local mode-line-format nil)
  (setq-local header-line-format
              (propertize " Speaker notes: they go into the slide's \\note, for you alone"
                          'face 'shadow))
  (add-hook 'after-change-functions #'holtzman--notes-changed nil t))

(defun holtzman--notes-changed (&rest _)
  "Put the notes typed into the \\note of the slide they belong to.
As with the text typed on the slide, the source's change hooks run, so
that the client sends Holtzman the change."
  (let ((text (buffer-substring-no-properties (point-min) (point-max)))
        (frame (and holtzman--notes-target
                    (holtzman--frame-at holtzman--notes-target)))
        (inhibit-modification-hooks nil))
    (when frame
      (pcase-let ((`(,buf ,beg ,end) frame))
        (with-current-buffer buf
          (save-excursion
            (let ((region (holtzman--note-region buf beg end)))
              (cond
               (region
                (unless (equal text (buffer-substring-no-properties (car region) (cdr region)))
                  (goto-char (car region))
                  (delete-region (car region) (cdr region))
                  (insert text)))
               ((not (string-empty-p text))
                (goto-char end)
                (goto-char (line-beginning-position))
                (insert "  \\note{" text "}\n"))))))))))

(defun holtzman--notes-window ()
  "The window showing the speaker notes, or nil."
  (let ((buf (get-buffer holtzman-notes-buffer-name)))
    (and buf (get-buffer-window buf t))))

(defun holtzman--notes-refresh ()
  "Show the notes of the slide on display in the notes window, if it is open.
Nothing changes while they are the same slide's."
  (let* ((win (holtzman--notes-window))
         (start (and win (holtzman--frame-marker))))
    (when win
      (with-current-buffer (window-buffer win)
        (unless (and holtzman--notes-target start
                     (eq (marker-buffer holtzman--notes-target) (marker-buffer start))
                     (= holtzman--notes-target start))
          (let ((frame (and start (holtzman--frame-at start)))
                (inhibit-modification-hooks t))
            (setq holtzman--notes-target (and frame (copy-marker start)))
            (erase-buffer)
            (when frame
              (let ((region (apply #'holtzman--note-region frame)))
                (when region
                  (insert (with-current-buffer (car frame)
                            (buffer-substring-no-properties (car region) (cdr region)))))))
            (goto-char (point-max))
            (setq buffer-read-only (not frame))))))))

(defun holtzman-notes ()
  "Open the speaker notes of the slide on display under it, or close them."
  (interactive)
  (let ((win (holtzman--notes-window)))
    (if win
        (delete-window win)
      (let ((page (or (holtzman--window) (user-error "No Holtzman open")))
            (buf (get-buffer-create holtzman-notes-buffer-name)))
        (with-current-buffer buf
          (unless (derived-mode-p 'holtzman-notes-mode)
            (holtzman-notes-mode))
          (setq holtzman--notes-target nil))
        (let ((notes (split-window page (- (* 6 (frame-char-height (window-frame page)))) 'below t)))
          (set-window-buffer notes buf)
          (set-window-dedicated-p notes t)
          (holtzman--notes-refresh)
          (select-window notes))))))

;;; More of Google Slides: selecting every object, replacing a picture,
;;; the slide's size.

(defun holtzman-select-all ()
  "Select every object of the slide on display."
  (interactive)
  (holtzman--select (mapcar #'car (holtzman--boxes)))
  (holtzman--draw-page))

(defun holtzman-replace-picture (file)
  "Put the picture FILE in the place of the picture selected.
Its size and crop are kept."
  (interactive
   (list (read-file-name "Replace with: " nil nil t nil
                         (lambda (f) (or (file-directory-p f)
                                         (string-match-p holtzman--image-regexp (downcase f)))))))
  (let ((statement (holtzman--selected-statement))
        (path (holtzman--image-path (expand-file-name file))))
    (unless (eq (holtzman--kind statement) 'picture)
      (user-error "Only a picture can be replaced"))
    (pcase-let ((`(,buf ,beg ,end) statement))
      (with-current-buffer buf
        (save-excursion
          (goto-char beg)
          (when (re-search-forward "\\\\includegraphics\\(?:\\[[^]]*\\]\\)?{\\([^}]+\\)}" end t)
            (replace-match path t t nil 1)))))
    (holtzman--draw-page)))

(defconst holtzman-aspect-ratios
  '(("16:9" . "169") ("16:10" . "1610") ("4:3" . "43") ("3:2" . "32") ("5:4" . "54")
    ("14:9" . "149") ("A4" . "141"))
  "The slide sizes Beamer offers: (NAME . ASPECTRATIO).")

(defun holtzman-set-aspect-ratio (ratio)
  "Make the deck's slides RATIO wide for their height, Beamer's aspectratio.
RATIO is as \"169\".  What is placed with the mouse keeps its share of the width."
  (with-current-buffer (holtzman--root-buffer)
    (save-excursion
      (goto-char (point-min))
      (unless (re-search-forward "^[ \t]*\\\\documentclass\\(\\[\\([^]]*\\)\\]\\)?[ \t]*{beamer}" nil t)
        (user-error "No \\documentclass{beamer} in %s" (file-name-nondirectory holtzman--root)))
      (let ((options (match-string 2))
            (from (match-beginning 2))
            (to (match-end 2))
            (new (format "aspectratio=%s" ratio)))
        (if (null options)
            (progn (goto-char (match-beginning 0))
                   (search-forward "\\documentclass")
                   (insert "[" new "]"))
          (delete-region from to)
          (goto-char from)
          (insert (if (string-match-p "aspectratio=[0-9]+" options)
                      (replace-regexp-in-string "aspectratio=[0-9]+" new options t t)
                    (concat options "," new))))))))

(defun holtzman--deck-items ()
  "The menu items about the deck: transition, theme, colours, presenting."
  `(("Transition"
     ,@(mapcar (lambda (tr) (vector (car tr) (lambda () (interactive) (holtzman-set-transition (cdr tr))) t))
               holtzman-transitions))
    ("Theme"
     ,@(mapcar (lambda (th) (vector th (lambda () (interactive) (holtzman-set-theme th)) t))
               holtzman-themes))
    ("Colours"
     ,@(mapcar (lambda (th) (vector th (lambda () (interactive) (holtzman-set-color-theme th)) t))
               holtzman-color-themes))
    ("Background" ,@(holtzman--background-items))
    ("Slide size"
     ,@(mapcar (lambda (r) (vector (car r) (lambda () (interactive) (holtzman-set-aspect-ratio (cdr r))) t))
               holtzman-aspect-ratios))
    ["Speaker notes" holtzman-notes t]
    ["Skip this slide" holtzman-skip-slide t]
    "---"
    ["Present from this slide" holtzman-slideshow t]
    ["Present as a PDF, in a viewer" holtzman-present t]
    ["Present with speaker notes" holtzman-present-with-notes (executable-find "pdfpc")]))

(defun holtzman-slides-context-menu (event)
  "The menu of the strip's slide right-clicked in EVENT."
  (interactive "e")
  (let* ((posn (event-start event))
         (pos (posn-point posn))
         (i (and pos (get-text-property pos 'holtzman-slide (window-buffer (posn-window posn))))))
    (when i
      (select-window (posn-window posn))
      (holtzman--strip-goto i)
      (let* ((frame (nth i holtzman--strip-frames))
             (skipped (holtzman--frame-skipped-p (nth 0 frame) (nth 1 frame))))
        (popup-menu
         (easy-menu-create-menu
          "Slide"
          `(["Show it" holtzman-slides-show (not ,skipped)]
            [,(if skipped "Show it again in the deck" "Skip it") holtzman-slides-skip t]
            ["Duplicate" holtzman-slides-duplicate t]
            ["Delete" holtzman-slides-delete t]
            ("New slide after it"
             ,@(holtzman--layout-items #'holtzman-slides-new))
            "---"
            ["Move up" holtzman-slides-move-up t]
            ["Move down" holtzman-slides-move-down t]))
         event)))))

;;; Cropping a picture, as Google Slides does: in crop mode its handles
;;; cut its sides, the picture keeping its size and place, a dashed outline
;;; showing all of it.  The crop is \tvcrop{L}{B}{R}{T}{…} around its
;;; \includegraphics, in fractions of the picture: a TikZ clip, defined in
;;; the preamble block (graphicx's and adjustbox's clip made Holtzman die).  And tables: a tabular in a node, its cells
;;; typed in the box a double click opens.

(defconst holtzman--crop-regexp
  "\\\\tvcrop{\\([0-9.]+\\)}{\\([0-9.]+\\)}{\\([0-9.]+\\)}{\\([0-9.]+\\)}{"
  "A picture's crop in its node: the start of the \\tvcrop around it.")

(defun holtzman--crop (statement)
  "How STATEMENT's picture is cropped: (LEFT BOTTOM RIGHT TOP), fractions of it."
  (pcase-let ((`(,buf ,beg ,end) statement))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (if (re-search-forward holtzman--crop-regexp end t)
            (mapcar (lambda (i) (string-to-number (match-string i))) '(1 2 3 4))
          (list 0 0 0 0))))))

(defun holtzman--set-crop (statement crop)
  "Crop STATEMENT's picture by CROP, (LEFT BOTTOM RIGHT TOP); all zero: uncropped."
  (pcase-let ((`(,buf ,beg ,end) statement)
              (zero (seq-every-p (lambda (v) (< v 0.0005)) crop))
              (text (apply #'format "\\tvcrop{%s}{%s}{%s}{%s}{"
                           ;; to a hundredth of the picture
                           (mapcar (lambda (v) (format "%g" (/ (round (* 100 (max 0 v))) 100.0)))
                                   crop))))
    (with-current-buffer buf
      (save-excursion
        (goto-char beg)
        (cond
         ((re-search-forward holtzman--crop-regexp end t)
          (if (not zero)
              (unless (equal (match-string 0) text)
                (replace-match text t t))
            (let* ((from (match-beginning 0))
                   (open (1- (match-end 0)))
                   (close (holtzman--group-end open ?\{ ?\})))
              (when close
                (delete-region (1- close) close)
                (delete-region from (1+ open))))))
         ((and (not zero) (re-search-forward "\\\\includegraphics" end t))
          (let ((from (match-beginning 0)))
            (when (looking-at "[ \t]*\\[")
              (goto-char (holtzman--group-end (1- (match-end 0)) ?\[ ?\])))
            (when (looking-at "[ \t]*{")
              (goto-char (holtzman--group-end (1- (match-end 0)) ?\{ ?\}))
              (insert "}")
              (goto-char from)
              (insert text)))))))))

(defun holtzman--cropped (box crop handle mx my)
  "BOX, the part shown of a picture cropped by CROP, its HANDLE dragged to MX MY.
Returns (BOX . CROP): the picture keeps its size and place, the side
dragged shows more or less of it, a twentieth of it at least."
  (pcase-let* ((`(,_ ,_ ,w ,h ,a ,kind) box)
               (`(,l ,b ,r ,top) crop)
               (fw (/ w (max 0.05 (- 1 l r))))
               (fh (/ h (max 0.05 (- 1 b top))))
               (left (- (- (/ w 2.0)) (* l fw)))
               (upper (- (- (/ h 2.0)) (* top fh)))
               (p (holtzman--local box mx my)))
    (when (memq handle '(nw w sw))
      (setq l (min (max 0 (/ (- (car p) left) fw)) (- 1 r 0.05))))
    (when (memq handle '(ne e se))
      (setq r (min (max 0 (/ (- (+ left fw) (car p)) fw)) (- 1 l 0.05))))
    (when (memq handle '(nw n ne))
      (setq top (min (max 0 (/ (- (cdr p) upper) fh)) (- 1 b 0.05))))
    (when (memq handle '(sw s se))
      (setq b (min (max 0 (/ (- (+ upper fh) (cdr p)) fh)) (- 1 top 0.05))))
    (let* ((x0 (+ left (* l fw))) (x1 (- (+ left fw) (* r fw)))
           (y0 (+ upper (* top fh))) (y1 (- (+ upper fh) (* b fh)))
           (c (holtzman--global box (/ (+ x0 x1) 2.0) (/ (+ y0 y1) 2.0)))
           (nw (- x1 x0)) (nh (- y1 y0)))
      (cons (list (- (car c) (/ nw 2.0)) (- (cdr c) (/ nh 2.0)) nw nh a kind)
            (list l b r top)))))

(defun holtzman--crop-ghost (box crop)
  "The corners of all of the picture BOX shows a part of, cropped by CROP.
On the slide, as BOX is turned."
  (pcase-let* ((`(,_ ,_ ,w ,h) box)
               (`(,l ,b ,r ,top) crop)
               (fw (/ w (max 0.05 (- 1 l r))))
               (fh (/ h (max 0.05 (- 1 b top))))
               (left (- (- (/ w 2.0)) (* l fw)))
               (upper (- (- (/ h 2.0)) (* top fh))))
    (mapcar (lambda (c) (holtzman--global box (car c) (cdr c)))
            (list (cons left upper) (cons (+ left fw) upper)
                  (cons (+ left fw) (+ upper fh)) (cons left (+ upper fh))))))

(defun holtzman-crop ()
  "Crop the picture selected with its handles, or end cropping it."
  (interactive)
  (let ((statement (holtzman--selected-statement)))
    (unless (eq (holtzman--kind statement) 'picture)
      (user-error "Only a picture can be cropped"))
    (setq holtzman--cropping (and (not (eql holtzman--cropping holtzman--selected))
                                        holtzman--selected)
          holtzman--format-cache nil)
    (holtzman--draw-page)
    (when holtzman--cropping
      (message "Drag the handles to crop; Esc or a click elsewhere when done"))))

(defun holtzman-uncrop ()
  "Show all of the picture selected again."
  (interactive)
  (holtzman--format
   (lambda (statement kind)
     (when (eq kind 'picture)
       (holtzman--set-crop statement '(0 0 0 0))))))

(defun holtzman-insert-table (rows columns)
  "Put a table of ROWS by COLUMNS on the slide where it was last pressed.
Its cells are LaTeX: a double click opens them for typing."
  (let* ((place (holtzman--place))
         (row (concat (string-join (make-list columns "Cell") " & ") " \\\\ \\hline")))
    (holtzman--insert-object
     (format "\\node[tv] at (%s,%s) {\\begin{tabular}{|%s|}\\hline %s\\end{tabular}};"
             (holtzman--number (car place)) (holtzman--number (cdr place))
             (string-join (make-list columns "l") "|")
             (string-join (make-list rows row) " ")))
    (holtzman--draw-page)))

(defun holtzman--table-items ()
  "The menu items that put a table on the slide."
  (mapcar (lambda (size)
            (vector (format "%d × %d" (car size) (cdr size))
                    (lambda () (interactive) (holtzman-insert-table (car size) (cdr size)))
                    t))
          '((2 . 2) (2 . 3) (3 . 2) (3 . 3) (3 . 4) (4 . 3) (4 . 4) (5 . 3))))


;;; The slide strip, as Google Slides has on the left: the deck's frames in
;;; order, in the files it \inputs too, each with a small picture of its
;;; page and its title, the one on display marked.  It moves, copies and
;;; deletes whole frames in the source, and adds new ones from layouts.
;;; Holtzman writes the small pictures (its `thumbnails' command), and
;;; typesets to the document's end while the strip is open, so that every
;;; slide has one.

(defconst holtzman-slides-buffer-name "*Holtzman slides*"
  "The buffer of the slide strip.")

(defcustom holtzman-layouts
  '(("Title and text" . "\\begin{frame}{Title}\n  Text\n\\end{frame}\n")
    ("Title and bullets"
     . "\\begin{frame}{Title}\n  \\begin{itemize}\n  \\item Text\n  \\end{itemize}\n\\end{frame}\n")
    ("Two columns"
     . "\\begin{frame}{Title}\n  \\begin{columns}[T]\n    \\begin{column}{0.48\\textwidth}\n      Text\n    \\end{column}\n    \\begin{column}{0.48\\textwidth}\n    \\end{column}\n  \\end{columns}\n\\end{frame}\n")
    ("Title only" . "\\begin{frame}{Title}\n\\end{frame}\n")
    ("Section title" . "\\begin{frame}\n  \\centering\\Large Title\n\\end{frame}\n")
    ("Blank" . "\\begin{frame}[plain]\n\\end{frame}\n"))
  "The layouts of a new slide: (NAME . FRAME), FRAME a beamer frame's source.
Its first \"Title\", or else \"Text\", is selected for typing over."
  :type '(alist :key-type string :value-type string)
  :group 'tex)

(defface holtzman-current-slide
  '((t :inherit highlight :extend t))
  "The slide on display, in the slide strip."
  :group 'tex)

(defun holtzman--strip-window ()
  "The window of the slide strip, if any."
  (get-buffer-window holtzman-slides-buffer-name t))

(defun holtzman--input-target (name)
  "The file \\input{NAME} reads, relative to the document's folder, or nil."
  (let ((file (expand-file-name name (file-name-directory holtzman--root))))
    (seq-find (lambda (f) (and (file-exists-p f) (not (file-directory-p f))))
              (list (concat file ".tex") file))))

(defun holtzman--frame-title (beg end)
  "The title of the frame from BEG to END of this buffer, as plain text."
  (save-excursion
    (goto-char beg)
    (re-search-forward "\\\\begin{frame}" end t)
    (while (looking-at "[ \t]*\\(<[^>\n]*>\\|\\[\\)")
      (goto-char (if (equal (match-string 1) "[")
                     (or (holtzman--group-end (1- (match-end 0)) ?\[ ?\]) end)
                   (match-end 0))))
    (let ((title
           (cond ((looking-at "[ \t]*{")
                  (let ((from (match-end 0)))
                    (buffer-substring-no-properties
                     from (1- (or (holtzman--group-end (1- from) ?\{ ?\}) (1+ from))))))
                 ((re-search-forward "\\\\frametitle\\(?:<[^>]*>\\)?\\(?:\\[[^]]*\\]\\)?{" end t)
                  (let ((from (point)))
                    (buffer-substring-no-properties
                     from (1- (or (holtzman--group-end (1- from) ?\{ ?\}) (1+ from)))))))))
      (string-trim
       (replace-regexp-in-string
        "[ \t\n]+" " "
        (replace-regexp-in-string
         "\\\\[a-zA-Z@]+\\*?\\|[{}$~\\\\]" " " (or title "")))))))

(defun holtzman--group-end (pos open close)
  "After the CLOSE that ends the group OPEN at POS, or nil."
  (save-excursion
    (goto-char pos)
    (let ((depth 0) end)
      (while (and (not end) (not (eobp)))
        (let ((c (char-after)))
          (cond ((eq c ?\\) (forward-char 1))
                ((eq c open) (setq depth (1+ depth)))
                ((and (eq c close) (= (setq depth (1- depth)) 0))
                 (setq end (1+ (point))))))
        (forward-char 1))
      end)))

(defvar holtzman--frames-read nil
  "The buffers `holtzman--frames-of' read, while it reads them.")

(defvar holtzman--frames-cache nil
  "The deck's frames last read: ((ROOT . ((BUFFER . TICK) …)) . FRAMES).
Kept while no buffer read for them has changed its text: the strip is
drawn again at each page turned and each set of pictures, and a course
has some 600 frames in twenty files.")

(defun holtzman--frames-of (buf depth)
  "The frames of BUF and of the files it reads, in order.
Each is (BUFFER BEG END TITLE); DEPTH counts the \\input files read to
get to BUF."
  (push buf holtzman--frames-read)
  (with-current-buffer buf
    (save-restriction
      (widen)
      (save-excursion
        (goto-char (point-min))
        ;; the slides are after \begin{document}: the frames before it, and in
        ;; the files read there, are macros' (\AtBeginSection); a file with one
        ;; of its own (docmute's decks in a course) also starts after it
        (re-search-forward "^[ \t]*\\\\begin{document}" nil t)
        (let (frames)
          ;; a file read by \input, \include or a command of the deck's own
          ;; (\deck{chapter}): a command alone on its line naming a .tex file
          (while (re-search-forward
                  "^[ \t]*\\\\\\(?:\\(begin{frame}\\)\\|[a-zA-Z]+\\*?{\\([^{}\n]+\\)}[ \t]*\\(?:%.*\\)?$\\)" nil t)
            (if (match-beginning 1)
                (let ((beg (match-beginning 0)))
                  (when (re-search-forward "\\\\end{frame}" nil t)
                    (push (list buf beg (point) (holtzman--frame-title beg (point)))
                          frames)))
              (let ((file (holtzman--input-target (match-string 2))))
                (when (and file (< depth 5) (string-suffix-p ".tex" file))
                  (dolist (frame (holtzman--frames-of
                                  (or (find-buffer-visiting file) (find-file-noselect file))
                                  (1+ depth)))
                    (push frame frames))))))
          (nreverse frames))))))

(defun holtzman--deck-frames ()
  "The deck's frames, in order: ((BUFFER BEG END TITLE) …).
Read again only when a file they come from has changed (a new list each
time: callers may change it)."
  (when holtzman--root
    (let ((cached holtzman--frames-cache))
      (if (and cached (equal (car (car cached)) holtzman--root)
               (seq-every-p (lambda (b) (and (buffer-live-p (car b))
                                             (= (buffer-chars-modified-tick (car b)) (cdr b))))
                            (cdr (car cached))))
          (copy-tree (cdr cached))
        (let* ((holtzman--frames-read nil)
               (frames (holtzman--frames-of (holtzman--root-buffer) 0)))
          (setq holtzman--frames-cache
                (cons (cons holtzman--root
                            (mapcar (lambda (b) (cons b (buffer-chars-modified-tick b)))
                                    (delete-dups holtzman--frames-read)))
                      (copy-tree frames)))
          frames)))))

(defun holtzman--frame-index (frames buf pos)
  "The index in FRAMES of the frame of BUF that holds POS, or nil.
A page from no frame of the strip (one a macro makes) holds none."
  (seq-position frames nil (lambda (frame _)
                             (and (eq (nth 0 frame) buf)
                                  (<= (nth 1 frame) pos (nth 2 frame))))))

(defun holtzman--frame-pictures (frames)
  "The strip's picture of each of FRAMES: a vector of (FILE WIDTH HEIGHT) or nil.
A frame with overlays has a page for each: the last one, the frame whole.
Each file's pages are taken in the order of their lines, and its frames
in theirs, in one pass: a course has some 600 of each."
  (let ((pictures (make-vector (length frames) nil))
        (pages (make-vector (length frames) nil))
        (root-dir (file-name-directory holtzman--root))
        (by-buffer (make-hash-table :test #'eq))
        (frames-of (make-hash-table :test #'eq))
        (i 0))
    ;; each file's frames, in order, with their index
    (dolist (frame frames)
      (push (cons i frame) (gethash (nth 0 frame) frames-of))
      (setq i (1+ i)))
    ;; each file's pages, in Holtzman's order (the page's, so the last page
    ;; of a frame comes last), with their line
    (let ((n 0))
      (dolist (thumb holtzman--thumbs)
        (pcase-let ((`(,file ,page ,w ,h ,source ,line) thumb))
          (when source
            (let ((buf (find-buffer-visiting (expand-file-name source root-dir))))
              (when buf
                (push (list line (or page n) (list file w h)) (gethash buf by-buffer))))))
        (setq n (1+ n))))
    (maphash
     (lambda (buf thumbs)
       (let ((fs (nreverse (gethash buf frames-of)))
             (thumbs (sort (nreverse thumbs)
                           (lambda (a b) (or (< (car a) (car b))
                                             (and (= (car a) (car b)) (< (nth 1 a) (nth 1 b))))))))
         (when fs
           (with-current-buffer buf
             (save-restriction
               (widen)
               (save-excursion
                 (goto-char (point-min))
                 (let ((at 1))
                   (dolist (thumb thumbs)
                     (forward-line (- (car thumb) at))
                     (setq at (car thumb))
                     (let ((pos (point)))
                       ;; the frames that end before POS are behind every later page
                       (while (and fs (< (nth 3 (car fs)) pos))
                         (setq fs (cdr fs)))
                       ;; the frame's last page is the frame whole
                       (when (and fs (<= (nth 2 (car fs)) pos)
                                  (> (nth 1 thumb) (or (aref pages (car (car fs))) -1))
                                  (file-readable-p (car (nth 2 thumb))))
                         (aset pages (car (car fs)) (nth 1 thumb))
                         (aset pictures (car (car fs)) (nth 2 thumb))))))))))))
     by-buffer)
    pictures))

(defvar holtzman--pictures (make-hash-table :test #'equal)
  "The strip's images made: (FILE WIDTH HEIGHT MAX) to (MTIME . IMAGE).
A picture Holtzman has not written again keeps its image, already drawn.")

(defun holtzman--slide-picture (picture &optional max)
  "The strip's image of PICTURE, (FILE WIDTH HEIGHT), in a thin grey border.
One wider than MAX pixels is drawn MAX wide (the presenter's view asks
for larger pictures than the strip's).  The file is linked, not read,
and its image kept until Holtzman writes the file again."
  (pcase-let* ((`(,file ,w ,h) picture)
               (key (list file w h max))
               (mtime (file-attribute-modification-time (file-attributes file)))
               (known (gethash key holtzman--pictures)))
    (if (and known (equal (car known) mtime))
        (cdr known)
      (when known
        (image-flush (cdr known) t))
      (let ((image (holtzman--bordered-image nil w h max file)))
        (puthash key (cons mtime image) holtzman--pictures)
        image))))

(defun holtzman--forget-pictures ()
  "Forget the strip's images (their folder is gone)."
  (maphash (lambda (_ known) (image-flush (cdr known) t)) holtzman--pictures)
  (clrhash holtzman--pictures))

(defun holtzman--bordered-image (data w0 h0 &optional max file)
  "An image of the PNG DATA, W0 x H0, in a thin grey border, at most MAX wide.
With FILE (DATA nil), the PNG in FILE, linked."
  (let* ((w (if (and max (> w0 max)) max w0))
         (h (if (and max (> w0 max)) (round (* h0 (/ (float max) w0))) h0)))
    (if (not (image-type-available-p 'svg))
        (if file
            (create-image file 'png nil :scale (/ (float w) w0) :margin 2)
          (create-image data 'png t :scale (/ (float w) w0) :margin 2))
      (let ((svg (svg-create (+ w 2) (+ h 2))))
        (if file
            (svg-embed-base-uri-image svg (file-name-nondirectory file) :x 1 :y 1 :width w :height h)
          (svg-embed svg data "image/png" t :x 1 :y 1 :width w :height h))
        (svg-rectangle svg 0.5 0.5 (+ w 1) (+ h 1) :fill "none" :stroke "#9aa0a6" :stroke-width 1)
        (apply #'svg-image svg :scale 1.0 :margin 2 (and file (list :base-uri file)))))))

(defun holtzman--strip-draw ()
  "Draw the slide strip again: the frames, their pictures, the one on display."
  (setq holtzman--strip-timer nil)
  (let ((buf (get-buffer holtzman-slides-buffer-name))
        (win (holtzman--strip-window)))
    (when (and buf holtzman--root)
      (let* ((frames (holtzman--deck-frames))
             (pictures (holtzman--frame-pictures frames))
             (current (holtzman--frame-marker))
             (images (and win (display-images-p (window-frame win))))
             (n 0)
             here)
        (dolist (frame holtzman--strip-frames)
          (set-marker (nth 1 frame) nil))
        (setq holtzman--strip-frames
              (mapcar (lambda (f)
                        (list (nth 0 f)
                              (with-current-buffer (nth 0 f) (copy-marker (nth 1 f)))
                              (nth 2 f) (nth 3 f)))
                      frames))
        (with-current-buffer buf
          (let ((inhibit-read-only t)
                (line (and win (with-selected-window win (line-number-at-pos)))))
            (erase-buffer)
            (dolist (frame holtzman--strip-frames)
              (let ((start (point))
                    (picture (aref pictures n))
                    (on (and current (eq (marker-buffer current) (nth 0 frame))
                             (= (marker-position current) (marker-position (nth 1 frame))))))
                (insert (propertize (format "%3d " (1+ n)) 'face 'shadow))
                (if (and images picture)
                    (progn
                      (insert-image (holtzman--slide-picture
                                     picture (and win (holtzman--strip-picture-width win))))
                      (insert "\n    "))
                  (unless images (insert " ")))
                (insert (let ((title (nth 3 frame)))
                          (if (string-empty-p title) "(no title)" title))
                        (if (holtzman--frame-skipped-p (nth 0 frame) (nth 1 frame))
                            (propertize " (skipped)" 'face 'shadow)
                          "")
                        "\n")
                (put-text-property start (point) 'holtzman-slide n)
                (when on
                  (add-face-text-property start (point) 'holtzman-current-slide)
                  (setq here start))
                (setq n (1+ n))))
            (cond
             (here
              (goto-char here)
              (when win
                (set-window-point win here)
                (unless (pos-visible-in-window-p here win)
                  (with-selected-window win (recenter)))))
             (line
              (goto-char (point-min))
              (forward-line (1- line))))))))))

(defun holtzman--strip-schedule ()
  "Draw the slide strip again soon, if it is open."
  (when (and (holtzman--strip-window) (not (timerp holtzman--strip-timer)))
    (setq holtzman--strip-timer (run-with-timer 0.3 nil #'holtzman--strip-draw))))

(defun holtzman--strip-picture-width (win)
  "The width of the strip's pictures in its window WIN, in pixels."
  (max 60 (min 260 (- (window-body-width win t) (* 6 (frame-char-width (window-frame win)))))))

(defun holtzman--thumbs-width ()
  "The width every page's picture is wanted at, or nil when none is wanted.
The strip's, or the next slide's in the presenter's view, the larger."
  (let* ((strip (holtzman--strip-window))
         (presenter (holtzman--presenter-window))
         (widths (delq nil (list (and strip (display-images-p (window-frame strip))
                                      (holtzman--strip-picture-width strip))
                                 (and presenter (cdr (holtzman--presenter-widths presenter)))))))
    (and widths (apply #'max widths))))

(defun holtzman--thumbs-request ()
  "Ask Holtzman for the strip's pictures, every page's, at the strip's width.
While presenting, at the width of the next slide's picture too."
  (setq holtzman--thumbs-timer nil)
  (let ((width (holtzman--thumbs-width)))
    (when (and width (process-live-p holtzman--process)
               (not (and holtzman--thumbs-pending
                         (< (- (float-time) holtzman--thumbs-pending) 10))))
      (unless (and holtzman--thumbs-dir (file-directory-p holtzman--thumbs-dir))
        (setq holtzman--thumbs-dir (make-temp-file "holtzman-slides" t)))
      (setq holtzman--thumbs-new nil
            holtzman--thumbs-pending (float-time))
      (holtzman--send 'thumbnails holtzman--thumbs-dir width width))))

(defun holtzman--thumbs-schedule (&optional delay)
  "Ask for the strip's pictures again after DELAY seconds (1) of quiet."
  (when (or (holtzman--strip-window) (holtzman--presenter-window))
    (when (timerp holtzman--thumbs-timer)
      (cancel-timer holtzman--thumbs-timer))
    (setq holtzman--thumbs-timer
          (run-with-timer (or delay 1.0) nil #'holtzman--thumbs-request))))

(defun holtzman--thumbs-done (_count finished)
  "Holtzman sent the strip's pictures: draw them.
If TeX is not FINISHED, ask again."
  (setq holtzman--thumbs (nreverse holtzman--thumbs-new)
        holtzman--thumbs-new nil
        holtzman--thumbs-pending nil)
  (holtzman--strip-draw)
  (holtzman--presenter-draw)
  (unless finished
    (holtzman--thumbs-schedule 1.0)))

(defun holtzman--thumbs-stop ()
  "Stop the strip's pictures: TeX goes back to typesetting what is on display."
  (when (timerp holtzman--thumbs-timer)
    (cancel-timer holtzman--thumbs-timer))
  (when (timerp holtzman--strip-timer)
    (cancel-timer holtzman--strip-timer))
  (when (process-live-p holtzman--process)
    (holtzman--send 'thumbnails "" 0 0))
  (when (and holtzman--thumbs-dir (file-directory-p holtzman--thumbs-dir))
    (delete-directory holtzman--thumbs-dir t))
  (holtzman--forget-pictures)
  (dolist (frame holtzman--strip-frames)
    (set-marker (nth 1 frame) nil))
  (setq holtzman--thumbs-dir nil
        holtzman--thumbs nil
        holtzman--thumbs-new nil
        holtzman--thumbs-pending nil
        holtzman--thumbs-timer nil
        holtzman--strip-timer nil
        holtzman--strip-frames nil))

(defun holtzman--strip-gone ()
  "Stop the strip's pictures when its window is gone, however it went.
Deleting its window, or the other windows, closes it without its
command: TeX would go on to the deck's end after every edit, and every
page's picture be made again."
  (when (and holtzman--thumbs-dir
             (not (holtzman--strip-window))
             (not (holtzman--presenter-window)))
    (holtzman--thumbs-stop)))

(add-hook 'window-configuration-change-hook #'holtzman--strip-gone)

(defun holtzman-slides ()
  "Show the deck's slides in a strip on the left, or close it.
Each frame, in order, with a small picture of its page and its title,
the one on display marked.  In the strip: RET or a click shows a slide,
M-up and M-down move it (a drag to another slide too), d copies it,
DEL deletes it (onto the kill ring), + adds a new one after it from a
layout (`holtzman-layouts'), q closes the strip."
  (interactive)
  (unless (process-live-p holtzman--process)
    (user-error "No Holtzman open"))
  (unless (or holtzman-slide-tools (holtzman--strip-window))
    (user-error "The slide tools are off (the toolbar's button turns them on)"))
  (let ((win (holtzman--strip-window)))
    (if win
        (progn
          (delete-window win)
          (holtzman--thumbs-stop))
      (let ((buf (get-buffer-create holtzman-slides-buffer-name)))
        (with-current-buffer buf
          (holtzman-slides-mode))
        (display-buffer-in-side-window buf '((side . left) (slot . 0) (window-width . 30)
                                             (preserve-size . (t . nil))))
        (holtzman--strip-draw)
        (holtzman--thumbs-request)))))

(defun holtzman-slides-refresh ()
  "Draw the slide strip again, and ask Holtzman for its pictures."
  (interactive)
  (holtzman--strip-draw)
  (setq holtzman--thumbs-pending nil)
  (holtzman--thumbs-request))

(defun holtzman--slide-at (&optional pos)
  "The index of the strip's slide at POS (point), or a user error."
  (or (get-text-property (or pos (point)) 'holtzman-slide)
      (user-error "No slide here")))

(defun holtzman--show-frame (i)
  "Show the strip's frame I: its page, and its source in the source window."
  (holtzman--goto-frame (nth i holtzman--strip-frames)))

(defun holtzman--goto-frame (frame)
  "Show FRAME, (BUFFER BEG …): its page, and its source in the source window.
BEG is a position or a marker."
  (pcase-let ((`(,buf ,beg . ,_) frame))
    (when (and (buffer-live-p buf) (or (not (markerp beg)) (marker-buffer beg)))
      (let ((line (with-current-buffer buf
                    (save-excursion
                      (goto-char beg)
                      ;; beamer typesets a frame at its \end{frame}: SyncTeX knows that line
                      (re-search-forward "\\\\end{frame}" nil t)
                      (line-number-at-pos nil t))))
            (win (holtzman--source-window)))
        (holtzman--send 'synctex-forward (buffer-file-name buf) line)
        (when (window-live-p win)
          (set-window-buffer win buf)
          (set-window-point win beg)
          (set-window-start win beg))))))

(defun holtzman-slides-show ()
  "Show the slide at point on the page."
  (interactive)
  (holtzman--show-frame (holtzman--slide-at)))

(defun holtzman-slides-click (event)
  "Show the slide clicked in EVENT on the page."
  (interactive "e")
  (mouse-set-point event)
  (holtzman-slides-show))

(defun holtzman-slides-next ()
  "Show the next slide of the strip."
  (interactive)
  (let ((i (holtzman--slide-at)))
    (when (< (1+ i) (length holtzman--strip-frames))
      (holtzman--show-frame (1+ i)))))

(defun holtzman-slides-previous ()
  "Show the previous slide of the strip."
  (interactive)
  (let ((i (holtzman--slide-at)))
    (when (> i 0)
      (holtzman--show-frame (1- i)))))

(defun holtzman--chunk (i)
  "The source of the strip's frame I with the lines that go with it.
\(BUFFER BEG END): from the comment and setting lines right above its
\\begin{frame} (no blank line, \\section or other frame between) to the
end of its \\end{frame} line, and one blank line after it."
  (pcase-let ((`(,buf ,beg . ,_) (nth i holtzman--strip-frames)))
    (with-current-buffer buf
      (save-excursion
        ;; its end found again: what was typed since the strip was drawn moved it
        (goto-char beg)
        (re-search-forward "\\\\end{frame}")
        (forward-line 1)
        (when (looking-at "[ \t]*\n")
          (forward-line 1))
        (let ((to (point)))
          (goto-char beg)
          (beginning-of-line)
          (while (and (not (bobp))
                      (save-excursion
                        (forward-line -1)
                        (not (or (looking-at "[ \t]*$")
                                 (looking-at "[ \t]*\\\\\\(?:\\(?:sub\\)*section\\|part\\|appendix\\|begin{document}\\|input\\|include\\|AtBeginSection\\)\\_>")
                                 (search-forward "\\end{frame}" (line-end-position) t)))))
            (forward-line -1))
          (list buf (point) to))))))

(defun holtzman--chunk-text (chunk)
  "The text of CHUNK, (BUFFER BEG END), ending with a newline."
  (pcase-let ((`(,buf ,beg ,end) chunk))
    (let ((text (with-current-buffer buf (buffer-substring beg end))))
      (if (string-suffix-p "\n" text) text (concat text "\n")))))

(defun holtzman--insert-at (buf pos text)
  "Insert TEXT at POS of BUF, a line of its own."
  (with-current-buffer buf
    (save-excursion
      (goto-char pos)
      (unless (bolp) (insert "\n"))
      (insert text))))

(defun holtzman--move-frame (i j)
  "Move the strip's frame I to where frame J is: before it if J < I, else after."
  (let* ((chunk (holtzman--chunk i))
         (target (holtzman--chunk j))
         (text (holtzman--chunk-text chunk))
         (at (with-current-buffer (nth 0 target)
               (copy-marker (if (< j i) (nth 1 target) (nth 2 target))))))
    (with-current-buffer (nth 0 chunk)
      (delete-region (nth 1 chunk) (nth 2 chunk)))
    (holtzman--insert-at (marker-buffer at) at text)
    (set-marker at nil)
    (holtzman--strip-draw)
    (holtzman--show-frame j)
    (holtzman--strip-goto j)))

(defun holtzman--strip-goto (i)
  "Put the strip's point on slide I."
  (let ((buf (get-buffer holtzman-slides-buffer-name)))
    (when buf
      (with-current-buffer buf
        (let ((pos (text-property-any (point-min) (point-max) 'holtzman-slide i)))
          (when pos
            (goto-char pos)
            (let ((win (holtzman--strip-window)))
              (when win (set-window-point win pos)))))))))

(defun holtzman-slides-move-up ()
  "Move the slide at point before the one above it."
  (interactive)
  (let ((i (holtzman--slide-at)))
    (when (> i 0)
      (holtzman--move-frame i (1- i)))))

(defun holtzman-slides-move-down ()
  "Move the slide at point after the one below it."
  (interactive)
  (let ((i (holtzman--slide-at)))
    (when (< (1+ i) (length holtzman--strip-frames))
      (holtzman--move-frame i (1+ i)))))

(defun holtzman-slides-drag (event)
  "Move the slide where the drag EVENT starts to where it ends."
  (interactive "e")
  (let ((from (posn-point (event-start event)))
        (to (posn-point (event-end event)))
        (win (posn-window (event-start event))))
    (when (and from to (windowp win) (eq (posn-window (event-end event)) win))
      ;; the slides are read in the strip dragged in, whichever buffer is current
      (let ((i (with-current-buffer (window-buffer win) (holtzman--slide-at from)))
            (j (with-current-buffer (window-buffer win) (holtzman--slide-at to))))
        (unless (= i j)
          (holtzman--move-frame i j))))))

(defun holtzman-slides-duplicate ()
  "Put a copy of the slide at point after it."
  (interactive)
  (let* ((i (holtzman--slide-at))
         (chunk (holtzman--chunk i)))
    (holtzman--insert-at (nth 0 chunk) (nth 2 chunk)
                               (holtzman--chunk-text chunk))
    (holtzman--strip-draw)
    (holtzman--show-frame (1+ i))
    (holtzman--strip-goto (1+ i))))

(defun holtzman-slides-delete ()
  "Delete the slide at point, onto the kill ring.
\\[yank] in a source brings it back."
  (interactive)
  (let* ((i (holtzman--slide-at))
         (chunk (holtzman--chunk i)))
    (with-current-buffer (nth 0 chunk)
      (kill-region (nth 1 chunk) (nth 2 chunk)))
    (holtzman--strip-draw)
    (let ((n (length holtzman--strip-frames)))
      (when (> n 0)
        (holtzman--show-frame (min i (1- n)))
        (holtzman--strip-goto (min i (1- n)))))
    (message "Slide %d deleted (C-y in a source brings it back)" (1+ i))))

(defun holtzman-slides-new (layout)
  "Add a slide after the one at point, from LAYOUT.
LAYOUT is a name in `holtzman-layouts'.
Its title (or first text) is selected in the source window: type over it."
  (interactive
   (list (completing-read "Layout: " holtzman-layouts nil t nil nil
                          (caar holtzman-layouts))))
  (let* ((frame (cdr (assoc layout holtzman-layouts)))
         (frames holtzman--strip-frames)
         (i (if frames
                (or (get-text-property (point) 'holtzman-slide) (1- (length frames)))
              (user-error "No frame in the deck to put a slide after")))
         (chunk (holtzman--chunk i))
         (end (nth 2 chunk))
         (buf (nth 0 chunk))
         (blank (with-current-buffer buf
                  (save-excursion (goto-char end) (forward-line -1) (looking-at "[ \t]*$"))))
         (start (with-current-buffer buf (copy-marker end))))
    (holtzman--insert-at buf end (concat frame (if blank "\n" "")))
    (holtzman--strip-draw)
    (holtzman--show-frame (1+ i))
    (holtzman--strip-goto (1+ i))
    (let ((win (holtzman--source-window)))
      (when (window-live-p win)
        (select-window win)
        (set-window-buffer win buf)
        (goto-char start)
        (when (re-search-forward "\\_<\\(Title\\|Text\\)\\_>"
                                 (save-excursion (re-search-forward "\\\\end{frame}" nil t)) t)
          (holtzman--select-placeholder (match-beginning 0) (match-end 0)))))
    (set-marker start nil)))

(defvar holtzman-slides-mode-map
  (make-sparse-keymap)
  "Keys of the slide strip.")

(defun holtzman--define-slides-keys (map)
  "Give MAP the keys of the slide strip."
  (define-key map (kbd "RET") #'holtzman-slides-show)
  (define-key map [mouse-1] #'holtzman-slides-click)
  (define-key map [down-mouse-1] #'ignore)
  (define-key map [drag-mouse-1] #'holtzman-slides-drag)
  (define-key map (kbd "n") #'holtzman-slides-next)
  (define-key map (kbd "p") #'holtzman-slides-previous)
  (define-key map (kbd "<down>") #'holtzman-slides-next)
  (define-key map (kbd "<up>") #'holtzman-slides-previous)
  (define-key map (kbd "M-<up>") #'holtzman-slides-move-up)
  (define-key map (kbd "M-<down>") #'holtzman-slides-move-down)
  (define-key map (kbd "d") #'holtzman-slides-duplicate)
  (define-key map (kbd "DEL") #'holtzman-slides-delete)
  (define-key map (kbd "<delete>") #'holtzman-slides-delete)
  (define-key map (kbd "+") #'holtzman-slides-new)
  (define-key map (kbd "a") #'holtzman-slides-new)
  (define-key map (kbd "g") #'holtzman-slides-refresh)
  (define-key map (kbd "q") #'holtzman-slides)
  (define-key map [down-mouse-3] #'holtzman-slides-context-menu)
  (define-key map [mouse-3] #'ignore)
  map)

(holtzman--define-slides-keys holtzman-slides-mode-map)

(define-derived-mode holtzman-slides-mode special-mode "Slides"
  "The deck's slides, beside Holtzman's page.
\\{holtzman-slides-mode-map}"
  (setq-local cursor-type nil)
  (setq-local truncate-lines t)
  (setq-local display-line-numbers nil))

(defun holtzman--define-keys (map)
  "Give MAP the keys of the page window.
Run at each load, so that a package loaded again brings its new keys to
the map a running Emacs already has."
  (define-key map [mouse-1] #'holtzman-click)
  (define-key map [drag-mouse-1] #'holtzman-select)
  (define-key map [down-mouse-1] #'holtzman-mouse-down)
  (define-key map (kbd "n") #'holtzman-next)
  (define-key map (kbd "p") #'holtzman-previous)
  (define-key map (kbd "<next>") #'holtzman-next)
  (define-key map (kbd "<prior>") #'holtzman-previous)
  ;; the arrows turn pages, or move the object selected
  (define-key map (kbd "<down>") #'holtzman-down)
  (define-key map (kbd "<right>") #'holtzman-right)
  (define-key map (kbd "<up>") #'holtzman-up)
  (define-key map (kbd "<left>") #'holtzman-left)
  (define-key map (kbd "SPC") #'holtzman-next)
  (define-key map (kbd "DEL") #'holtzman-backspace)
  (define-key map [wheel-down] #'holtzman-wheel)
  (define-key map [wheel-up] #'holtzman-wheel)
  (define-key map [wheel-left] #'holtzman-wheel)
  (define-key map [wheel-right] #'holtzman-wheel)
  (define-key map [C-wheel-up] #'holtzman-zoom-wheel)
  (define-key map [C-wheel-down] #'holtzman-zoom-wheel)
  (define-key map (kbd "q") #'quit-window)
  ;; objects on the slide
  (define-key map (kbd "<delete>") #'holtzman-delete-object)
  (define-key map (kbd "d") #'holtzman-duplicate-object)
  (define-key map (kbd "RET") #'holtzman-edit-object)
  (define-key map (kbd "<escape>") #'holtzman-deselect)
  (define-key map (kbd "]") #'holtzman-raise-object)
  (define-key map (kbd "[") #'holtzman-lower-object)
  (define-key map (kbd "+") #'holtzman-larger)
  (define-key map (kbd "=") #'holtzman-larger)
  (define-key map (kbd "-") #'holtzman-smaller)
  (define-key map (kbd "t") #'holtzman-add-text)
  (define-key map (kbd "i") #'holtzman-insert-image)
  (define-key map (kbd "C-y") #'holtzman-paste)
  (define-key map (kbd "s") #'holtzman-slides)
  (define-key map [down-mouse-3] #'holtzman-context-menu)
  (define-key map [mouse-3] #'ignore)
  ;; shift and a click adds to the objects selected; on a slide a drag on an
  ;; empty spot frames objects, so Meta and a drag copies the page's text there
  (define-key map (kbd "<f5>") #'holtzman-slideshow)
  (define-key map [S-down-mouse-1] #'holtzman-mouse-down-add)
  (define-key map [S-mouse-1] #'ignore)
  (define-key map [S-drag-mouse-1] #'ignore)
  (define-key map [M-down-mouse-1] #'ignore)
  (define-key map [M-mouse-1] #'holtzman-click)
  (define-key map [M-drag-mouse-1] #'holtzman-select)
  map)

(defvar holtzman-mode-map (make-sparse-keymap)
  "Keys of the page window.")

(holtzman--define-keys holtzman-mode-map)

(easy-menu-define holtzman-slides-menu holtzman-mode-map
  "The Slides menu of the page window, on a Beamer deck."
  '("Slides"
    :visible (holtzman--deck-p)
    ["Text box" holtzman-add-text t]
    ("Picture"
     ["From your computer…" holtzman-insert-image t]
     ["Recent pictures…" holtzman-pictures t]
     ["Paste from the clipboard" holtzman-paste-image t])
    ("Shape" :filter (lambda (_) (holtzman--shape-items)))
    ("Line" :filter (lambda (_) (holtzman--line-items)))
    ("Table" :filter (lambda (_) (holtzman--table-items)))
    "---"
    ["Edit text" holtzman-edit-text holtzman--selected]
    ["Rotate left" holtzman-rotate-left holtzman--selected]
    ["Rotate right" holtzman-rotate-right holtzman--selected]
    ["Bold" holtzman-toggle-bold holtzman--selected]
    ["Italic" holtzman-toggle-italic holtzman--selected]
    ("Arrange" :filter (lambda (_) (holtzman--arrange-items)))
    "---"
    ["Undo" holtzman-undo t]
    ["Redo" holtzman-redo t]
    ["Cut" holtzman-cut-object holtzman--selected]
    ["Copy" holtzman-copy-object holtzman--selected]
    ["Paste" holtzman-paste t]
    ["Duplicate" holtzman-duplicate-object holtzman--selected]
    ["Delete" holtzman-delete-object holtzman--selected]
    ("Order"
     ["Bring to front" holtzman-bring-to-front holtzman--selected]
     ["Bring forward" holtzman-raise-object holtzman--selected]
     ["Send backward" holtzman-lower-object holtzman--selected]
     ["Send to back" holtzman-send-to-back holtzman--selected])
    "---"
    ("New slide"
     :filter (lambda (_) (holtzman--layout-items #'holtzman-new-slide)))
    ["Duplicate this slide" holtzman-duplicate-slide t]
    ["Delete this slide" holtzman-delete-slide t]
    ["Slide strip" holtzman-slides :style toggle
     :selected (holtzman--strip-window)]
    ("Deck" :filter (lambda (_) (holtzman--deck-items)))
    "---"
    ["Turn the slide tools off" holtzman-toggle-slide-tools t]))

(define-derived-mode holtzman-mode special-mode "Holtzman"
  "Holtzman's page, beside the source.
\\{holtzman-mode-map}"
  (setq-local cursor-type nil)
  (setq-local display-line-numbers nil)
  (setq-local mode-line-process nil)
  ;; a zoomed page scrolls sideways by the window's hscroll, left where it is
  (setq-local truncate-lines t)
  (setq-local auto-hscroll-mode nil)
  ;; a picture dropped from a file manager goes on the slide
  (setq-local dnd-protocol-alist
              (cons (cons "^file:" #'holtzman--drop) dnd-protocol-alist)))

;;;###autoload
(defun holtzman (&optional whole)
  "Show Holtzman's live view of this LaTeX or Texinfo file on the right.
With a prefix argument WHOLE, Holtzman typesets AUCTeX's `TeX-master'
instead, the whole document this file is part of, and the page follows
this file as it does its own.  Run it again in the same buffer, with the
same argument, to close the view and stop Holtzman; in another LaTeX
buffer, or with the other argument, it shows that instead."
  (interactive "P")
  (let ((root (holtzman--root whole)))
    (if (and (eq (current-buffer) holtzman--source)
             (equal root holtzman--root)
             (process-live-p holtzman--process)
             (holtzman--window))
        (holtzman--stop)
      (holtzman--start root))))

(defvar TeX-master)
(declare-function TeX-master-file "tex" (&optional extension nondirectory ask))

(defun holtzman--root (whole)
  "The file Holtzman is to typeset: this buffer's, or with WHOLE its master."
  (unless (buffer-file-name)
    (user-error "Holtzman: this buffer has no file"))
  (if (or (not whole) (and (boundp 'TeX-master) (eq TeX-master t)))
      ;; TeX-master t: the file is its own master
      (buffer-file-name)
    (unless (and (fboundp 'TeX-master-file) (boundp 'TeX-master) (stringp TeX-master))
      (user-error "Holtzman: this buffer has no TeX-master (AUCTeX's) to typeset"))
    (let ((master (expand-file-name (TeX-master-file t))))
      (unless (file-exists-p master)
        (user-error "Holtzman: the TeX-master %s does not exist" master))
      master)))

(defvar pdf-view-scroll-sync-mode)
(declare-function pdf-view-scroll-sync-mode "pdf-view-scroll-sync")

(defconst holtzman--texinfo-regexp "\\.\\(?:texi\\|texinfo\\|txi\\)\\'"
  "A Texinfo file's name: Holtzman typesets one with plain XeTeX's format.")

(defvar holtzman--synced nil
  "The buffers given `holtzman-sync-mode' by the view, to take it back.")

(defun holtzman--texinfo-sync ()
  "Have Holtzman follow this buffer's edits if it visits a Texinfo file.
the client follows only the buffers whose mode derives from `tex-mode',
which `texinfo-mode' does not: the others need `holtzman-sync-mode'."
  (when (and buffer-file-name
             (string-match-p holtzman--texinfo-regexp buffer-file-name)
             (not (derived-mode-p 'tex-mode))
             (not holtzman-sync-mode))
    (holtzman-sync-mode 1)
    (push (current-buffer) holtzman--synced)))

(defun holtzman--texinfo-unsync ()
  "Take `holtzman-sync-mode' back from the buffers the view gave it to."
  (remove-hook 'find-file-hook #'holtzman--texinfo-sync)
  (dolist (buf holtzman--synced)
    (when (buffer-live-p buf)
      (with-current-buffer buf
        (holtzman-sync-mode -1))))
  (setq holtzman--synced nil))

;;; Edits made on disk, by another program (a script, an AI agent), reach
;;; the page too.  A file open in Emacs is reverted, which runs the change
;;; hooks with `buffer-file-name' nil: the client would send Holtzman the
;;; text with no file, which it drops, and the page would wait for the next
;;; edit typed there.  So the hooks are skipped while a revert runs, and the
;;; buffer is sent whole once it is done.  A file not open in Emacs Holtzman
;;; reads again only when told to: the document's folders are watched, and a
;;; change there tells it (`rescan'); it rereads the files it read that
;;; changed, but for those open from Emacs, whose buffer it keeps.

(defconst holtzman-watch-limit 100
  "The most folders watched: the root's folder, then its subfolders.")

(defvar holtzman--watches nil
  "The file notification watches on the document's folders.")

(defvar holtzman--rescan-timer nil
  "The timer that tells Holtzman to read the disk again.")

(defun holtzman--reverting-p (&rest _)
  "Non-nil while Emacs reloads the current buffer from its file."
  (symbol-value (if (boundp 'revert-buffer-in-progress)
                    'revert-buffer-in-progress
                  'revert-buffer-in-progress-p)))

(advice-add 'holtzman--before-change :before-until #'holtzman--reverting-p)
(advice-add 'holtzman--after-change :before-until #'holtzman--reverting-p)

(defun holtzman--reverted ()
  "Send Holtzman the whole buffer, reloaded from its file.
As the client does when a buffer is first edited: its state names the
file, the process and the process's marker, so the next edit is sent as
a change."
  (when (and buffer-file-name (holtzman--enabled-p))
    (setq holtzman--state (list buffer-file-name holtzman--process
                                 (process-get holtzman--process 'marker)))
    (holtzman--send 'open buffer-file-name
                     (buffer-substring-no-properties (point-min) (point-max)))))

(add-hook 'after-revert-hook #'holtzman--reverted)

(defun holtzman--folders (dir)
  "DIR and its subfolders but hidden ones, at most `holtzman-watch-limit'."
  (let ((todo (list (file-name-as-directory dir))) folders)
    (while (and todo (< (length folders) holtzman-watch-limit))
      (let ((d (pop todo)))
        (push d folders)
        (dolist (sub (ignore-errors (directory-files d t "\\`[^.]" t)))
          (when (and (file-directory-p sub) (not (file-symlink-p sub)))
            (setq todo (append todo (list (file-name-as-directory sub))))))))
    (nreverse folders)))

(defun holtzman--disk-changed (event)
  "Tell Holtzman to read the disk again, after the file change EVENT.
Once for a burst of changes, 0.3 s after the last; Emacs's own
lock, auto-save and backup files are left out."
  (pcase-let ((`(,_ ,action ,file . ,_) event))
    (when (and (memq action '(created changed renamed))
               (stringp file)
               (not (string-match-p "\\`\\.?#\\|~\\'" (file-name-nondirectory file))))
      (when (timerp holtzman--rescan-timer)
        (cancel-timer holtzman--rescan-timer))
      (setq holtzman--rescan-timer
            (run-with-timer 0.3 nil
                            (lambda ()
                              (setq holtzman--rescan-timer nil)
                              (when (process-live-p holtzman--process)
                                (holtzman--send 'rescan))))))))

(defun holtzman--watch (root)
  "Watch the folder of ROOT and its subfolders for files changed on disk."
  (holtzman--unwatch)
  (dolist (dir (holtzman--folders (file-name-directory (expand-file-name root))))
    (let ((watch (ignore-errors
                   (file-notify-add-watch dir '(change) #'holtzman--disk-changed))))
      (when watch
        (push watch holtzman--watches)))))

(defun holtzman--unwatch ()
  "Stop watching the document's folders."
  (mapc #'file-notify-rm-watch holtzman--watches)
  (setq holtzman--watches nil)
  (when (timerp holtzman--rescan-timer)
    (cancel-timer holtzman--rescan-timer))
  (setq holtzman--rescan-timer nil))

(defvar holtzman--restarted nil
  "When `holtzman--sentinel' last started Holtzman again, or nil.")

(defcustom holtzman-restart-interval 30
  "Seconds within which Holtzman dying again is not followed by a restart.
When Holtzman dies, the view starts it again at once, at the source
window's page; a document that kills it at once would otherwise start it
over and over."
  :type 'number
  :group 'tex)

(defun holtzman--sentinel (process event)
  "PROCESS, the view's Holtzman, changed state (EVENT): start it again if it died.
Not when it was stopped on purpose (`holtzman--stop'), not when another
Holtzman replaced it, not when the page's window is gone, and not twice
within `holtzman-restart-interval' seconds."
  (when (and (memq (process-status process) '(exit signal))
             (eq process holtzman--process)
             (not (process-get process 'holtzman-stopped))
             (buffer-live-p holtzman--source)
             holtzman--root
             (holtzman--window))
    (let ((why (string-trim event)))
      (if (and holtzman--restarted
               (< (- (float-time) holtzman--restarted) holtzman-restart-interval))
          (message "Holtzman died again (%s): M-x holtzman starts it" why)
        (setq holtzman--restarted (float-time))
        ;; out of the sentinel, once its stderr is read
        (run-with-timer 0.3 nil #'holtzman--restart why)))))

(defun holtzman--restart (why)
  "Start Holtzman again on the view's document, at the source window's page.
WHY says how it ended.  The window selected stays selected."
  (when (and (buffer-live-p holtzman--source)
             (not (process-live-p holtzman--process))
             (holtzman--window))
    (condition-case err
        (let ((strip (holtzman--strip-window)))
          (save-selected-window
            (with-current-buffer holtzman--source
              (holtzman--start holtzman--root)))
          (let ((win (holtzman--source-window)))
            (when (window-live-p win)
              (holtzman--follow-scroll win)))
          (when strip
            (setq holtzman--thumbs-pending nil)
            (holtzman--thumbs-request))
          (message "Holtzman stopped (%s) and was started again" why))
      (error (message "Holtzman stopped (%s); starting it again failed: %s"
                      why (error-message-string err))))))

(defun holtzman--stop ()
  "Close the page's window and stop Holtzman."
  (setq holtzman--zoom-keys nil)
  (when holtzman--presenting
    (holtzman-slideshow-end))
  (let ((win (holtzman--window)))
    (when (and win (terminal-parameter (frame-terminal (window-frame win))
                                       'holtzman-cell-asked))
      (holtzman--cell-forget (frame-terminal (window-frame win)))))
  (let ((win (holtzman--window)))
    (when (and win (not (one-window-p t)))
      (delete-window win)))
  (when (process-live-p holtzman--process)
    ;; stopped on purpose: `holtzman--sentinel' starts no other
    (process-put holtzman--process 'holtzman-stopped t)
    (kill-process holtzman--process)
    ;; ended before its files are deleted, so no page is written after
    (let ((end (+ (float-time) 0.5)))
      (while (and (process-live-p holtzman--process) (< (float-time) end))
        (accept-process-output holtzman--process 0.02))))
  (holtzman--delete-files)
  (when (buffer-live-p holtzman--source)
    (with-current-buffer holtzman--source
      (holtzman-tracking-mode -1)))
  (holtzman--texinfo-unsync)
  (holtzman--unwatch)
  (let ((strip (holtzman--strip-window)))
    (when strip (delete-window strip)))
  (let ((notes (holtzman--notes-window)))
    (when notes (delete-window notes)))
  (holtzman--thumbs-stop)
  (when (get-buffer holtzman-slides-buffer-name)
    (kill-buffer holtzman-slides-buffer-name))
  (when (timerp holtzman--scroll-timer)
    (cancel-timer holtzman--scroll-timer))
  (when (timerp holtzman--errors-timer)
    (cancel-timer holtzman--errors-timer))
  (when (buffer-live-p holtzman--log)
    (kill-buffer holtzman--log))
  (setq holtzman--log nil
        holtzman--log-known nil
        holtzman--locations nil
        holtzman--errors-timer nil
        holtzman--stop-since nil)
  (setq holtzman--source nil
        holtzman--root nil
        holtzman--source-window nil
        holtzman--scroll-timer nil
        holtzman--page nil
        holtzman--turn nil)
  (when (get-buffer holtzman-buffer-name)
    (kill-buffer holtzman-buffer-name))
  (when (timerp holtzman--sixel-idle-timer)
    (cancel-timer holtzman--sixel-idle-timer))
  (when (timerp holtzman--sixel-timer)
    (cancel-timer holtzman--sixel-timer))
  (holtzman--tty-watch-stop)
  (holtzman--cell-stop)
  (when (frame-live-p (car holtzman--sixel-drawn))
    (redraw-frame (car holtzman--sixel-drawn)))
  ;; nil would be the selected frame's terminal, which a graphical one is not
  (when (and holtzman--sixel-held (terminal-live-p holtzman--sixel-held))
    (send-string-to-terminal "\e[?2026l" holtzman--sixel-held))
  (setq holtzman--sixel nil
        holtzman--sixel-drawn nil
        holtzman--sixel-timer nil
        holtzman--sixel-idle-timer nil
        holtzman--sixel-dirty nil
        holtzman--sixel-again nil
        holtzman--sixel-around nil
        holtzman--sixel-repair nil
        holtzman--sixel-held nil)
  (setq holtzman--size nil
        holtzman--png nil
        holtzman--page-source nil
        holtzman--selected nil
        holtzman--outline nil
        holtzman--anchor nil
        holtzman--waiting nil
        holtzman--frame-start nil
        holtzman--deck nil
        holtzman--toolbar-cache nil
        holtzman--format-cache nil
        holtzman--palette nil
        holtzman--also nil
        holtzman--cropping nil
        holtzman--outlines nil
        holtzman--band nil
        holtzman--guides nil)
  (holtzman-text-done)
  (holtzman-pictures-close)
  (message "Holtzman closed"))

(defun holtzman--start (root)
  "Start Holtzman on ROOT (this file or its master), the page to the right.
Holtzman opens no window of its own: it draws with SDL's offscreen driver
and writes the page on display as a PNG that the window shows.  Its reruns
are turned on: after a pause, if the .aux file changed, it typesets again
with the previous pass's references, as a second pdflatex pass would
\(beamer's total slide count, the table of contents, \\ref).  In this
buffer `pdf-view-scroll-sync-mode' is turned off, so that saving does not
also compile with latexmk."
  (unless (or (display-images-p) (holtzman--sixel-terminal-p))
    (user-error "Holtzman needs a graphical frame, or a terminal that shows Sixel pictures"))
  (let ((source (current-buffer))
        (process-environment (append '("SDL_VIDEO_DRIVER=offscreen"
                                       "SDL_VIDEODRIVER=offscreen")
                                     process-environment)))
    (setq holtzman--size nil)
    (when (and (buffer-live-p holtzman--source)
               (not (eq holtzman--source source)))
      (with-current-buffer holtzman--source
        (holtzman-tracking-mode -1)))
    (setq holtzman--source source
          holtzman--root root
          holtzman--page nil
          holtzman--turn nil
          holtzman--zoom 1.0
          holtzman--margins-hidden nil
          holtzman--zoom-keys t)
    (when (bound-and-true-p pdf-view-scroll-sync-mode)
      (pdf-view-scroll-sync-mode -1))
    (holtzman--log-reset)
    ;; a Texinfo manual: its buffers, and its @include files once opened
    (holtzman--texinfo-unsync)
    (when (string-match-p holtzman--texinfo-regexp root)
      (dolist (buf (buffer-list))
        (with-current-buffer buf
          (holtzman--texinfo-sync)))
      (add-hook 'find-file-hook #'holtzman--texinfo-sync))
    (unless (timerp holtzman--sixel-idle-timer)
      (setq holtzman--sixel-idle-timer
            (run-with-idle-timer 0.5 t #'holtzman--sixel-idle)))
    (holtzman--launch root)
    (when (process-live-p holtzman--process)
      (set-process-sentinel holtzman--process #'holtzman--sentinel)
      (holtzman--send 'rerun t)
      (holtzman--watch root))
    (let ((buf (get-buffer-create holtzman-buffer-name))
          (win (or (holtzman--window)
                   (split-window (selected-window) nil 'right))))
      (with-current-buffer buf
        (holtzman-mode)
        ;; the buffer outlives a switch to another document: its prompts
        ;; (a picture's, `i') start in this one's folder
        (setq default-directory (file-name-directory root))
        ;; global-display-line-numbers-mode turns them on once the mode is
        ;; set: their gutter pushed the page right and cut it off
        (when (bound-and-true-p display-line-numbers-mode)
          (display-line-numbers-mode -1)))
      (set-window-buffer win buf)
      (set-window-dedicated-p win t)
      ;; started again after Holtzman died (`holtzman--restart'), the
      ;; source window may show a file the root reads, not the root
      (let ((src (or (get-buffer-window source)
                     (and (window-live-p holtzman--source-window)
                          holtzman--source-window)
                     (selected-window))))
        (select-window src)
        (setq holtzman--source-window src))
      (holtzman--send-size))))

(add-hook 'window-size-change-functions #'holtzman--send-size)

(provide 'holtzman)
;;; holtzman.el ends here
