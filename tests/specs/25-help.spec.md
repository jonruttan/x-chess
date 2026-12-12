# Help
@weight 2

chess/tui: help in pages, turned with < and >: Moving, The panel, The
coach, Puzzles and Keys, the keys page each front end's own.  ? with a
box open says what that box is for.  A message names the keys it means
as each front end takes them: a window the button that does the same.
chess/gui: a tip for what is under the pointer.

## the pages

### ? opens the help; < and > turn its pages, any other key goes back

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def box (fn (_) (List map first (rest (Assoc find (lit choice) (tui-view st))))))
(def title (fn (_) ((fn (_ b) (if (null? b) () (first b))) (box))))
(def foot (fn (_) ((fn (_ b) (if (null? b) () (List last b))) (box))))
(spec-keys! st (list "?"))
(write (list (title) (foot)))
(newline)
(spec-keys! st (list ">" (lit right) ">"))
(write (list (title) (foot)))
(newline)
(spec-keys! st (list ">" ">" ">"))
(write (list (title) (foot)))
(newline)
(spec-keys! st (list "<" (lit left)))
(write (title))
(spec-keys! st (list "x"))
(write (title))
(spec-keys! st (list "?"))
(write (title))
```
---
```output
("Help: Moving" "< >    page 1 of 5 · Esc: back")
("Help: Puzzles" "< >    page 4 of 5 · Esc: back")
("Help: Keys" "< >    page 5 of 5 · Esc: back")
"Help: The coach"()"Help: The coach"
```

### every page, as a terminal shows it

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(List for-each
  (fn (_ k)
    (spec-keys! st (list (lit escape) "h" k))
    (List for-each (fn (_ l) (display l) (newline)) (List map first (rest (Assoc find (lit choice) (tui-view st)))))
    (spec-keys! st (list (lit escape) (lit escape) (lit escape))))
  (list "m" "p" "c" "z" "k"))
```
---
```output
Help: Moving

Type a move and press Enter: e4, Nf3, O-O, e7e8q.
Or click a piece, then its square; in a window, drag it.
Promote: b7b8q, or b8=Q in SAN; r b n for the others;
clicked, pick one of the four shown down the file.

u takes a move back and n starts a new game; w plays
the other side, v turns the board.
[ and ] step back and forward through the game, Home
and End to its first and last move; a move clicked in
the list is looked back at.  End comes back to play.

< >    page 1 of 5 · Esc: back
Help: The panel

Beside the board, from the top:
the game: who is to move, and what was just said;
SCORE: who stands better, in pawns, + for White, and
the bar beside the board, White's share of the game;
SUGGESTED (s): the engine's best moves for you;
COACH (j): what your last move did, and any threat;
ENGINE (t): what the engine is thinking, its lines;
MOVES: the game's moves, each one to look back at.

< >    page 2 of 5 · Esc: back
Help: The coach

With the coach on (j), each move of yours is judged
against the engine's best: a slip, a mistake or a
blunder is named, with the move that was better.
It warns of a threat: a fork, a pin, a skewer, a mate.
A term is explained the first time it comes up.
While the game is in the book it names the opening,
and says a word on its family.

i is a hint: the idea first, then the piece, then the
move, each time i is pressed again.

< >    page 3 of 5 · Esc: back
Help: Puzzles

z chooses puzzles: a theme's key starts them; < and >
choose the rating, o the order, u the solved ones.
Play the moves that win; the other side answers.
i is a hint, m shows the move, z goes on to the next
puzzle and n leaves them.

The menu's Puzzles box has lichess's puzzle of the
day, puzzles on a theme by name, and puzzles from a
lichess puzzle file of your own.

< >    page 4 of 5 · Esc: back
Help: Keys

u      take back           n         new game
v      turn the board      w         play the other side
i      hint                m         the engine moves now
l      analyse             t         show or hide thinking
z      puzzles             j         the coach, on or off
s      suggested moves     ,         settings
[ ]    back, forward       Home End  first, last
p      letters or figures  Esc       the menu
q      quit

:fen FEN   :time S   :depth N   :engine CMD
:save FILE   :white   :black   :both   :new   :clock M+S
:puzzle [THEME]   :puzzles FILE [THEME] [LOW-HIGH]
:coach   :suggest   :board [wood|marble|slate|green|blue|grey|ascii]

? with a box open says what the box is for.

< >    page 5 of 5 · Esc: back
```

### a window's keys page leaves out q and the : commands, and turns with pills

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(spec-keys! st (list (lit escape) "h" "k"))
(def help (rest (Assoc find (lit help) (tui-view st))))
(List for-each (fn (_ it) (display (List ref 1 it)) (newline)) help)
(write (List ref 3 (List last help)))
(newline)
(spec-keys! st (list (lit escape)))
(write (rest (Assoc find (lit help) (tui-view st))))
```
---
```output
Help: Keys

u      take back           n         new game
v      turn the board      w         play the other side
i      hint                m         the engine moves now
l      analyse             t         show or hide thinking
z      puzzles             j         the coach, on or off
s      suggested moves     ,         settings
[ ]    back, forward       Home End  first, last
p      letters or figures  Esc       the menu

The buttons do as their keys do; a button's tip, held
under the pointer, names its key.  ? or F1 with a box
open says what the box is for.

Page 5 of 5 · Esc: back
(("<" "<" #f) (">" ">" #f))
()
```

## a box's own help

### ? over a box says what it is for; any key goes back to it

```chess
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def box (fn (_) (List map first (rest (Assoc find (lit choice) (tui-view st))))))
(List for-each
  (fn (_ keys)
    (spec-keys! st keys)
    (spec-keys! st (list "?"))
    (List for-each (fn (_ l) (display l) (newline)) (box))
    (spec-keys! st (list "x"))
    (display (first (box)))
    (newline)
    (spec-keys! st (List map (fn (_ k) (lit escape)) keys)))
  (list (list (lit escape)) (list (lit escape) "g") (list ",") (list "," "o") (list "z") (list "?")))
```
---
```output
What this box is for

The menu reaches every command, a box for each part:
the game, the board, the engine, the coach, puzzles,
sound and help.  Press an entry's key, or click it.

Any key: back
Menu
What this box is for

The game: a new one, a move taken back, the side you
play, its clock, the board turned, analysis, and the
engine's move now.  A position is set up, or the game
saved, by typing on the line at the foot.

Any key: back
Game
What this box is for

The settings: the side you play, the clock, the
engine's time, the board, sound, the coach, the
engine's thinking, suggestions and analysis.  Each
is kept for the next time.

Any key: back
Settings
What this box is for

The board's look: its colours, its ranks and files
named, the marks on the last move, a king in check and
where a piece can go, how fast a move slides, and the
pieces as figures or letters.  Each is kept.

Any key: back
The board
What this box is for

Choose puzzles: a theme's key starts them, x-chess's
own or lichess's puzzle of the day.  < and > choose
the rating, o the order they come in, u whether those
solved come again.

Any key: back
Puzzles, any rating
What this box is for

The help, a page at a time: < and > turn the pages.

Any key: back
Help: Moving
```

## messages

### a message names a key as a terminal takes it, and as a window's button

```chess
(def st (spec-coached "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1"))
(spec-rows-find! st 2)
(spec-keys! st (list "i"))
(write (list (spec-view-of st (lit msg)) (spec-view-of st (lit msg-window))))
(newline)
(spec-keys! st (list ":" "x" "y" (lit enter)))
(write (list (spec-view-of st (lit msg)) (spec-view-of st (lit msg-window))))
```
---
```output
("Hint: Look for a fork.  i again for more." "Hint: Look for a fork.  Hint again for more.")
("No such command: xy.  Esc reaches every command." "No such command: xy.  Menu reaches every command.")
```

## the window's tips

### a tip for each button, a card's title, the score and a box's pill

```chess
(def g (gui-make 1 #f))
(def st (tui-make (list (pair (lit fen) fen-start) (pair (lit side) (lit white)))))
(def v (tui-view st))
(List for-each
  (fn (_ y) (List for-each (fn (_ x) (display (gui-tip g v x y)) (newline)) (list 740 851 962 1073)))
  (list 690 726))
(write (list (gui-tip g v 760 115) (gui-tip g v 1000 150) (gui-tip g v 30 300) (gui-tip g v 300 300)))
(newline)
(spec-keys! st (list ","))
(def v (tui-view st))
(def seen
  (List fold (fn (_ acc y) (List fold (fn (_ acc x) ((fn (_ t) (if (if (null? t) #t (List includes? t acc)) acc (pair t acc))) (gui-tip g v x y))) acc
                                      (List map (fn (_ i) (+ 500 (* i 8))) (List range 0 60))))
    () (List map (fn (_ i) (+ 150 (* i 21))) (List range 0 22))))
(List for-each (fn (_ t) (display t) (newline)) (List reverse seen))
```
---
```output
A new game  (key n)
Take back your last move  (key u)
Every command, a box for each part  (key Esc)
A hint: the idea, then the piece, then the move  (key i)
The engine plays your move for you  (key m)
The engine's best moves for you, on or off  (key s)
Puzzles: choose a theme and a rating  (key z)
Help: moving, the panel, the coach, puzzles, the keys  (key ?)
("Who stands better, by the engine, in pawns: + is good for White" "White's share of the game, by the engine's score: half is level" "White's share of the game, by the engine's score: half is level" ())
You play: White  (key w)
You play: Black  (key b)
You play: Both  (key a)
The clock: 1+0
The clock: 3+2
The clock: 5+3
The clock: 10+5
The clock: 15+10
The clock: 30+20
The engine thinks: 1 s  (key 1)
The engine thinks: 2 s  (key 2)
The engine thinks: 5 s  (key 5)
The engine thinks: 10 s  (key 0)
The board: Turn  (key v)
Its look and marks: Choose  (key o)
Sound: off
Sound: soft
Sound: full
Music: off  (key k)
The music softer  (key -)
The music louder  (key +)
The coach: off  (key j)
The engine's thinking: on  (key t)
Suggested moves: off  (key s)
Analysis: off  (key l)
```
