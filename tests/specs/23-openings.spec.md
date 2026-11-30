# Openings and terms
@weight 2

chess/openings: the opening a game is in, named by the deepest of its
positions in lib/chess/openings.tsv, so that moves played in another
order are named the same; the move it left the book with; and a note
on the main families.  chess/coach: the patterns a move makes, named
as terms, and a line on what each means, said once a game.

## the opening by its position

### named by position, a transposition the same, and out of the book

```chess
(def table (openings-load (openings-path)))
(def play
  (fn (_ sans)
    (def p (pos-from-fen fen-start))
    (List map (fn (_ t) ((fn (_ m) (make! p m) m) (move-parse p t))) sans)))
(def named (fn (_ sans) (openings-of table fen-start (play sans))))
(write (named (list "e4" "e5" "Nf3" "Nc6" "Bc4" "Bc5")))
(newline)
(write (named (list "Nf3" "Nc6" "e4" "e5" "Bc4" "Bc5")))
(newline)
(write (named (list "e4" "e5" "Nf3" "Nc6" "Bc4" "Bc5" "Kf1" "Ke7")))
(newline)
(write (named ()))
```
---
```output
("C50" "Italian Game: Giuoco Piano" 6 5 "")
("C50" "Italian Game: Giuoco Piano" 6 5 "")
("C50" "Italian Game: Giuoco Piano" 6 5 "4.Kf1")
()
```

### a family and its note, Accepted and Declined under the gambit's

```chess
(def notes (openings-notes-load (openings-notes-path)))
(write (list (openings-family "Italian Game: Giuoco Piano") (openings-family "Ruy Lopez")
             (first (openings-note notes "Italian Game"))
             (equal? (openings-note notes "Queen's Gambit Declined") (openings-note notes "Queen's Gambit Accepted"))
             (openings-note notes "Amar Opening")))
```
---
```output
("Italian Game" "Ruy Lopez" "One of the oldest openings, analysed by Polerio and" #t ())
```

## terms

### each pattern found in a position made for it

```chess
(def terms
  (fn (_ fen san)
    (def p (pos-from-fen fen))
    (List map (fn (_ t) (pair (first t) (List map sq-name (rest t)))) (coach-terms p (move-parse p san)))))
(List for-each (fn (_ c) (write (terms (first c) (rest c))) (newline))
  (list (pair "r3k3/8/8/1N6/8/8/8/4K3 w - - 0 1" "Nc7+")
        (pair "4k3/8/2n5/8/8/8/8/4KB2 w - - 0 1" "Bb5")
        (pair "3k3q/8/8/8/8/8/8/R3K3 w - - 0 1" "Ra8+")
        (pair "3q3k/8/8/8/3B4/8/8/3RK3 w - - 0 1" "Bc3")
        (pair "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1" "Ra8#")
        (pair "4k3/8/8/3pP3/8/8/8/4K3 w - d6 0 1" "exd6")
        (pair "4k3/P7/8/8/8/8/8/4K3 w - - 0 1" "a8=Q+")
        (pair "4k3/8/8/8/8/8/8/4K2R w K - 0 1" "O-O")))
(write (List map coach-meaning (list (lit fork) (lit exchange))))
```
---
```output
(('fork "e8" "a8"))
(('pin "c6"))
(('skewer "d8"))
(('discovered "d8"))
(('back-rank))
(('en-passant))
(('promotion))
(('castling))
("A fork: one piece attacks two at once." "The exchange: a rook won for a bishop or a knight.")
```

### the words name them

```chess
(def says
  (fn (_ fen san)
    (def p (pos-from-fen fen))
    (def m (move-parse p san))
    (list (coach-does p (list m) 0) (coach-idea p (list m) 0))))
(List for-each (fn (_ c) (write (says (first c) (rest c))) (newline))
  (list (pair "4k3/8/2n5/8/8/8/8/4KB2 w - - 0 1" "Bb5")
        (pair "3k3q/8/8/8/8/8/8/R3K3 w - - 0 1" "Ra8+")
        (pair "3q3k/8/8/8/3B4/8/8/3RK3 w - - 0 1" "Bc3")
        (pair "6k1/5ppp/8/8/8/8/8/R5K1 w - - 0 1" "Ra8#")))
```
---
```output
("it pins the knight" "Look for a pin.")
("it skewers the king" "Look for a skewer.")
("it uncovers an attack on the queen" "Look for a discovered attack.")
("it mates on the back rank" "There is a mate on the back rank.")
```

## the coach card

### the opening named, and its note while the game is new to it

```chess
(def st (spec-coached fen-start))
(def mine! (fn (_ keys) (spec-keys! st keys) (spec-coach-run! st 2)))
(def theirs!
  (fn (_ san)
    ((fn (_ m) (tui-engine-played! st m (list 0 0 0 0 m ())))
     (move-parse (game-pos (tui-game st)) san))))
(mine! (list "e" "4" (lit enter)))
(theirs! "e5")
(mine! (list "N" "f" "3" (lit enter)))
(theirs! "Nc6")
(mine! (list "B" "c" "4" (lit enter)))
(write (first (rest (spec-view-of st (lit coach)))))
(newline)
(theirs! "Bc5")
(mine! (list "K" "f" "1" (lit enter)))
(write (first (rest (spec-view-of st (lit coach)))))
```
---
```output
("C50 Italian Game" "One of the oldest openings, analysed by Polerio and" "Greco around 1600. The bishop eyes f7." "Bc4 loses 0.30." "Nc3 was a little better.")
("C50 Italian Game: Giuoco Piano" "Out of the book with 4.Kf1." "Kf1 loses 0.40." "Nc3 was a little better.")
```

### a threat's term means once a game

```chess
(def st (spec-coached "7k/8/8/8/3n4/8/8/K3Q3 w - - 0 1"))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(write (spec-view-of st (lit coach)))
(newline)
(spec-keys! st (list "j" "j"))
(spec-rows-find! st 2)
(spec-coach-run! st 2)
(write (spec-view-of st (lit coach)))
```
---
```output
("" ("Black threatens Nc2+: it forks the king and the queen." "A fork: one piece attacks two at once."))
("" ("Black threatens Nc2+: it forks the king and the queen."))
```
