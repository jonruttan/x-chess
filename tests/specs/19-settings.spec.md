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

The lines of the settings box (`,`) and the puzzles box (`z`) show what
a board holds.

### the boxes' choices are stored as they are made

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "b" "2" "j" "s" (list (lit board) "slate") (lit escape) "z" "o" "u" (lit escape)))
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
(order random)
(skip on)
```

### a new run reads them back

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(File write-all path "(side black)\n(ms 2000)\n(board \"marble\")\n(coach on)\n(suggest on)\n(order one)\n(skip on)\n")
(def st (tui-make (list (pair (lit settings) path))))
(spec-lines (Str8 join "\n" (List append (spec-box-lines st "," (list "w b a" "1 2 5 0" "c " "j " "s ")) (spec-box-lines st "z" (list "o " "u ")))))
(write (list (tui-ms st) (rest (Assoc find (lit view) (tui-view st)))))
(File unlink path)
```
---
```output
w b a    you play black
1 2 5 0  the engine thinks 2 s
c        the board's look: marble
j        the coach: on
s        suggested moves: on
o   one at random
u   those solved passed over
(2000 8)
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
(File write-all path "(side purple) (ms -3) (board \"nope\") (coach maybe) (order sideways) (skip 1)")
(def st (tui-make (list (pair (lit settings) path))))
(spec-lines (Str8 join "\n" (List append (spec-box-lines st "," (list "w b a" "1 2 5 0" "c " "j " "s ")) (spec-box-lines st "z" (list "o " "u ")))))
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
c        the board's look: wood
j        the coach: off
s        suggested moves: off
o   easiest first
u   those solved set again
5000
(ms 1000)
```
