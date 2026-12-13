# The settings kept
@weight 1

chess/settings: the choices of the settings box and the puzzles box,
kept in a file between runs.  Each spec names a scratch file of its
own; the runner points X_CHESS_SETTINGS at /dev/null for the rest.

## the file

### settings stored, one replaced, and read back

```chess
(def t (File temp "/tmp/x-chess-settings-"))
(File close (first t))
(def path (rest t))
(settings-store! path (lit side) (lit black))
(settings-store! path (lit ms) 2000)
(settings-store! path (lit board) "marble")
(settings-store! path (lit coach) #t)
(settings-store! path (lit ms) 1000)
(display (File read-all path))
(write (settings-load path))
(File unlink path)
```
---
```output
(side black)
(ms 1000)
(board "marble")
(coach on)
(('side . 'black) ('ms . 1000) ('board . "marble") ('coach . #t))
```

### no file, a file that does not read, and forms that are not settings

```chess
(def t (File temp "/tmp/x-chess-settings-"))
(File close (first t))
(def path (rest t))
(def none (settings-load "/nonexistent/settings.xon"))
(File write-all path "(side black) (ms")
(def torn (settings-load path))
(File write-all path "7 (side) (coach on extra) \"x\" (ms 2000)")
(def odd (settings-load path))
(write (list none torn odd (settings-load ())))
(File unlink path)
```
---
    (() () (('ms . 2000)) ())

## on the board

The lines of the settings box (`,`), the board box (`,` then `o`) and
the puzzles box (`z`) show what a board holds.

### the boxes' choices are stored as they are made

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "b" "2" "j" "s" "o" (list (lit board) "slate") "k" "d" "p" (lit escape) (lit escape) "z" "o" "u" (lit escape)))
(display (File read-all path))
(File unlink path)
```
---
```output
(side black)
(ms 2000)
(coach on)
(suggest on)
(board "slate")
(coords off)
(slide slow)
(letters on)
(order random)
(skip off)
```

### a new run reads them back

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(File write-all path (Str8 append "(side black)\n(ms 2000)\n(board \"marble\")\n(coach on)\n(suggest on)\n(order one)\n(skip off)\n"
                       "(coords off)\n(mark-last off)\n(mark-check off)\n(mark-moves off)\n(letters on)\n(slide slow)\n"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-lines (Str8 join "\n" (spec-setting-lines st)))
(write (list (tui-ms st) (rest (Assoc find (lit view) (tui-view st))) (tui-slide-ms st)))
(File unlink path)
```
---
```output
w b a    you play black
1 2 5 0  the engine thinks 2 s
j        the coach: on
s        suggested moves: on
c        its look: marble
k        the ranks and files named: off
m        the last move marked: off
x        a king in check marked: off
g        where a piece can go marked: off
d        a move slides: slow
p        the pieces: letters
o   one at random
u   those solved set again
(2000 8 340)
```

### an option given overrides the stored setting for the run, and leaves it stored

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(File write-all path "(side black)\n(ms 2000)\n(board \"marble\")\n")
(def st (tui-make (list (pair (lit settings) path) (pair (lit ms) 9000) (pair (lit board) "blue"))))
(write (list (tui-ms st) (rest (Assoc find (lit board) (tui-view st)))))
(newline)
(spec-keys! st (list "," "j" (lit escape)))
(display (File read-all path))
(File unlink path)
```
---
```output
(9000 "blue")
(side black)
(ms 2000)
(board "marble")
(coach on)
```

### a stored setting that will not do is the default, and a bad file is replaced when one is stored

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(File write-all path (Str8 append "(side purple) (ms -3) (board \"nope\") (coach maybe) (order sideways) (skip 1)"
                       " (coords 3) (mark-last yes) (slide fast) (letters \"on\")"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-lines (Str8 join "\n" (spec-setting-lines st)))
(File write-all path "(side black) (ms")
(def again (tui-make (list (pair (lit settings) path))))
(write (tui-ms again))
(newline)
(spec-keys! again (list "," "1" (lit escape)))
(display (File read-all path))
(File unlink path)
```
---
```output
w b a    you play white
1 2 5 0  the engine thinks 5 s
j        the coach: off
s        suggested moves: off
c        its look: wood
k        the ranks and files named: on
m        the last move marked: on
x        a king in check marked: on
g        where a piece can go marked: on
d        a move slides: quick
p        the pieces: figures
o   easiest first
u   those solved passed over
5000
(ms 1000)
```

## what the board settings change

### a king in check, the last move and where a piece can go: marked only when asked

```chess
(def marks
  (fn (_ opts)
    (def st (tui-make (List append (list (pair (lit fen) "4k3/8/8/8/8/8/8/R3K3 w - - 0 1") (pair (lit side) (lit both))) opts)))
    (spec-keys! st (list "R" "a" "8" (lit enter) (list (lit square) 116)))
    (def v (tui-view st))
    (list (rest (Assoc find (lit check) v)) (rest (Assoc find (lit mark-last) v)) (rest (Assoc find (lit mark-moves) v))
          (List length (rest (Assoc find (lit targets) v))))))
(write (list (marks ()) (marks (list (pair (lit mark-check) #f) (pair (lit mark-last) #f) (pair (lit mark-moves) #f)))))
```
---
    ((116 #t #t 3) (-1 #f #f 3))

### the ranks and files named, and the pieces as letters, change what is drawn

```chess
(def screen-text
  (fn (_ opts)
    (def s (Screen make 30 100))
    (spec-draw! (tui-make opts) s)
    (spec-rows s (List range 0 30))))
(def canvas
  (fn (_ opts)
    (def g (gui-make 1 #f))
    (gui-draw! g (tui-view (tui-make opts)) (Vector of -1 -1 -1 ()))
    (List ref 2 (gui-canvas g))))
(write (list (equal? (screen-text ()) (screen-text ()))
             (equal? (screen-text ()) (screen-text (list (pair (lit coords) #f))))
             (equal? (canvas ()) (canvas (list (pair (lit coords) #f))))
             (equal? (canvas ()) (canvas (list (pair (lit letters) #t))))))
```
---
    (#t #f #f #f)
