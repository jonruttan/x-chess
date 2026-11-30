# The chess clock
@weight 1

chess/clock keeps each side's time on a time control, BASE+INC, and
says how much of it the engine thinks; chess/tui plays a game on one.
The board's cases set its time by hand: `at!` says what the time source
answers, in milliseconds.

## the clock

### a control written M+S or M, and written back

```chess
(write (list (List map clock-control (list "5+3" "10" "0+5" "5+x" "" "5+3+1"))
             (clock-control-text (pair 900000 10000))))
```
---
    (((300000 . 3000) (600000 . 0) () () () ()) "15+10")

### time left as shown: minutes and seconds, hours past one, tenths under ten seconds

```chess
(write (list (List map clock-text (list 272000 9400 0 -50 3725000 59999 10000 9999))
             (clock-low? 9999) (clock-low? 10000)))
```
---
    (("4:32" "9.4" "0.0" "0.0" "1:02:05" "0:59" "0:10" "9.9") #t #f)

### a move stops the mover's time, adds its increment and starts the other's; undo puts both back

White runs from 0, moves at 2000 and gets 3 s; black runs from then.
Taken back, both have their 5 minutes and neither runs.  A move made
while the mover's time did not run adds nothing.

```chess
(def k (clock-make (pair 300000 3000)))
(clock-start! k 0 0)
(def a (clock-left k 0 1500))
(clock-moved! k 0 2000)
(def b (list (clock-left k 0 3000) (clock-left k 8 3000) (clock-running k)))
(clock-undo! k)
(def c (list (clock-left k 0 9000) (clock-left k 8 9000) (clock-running k)))
(clock-moved! k 0 9000)
(write (list a b c (clock-left k 0 9500) (clock-fallen? k 8 308999) (clock-fallen? k 8 309000)))
```
---
    (298500 (301000 299000 8) (300000 300000 -1) 300000 #f #t)

### the engine's share: a thirty-second of what is left and three quarters of the increment, at most half of it

```chess
(write (list (clock-budget 300000 3000 clock-togo) (clock-budget 80 0 clock-togo) (clock-budget 60000 0 0)))
```
---
    (11625 40 2000)

## on the board

### the clocks end the strips; the side to move's runs once the game's first move is made

The game is 5+3.  Nothing runs before e4; then black's time does, the
engine's share of it is what it thinks, and an outside engine is told
both clocks.  Black's reply at 10 s adds its 3 s and starts white's.

```chess
(def t (Vector of 0))
(def at! (fn (_ ms) (Vector set! 0 ms t)))
(def st (tui-make (list (pair (lit now) (fn (_) (Vector ref 0 t))) (pair (lit clock) "5+3"))))
(def s (Screen make 30 100))
(spec-draw! st s)
(spec-lines (spec-rows s (list 0 26)))
(spec-keys! st (list "e" "4" (lit enter)))
(at! 4000)
(spec-draw! st s)
(spec-lines (spec-rows s (list 0 26)))
(write (list (rest (Assoc find (lit clocks) (tui-view st))) (tui-think-ms st) (tui-think-times st)))
(display "\n")
(at! 10000)
(tui-engine-played! st (move-parse (game-pos (tui-game st)) "e5"))
(at! 12500)
(spec-draw! st s)
(spec-lines (spec-rows s (list 0 26)))
```
---
```output
   ●  x-chess (Black)                                5:00     Playing x-chess · 5+3 clock
   ○  You (White)                                    5:00
   ●  x-chess (Black)                                4:56     Playing x-chess · 5+3 clock
   ○  You (White)                                    5:00
((("4:56" #t #f) ("5:00" #f #f)) 11500 (300000 296000 3000 3000))
   ●  x-chess (Black)                                4:53     Playing x-chess · 5+3 clock
   ○  You (White)                                    4:57
```

### off a clock the strips are as they were and the engine thinks its time a move

```chess
(def st (tui-make ()))
(spec-keys! st (list "e" "4" (lit enter)))
(write (list (rest (Assoc find (lit clocks) (tui-view st))) (tui-think-ms st) (tui-think-times st) (tui-tick! st) (tui-pace st)))
```
---
    ((() ()) 5000 () #f "5 s a move")

### a flag falls: the game is lost on time, the engine's move found after is not made, and the game saves so

```chess
(def t (Vector of 0))
(def at! (fn (_ ms) (Vector set! 0 ms t)))
(def st (tui-make (list (pair (lit now) (fn (_) (Vector ref 0 t))) (pair (lit clock) "1+0"))))
(spec-keys! st (list "e" "4" (lit enter)))
(at! 59950)
(def before (list (tui-tick! st) (tui-fell? st)))
(at! 60000)
(def fell (list (tui-tick! st) (tui-fell? st) (tui-engine-to-move? st)))
(tui-engine-played! st (move-parse (game-pos (tui-game st)) "e5"))
(def s (Screen make 30 100))
(spec-draw! st s)
(def path (spec-scratch "/tmp/x-chess-clock-"))
(spec-keys! st (spec-chars (Str8 append ":save " path)))
(spec-keys! st (list (lit enter)))
(write (list before fell (spec-moves st) (rest (Assoc find (lit result) (tui-view st)))))
(display "\n")
(spec-lines (spec-rows s (list 0 28)))
(display (File read-all path))
(File unlink path)
```
---
```output
((#t #f) ('fell #t #f) ("e2e4") "1-0")
   ●  x-chess (Black)                                 0.0     Playing x-chess · 1+0 clock
White wins on time.  n starts a new game, u takes a move back.
[Event "x-chess game"]
[TimeControl "60+0"]
[Termination "time forfeit"]
[Result "1-0"]

1. e4 1-0
```

### taken back after the flag fell, the game goes on with the clocks as they were

```chess
(def t (Vector of 0))
(def at! (fn (_ ms) (Vector set! 0 ms t)))
(def st (tui-make (list (pair (lit now) (fn (_) (Vector ref 0 t))) (pair (lit clock) "1+0"))))
(spec-keys! st (list "e" "4" (lit enter)))
(at! 60000)
(tui-tick! st)
(spec-keys! st (list "u"))
(write (list (tui-fell? st) (spec-moves st) (rest (Assoc find (lit clocks) (tui-view st))) (rest (Assoc find (lit msg) (tui-view st)))))
```
---
    (#f () (("1:00" #f #f) ("1:00" #f #f)) "Taken back.")

### the flag of a side whose opponent has only a king falls to a draw

```chess
(def t (Vector of 0))
(def at! (fn (_ ms) (Vector set! 0 ms t)))
(def st (tui-make (list (pair (lit now) (fn (_) (Vector ref 0 t))) (pair (lit clock) "1+0")
                        (pair (lit side) (lit both)) (pair (lit fen) "7k/8/8/8/8/8/8/KQ6 w - - 0 1"))))
(spec-keys! st (list "Q" "b" "3" (lit enter)))
(at! 1000)
(spec-keys! st (list "K" "g" "7" (lit enter)))
(at! 61000)
(write (list (tui-tick! st) (rest (Assoc find (lit result) (tui-view st))) (rest (Assoc find (lit msg) (tui-view st)))))
```
---
    ('fell "1/2-1/2" "Drawn on time against a lone king.  n starts a new game, u takes a move back.")

### a box shown stops the time running, and it runs again once the box is closed

```chess
(def t (Vector of 0))
(def at! (fn (_ ms) (Vector set! 0 ms t)))
(def st (tui-make (list (pair (lit now) (fn (_) (Vector ref 0 t))) (pair (lit clock) "1+0"))))
(def top (fn (_) (first (rest (Assoc find (lit clocks) (tui-view st))))))
(spec-keys! st (list "e" "4" (lit enter)))
(at! 1000)
(spec-keys! st (list ","))
(at! 5000)
(def shown (top))
(spec-keys! st (list (lit escape)))
(at! 6000)
(write (list shown (top)))
```
---
    (("0:59" #f #f) ("0:58" #t #f))

## choosing one

### the settings box: c steps through the controls, a pill picks one, and the choice is kept

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(def lines (fn (_) (spec-box-lines st (list ",") (list "c " "1 2 5 0"))))
(def off (lines))
(spec-keys! st (list "," "c" (lit escape)))
(def said (rest (Assoc find (lit msg) (tui-view st))))
(def on (lines))
(spec-keys! st (list ","))
(def pills (List map first (List ref 3 (List find (fn (_ i) (str=? (List ref 1 i) "The clock")) (rest (Assoc find (lit choice) (tui-view st)))))))
(spec-keys! st (list (list (lit clock) "15+10") (lit escape)))
(write (list off said on pills))
(display "\n")
(display (File read-all path))
(write (rest (Assoc find (lit clocks) (tui-view (tui-make (list (pair (lit settings) path)))))))
(File unlink path)
```
---
```output
(("c        the clock: off" "1 2 5 0  the engine thinks 5 s") "Playing on a 1+0 clock." ("c        the clock: 1+0" "1 2 5 0  the engine thinks by the clock") ("off" "1+0" "3+2" "5+3" "10+5" "15+10" "30+20"))
(clock "15+10")
(("15:00" #f #f) ("15:00" #f #f))
```

### :clock: chosen during a game it is the next game's; alone it says the clock

```chess
(def st (tui-make ()))
(def msg (fn (_) (rest (Assoc find (lit msg) (tui-view st)))))
(def clocks (fn (_) (rest (Assoc find (lit clocks) (tui-view st)))))
(def command! (fn (_ text) (spec-keys! st (List append (list ":") (spec-chars text) (list (lit enter))))))
(spec-keys! st (list "e" "4" (lit enter)))
(command! "clock 5+3")
(def later (list (msg) (clocks)))
(spec-keys! st (list "n"))
(def fresh (clocks))
(command! "clock")
(def said (msg))
(command! "clock 7")
(def seven (list (msg) (clocks)))
(command! "clock x")
(write (list later fresh said seven (msg)))
```
---
    (("Playing on a 5+3 clock from the next game." (() ())) (("5:00" #f #f) ("5:00" #f #f)) "The clock is 5+3." ("Playing on a 7+0 clock." (("7:00" #f #f) ("7:00" #f #f))) "clock takes minutes and seconds added a move, M+S, or off")

### --clock on the command line

```chess
(write (List map (fn (_ v) (chess-options (list "--clock" v) ())) (list "5+3" "off" "5" "x")))
```
---
    ((('clock . "5+3")) (('clock . #f)) (('clock . "5")) (('error . "--clock takes minutes and seconds added a move, M+S, or off")))

## another engine

### an outside engine is told both clocks in place of a time a move

```chess
(def log (spec-scratch "/tmp/x-chess-go-"))
(def pl (player-start (Str8 append "sh " (Sys getenv "CHESS_TESTS") "/fake-engine.sh e7e5 " log)))
(def g (game-new ()))
(game-play! g (move-parse (game-pos g) "e4"))
(player-think pl g 64 1000 (fn (_) #f) (fn (_ r) ()) (list 60000 59000 0 0))
(player-think pl g 2 1000 (fn (_) #f) (fn (_ r) ()))
(player-think pl g 2 1000 (fn (_) #f) (fn (_ r) ()) ())
(player-quit! pl)
(display (File read-all log))
(File unlink log)
```
---
```output
go depth 64 wtime 60000 btime 59000 winc 0 binc 0
go depth 2 movetime 1000
go depth 2 movetime 1000
```
