# The coach
@weight 2

chess/coach: what a move and its line do, put in words, and the verdict
on a move against the best from the same position.  chess/tui: with j
on, the best two moves of your position are looked for while you think,
then a threat (the other side's best were you to pass); your move is
judged before the engine replies, by x-chess's own search, your move
alone searched as deep as the best was; and i climbs a ladder, the idea,
the piece, the square.  The searches here are limited to depth 2 or 3,
so what they find is the same every run.

## words

### what a move and its line do

```chess
(def p (pos-from-fen "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1"))
(def q (pos-copy p))
(def fork (List map (fn (_ t) ((fn (_ m) (make! q m) m) (move-parse q t))) (list "Nc7+" "Kd7" "Nxa8")))
(write (list (coach-does p fork 0) (coach-does p (list (first fork)) 0) (coach-idea p fork 0)
             (coach-does p (list (first fork)) (- MATE 3))
             (coach-gain-text 100) (coach-gain-text 170) (coach-gain-text 320) (coach-gain-text 500) (coach-gain-text 900) (coach-gain-text 40)
             (coach-piece-text p (move-from (first fork)))))
```
---
```output
("it forks the king and the rook" "it forks the king and the rook" "Look for a fork." "it mates in 2" "a pawn" "the exchange" "a piece" "a rook" "a queen" "" "The knight on b5")
```

### the verdict by what a move lost

```chess
(write (List map (fn (_ l) (coach-verdict l #f)) (list 0 69 70 149 150 299 300)))
(write (coach-verdict 500 #t))
```
---
```output
('good 'good 'inaccuracy 'inaccuracy 'mistake 'mistake 'blunder)'best
```

### a move judged from rows: the better move, the answer, and their arrows

```chess
(def p (pos-from-fen fen-start))
(def mv (fn (_ pos t) (move-parse pos t)))
(def after ((fn (_ q) (make! q (mv p "f3")) q) (pos-copy p)))
(def best (list 30 (mv p "e4") (list (mv p "e4"))))
(def mine (list -400 (mv p "f3") (list (mv p "f3") (mv after "e5"))))
(write (coach-judge p (mv p "f3") best () mine))
(newline)
; a move that lets the other side mate: the mate counted for them
(write (List ref 1 (coach-judge p (mv p "f3") best () (list (- 0 (- MATE 2)) (mv p "f3") (list (mv p "f3"))))))
```
---
```output
('blunder ("f3 loses 4.30." "e5 answers it." "e4 was better.") ((100 68 'answer) (20 52 'better)))
("f3 allows mate in 1." "e4 was better.")
```

## the coach in a game

### a blunder after a book move is judged: Ba6 is answered by Nxa6

```chess
(def st (spec-coached fen-start))
(spec-keys! st (list "e" "4" (lit enter)))
(write (first (spec-view-of st (lit coach))))
(spec-coach-run! st 2)
(display "\n")
(tui-engine-played! st (move-parse (game-pos (tui-game st)) "e5") (list 0 0 0 0 (move-parse (game-pos (tui-game st)) "e5") ()))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(spec-keys! st (list "B" "a" "6" (lit enter)))
(spec-coach-run! st 2)
(write (spec-view-of st (lit coach)))
(display "\n")
(write (spec-arrows st))
(display "\n")
(write (tui-engine-to-move? st))
```
---
```output
"judging"
("Blunder" ("C20 King's Pawn Game" "Out of the book with 2.Ba6." "Ba6 loses 3.30." "Nxa6 answers it: it wins a piece." "Nf3 was better."))
(("b8" "a6" 'answer))
#t
```

### the only good move: the queen taken back

```chess
(def st (spec-coached "3rk3/8/8/8/8/8/3q4/3QK3 w - - 0 1"))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(spec-keys! st (list "Q" "x" "d" "2" (lit enter)))
(spec-coach-run! st 2)
(write (spec-view-of st (lit coach)))
```
---
```output
("Only move" ("Qxd2 was the only good move: it wins a rook." "The next best, Kf1, loses 14.00."))
```

### a threat said and arrowed on your move; none looked for in check

```chess
(def st (spec-coached "rnb1k1nr/pppp1ppp/8/2b1p3/4P2q/2N5/PPPP1PPP/R1BQKBNR w KQkq - 0 1"))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(write (spec-view-of st (lit coach)))
(display "\n")
(write (spec-arrows st))
(display "\n")
(def checked (spec-coached "4k3/8/8/8/8/8/3q4/4K3 w - - 0 1"))
(spec-rows-find! checked 2)
(write (tui-coach-wanted checked))
```
---
```output
("" ("Black threatens mate: Qxf2#."))
(("h4" "f2" 'threat))
()
```

### the coach card in the panel

```chess
(def st (spec-coached "rnb1k1nr/pppp1ppp/8/2b1p3/4P2q/2N5/PPPP1PPP/R1BQKBNR w KQkq - 0 1"))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(def s (Screen make 30 100))
(spec-draw! st s)
(display (spec-rows s (list 6 7 8)))
```
---
```output
                                                              Coach
                                                              Black threatens mate: Qxf2#.
6
```

## the hint ladder

### in a game: the idea, the piece, then the move, the loop searching first

```chess
(def st (tui-make (list (pair (lit fen) "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1") (pair (lit side) (lit white)))))
(def before (tui-loop-key? st "i"))
(def r (search-best (game-pos (tui-game st)) 3 0 0 (fn (_) #f) (fn (_ r) ())))
(tui-hint! st (List ref 4 r) r)
(def say (fn (_) (rest (Assoc find (lit msg) (tui-view st)))))
(def one (list (say) (rest (Assoc find (lit spot) (tui-view st)))))
(def after (tui-loop-key? st "i"))
(tui-key! st "i")
(def two (list (say) (sq-name (rest (Assoc find (lit spot) (tui-view st))))))
(tui-key! st "i")
(tui-key! st "i")
(write (list before after one two (say) (spec-arrows st)))
```
---
```output
(#t #f ("Hint: Look for a fork.  i again for more." -1) ("Hint: The knight on b5.  i again for more." "b5") "Hint: Nc7+" (("b5" "c7" 'hint)))
```

### in a puzzle: the theme first, then the piece and the square, and the prompt keeps the theme back

```chess
(def fork (List find (fn (_ z) (puzzle-has? z "fork")) (puzzle-set)))
(def st (tui-make (list (pair (lit puzzles) (puzzle-list-source (list fork))))))
(def say (fn (_) (rest (Assoc find (lit msg) (tui-view st)))))
(def prompt (say))
(tui-key! st "i")
(def one (say))
(tui-key! st "i")
(def two (say))
(tui-key! st "i")
(write (list prompt (puzzle-title fork) one two (say)))
```
---
```output
("A puzzle: The king and the queen: White to move." "A fork: The king and the queen" "Hint: A fork.  i again for more." "Hint: The knight on d5.  i again for more." "Hint: Nc7+")
```
