# The menu
@weight 2

chess/tui: Escape on the board, or the window's Menu button, opens a
menu whose boxes reach every command: Game, Board, Engine, Coach,
Puzzles, Sound and Help.  An entry ending "..." puts the command line up
filled in.  Escape, a click outside or a key a box does not take goes
back a box; an entry that acts on the game shuts them all.

## opening and leaving

### Escape opens the menu, a key opens a section, Escape goes back a box at a time

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def box (fn (_) (List map first (rest (Assoc find (lit choice) (tui-view st))))))
(spec-keys! st (list (lit escape)))
(write (box))
(newline)
(spec-keys! st (list "g"))
(write (first (box)))
(newline)
(spec-keys! st (list (lit escape)))
(write (first (box)))
(newline)
(spec-keys! st (list (lit escape)))
(write (box))
```
---
```output
("Menu" "" "g        the game" "b        the board" "e        the engine" "c        the coach" "p        puzzles" "s        sound" "h        help" "" "Esc: back · ?: what this box is for")
"Game"
"Menu"
()
```

### Escape clears a half-typed move first; the Menu button's key opens it whatever is picked up

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def title (fn (_) ((fn (_ c) (if (null? c) () (first (first c)))) (rest (Assoc find (lit choice) (tui-view st))))))
(spec-keys! st (list "e" (lit escape)))
(write (list (title) (rest (Assoc find (lit input) (tui-view st)))))
(spec-keys! st (list (list (lit square) (sq-parse "e2" 0)) (lit menu)))
(write (title))
```
---
```output
(() "")"Menu"
```

## the entries

### every command is reached from an entry

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def lines
  (fn (_ keys)
    (spec-keys! st keys)
    ((fn (_ ls) (spec-keys! st (List map (fn (_ k) (lit escape)) keys)) ls)
     (List map first (rest (Assoc find (lit choice) (tui-view st)))))))
(List for-each (fn (_ k) (List for-each (fn (_ l) (display l) (newline)) (lines (list (lit escape) k))))
  (list "g" "e" "c" "p" "s" "h"))
```
---
```output
Game

n        a new game
u        take back a move
w b a    you play white
c        the clock: off
v        turn the board
l        analysis: off
m        the engine moves now
f        set up a position...
p        save the game...

Esc: back · ?: what this box is for
Engine

1 2 5 0  the engine thinks 5 s
t        the engine's thinking shown: on
d        how deep it looks...
e        play another engine... (x-chess)

Esc: back · ?: what this box is for
Coach

j        the coach: off
s        suggested moves: off
i        a hint

Esc: back · ?: what this box is for
Puzzles

z        choose puzzles
d        the puzzle of the day
t        puzzles on a theme...
f        puzzles from a file...

Esc: back · ?: what this box is for
Sound

h        sound in a window: full
k        music in a window: off
- +      the music's volume: 30%

Esc: back · ?: what this box is for
Help

m        moving
p        the panel
c        the coach
z        puzzles
k        the keys

Esc: back · ?: what this box is for
```

### an entry ending "..." puts the command line up, filled in

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(spec-keys! st (list (lit escape) "g" "f"))
(write (list (rest (Assoc find (lit command) (tui-view st))) (rest (Assoc find (lit msg) (tui-view st)))
             (rest (Assoc find (lit choice) (tui-view st)))))
(spec-keys! st (List map (fn (_ c) (Str8 slice c (+ c 1) "8/8/8/8/8/8/8/K1k5 w - - 0 1")) (List range 0 27)))
(spec-keys! st (list (lit enter)))
(write (pos-fen (game-pos (tui-game st))))
```
---
```output
("fen " "Type the position as FEN, then Enter; Esc leaves it." ())"8/8/8/8/8/8/8/K1k5 w - - 0 1"
```

### a setting stays in its box; an act shuts the boxes

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def title (fn (_) ((fn (_ c) (if (null? c) () (first (first c)))) (rest (Assoc find (lit choice) (tui-view st))))))
(spec-keys! st (list (lit escape) "c" "j"))
(write (list (title) (rest (Assoc find (lit coach) (tui-view st)))))
(newline)
(spec-keys! st (list "e" "4" (lit enter) (lit escape) "g" "u"))
(write (list (title) (spec-moves st)))
```
---
```output
("Coach" ("" ()))
(() ())
```

### m and i reach the loop only from the board or a menu's entry for them

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def title (fn (_) ((fn (_ c) (if (null? c) () (first (first c)))) (rest (Assoc find (lit choice) (tui-view st))))))
(def on-board (tui-loop-key? st "m"))
(spec-keys! st (list ","))
(def in-settings (tui-loop-key? st "m"))
(spec-keys! st (list (lit escape) ":" "t" "i" "m"))
(def typing (tui-loop-key? st "m"))
(spec-keys! st (list (lit escape) (lit escape) "g"))
(def entry (tui-loop-key? st "m"))
(write (list on-board in-settings typing entry (title)))
```
---
```output
(#t #f #f #t ())
```

## the window

### Menu and Help buttons

```chess
(def g (gui-make 1 #f))
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def v (tui-view st))
(write (list (gui-at g v 965 690) (gui-at g v 1100 725)))
```
---
```output
(('key 'menu) ('key "?"))
```
