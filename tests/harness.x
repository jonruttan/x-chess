; # x-chess -- a chess engine on x-lang
;
; ## tests/harness.x -- what the spec harness adds to the dialect
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The bundle kit's generator writes tests/lib/harness.gen.x: the dialect
; bundle.xon declares, the bundle's lib/ on the import path, then this file.
(import chess/base)
(import x/sys/gc)

; The engine opens from its built-in book, a random line; the specs
; play from none unless they ask, so a move the engine makes is the
; search's and the same every run.
(book-use! ())

; What RUN, uci-run or play-run with its other arguments given, writes
; when it reads LINES: the IO it is handed reads them in turn, then the
; end of input, and nothing is ever waiting while it thinks.  The heap
; is collected first: x collects only when asked, and a spec file's
; cases run in one process.
(def spec-session
  (fn (_ run lines)
    (Heap collect)
    (def in lines)
    (def out ())
    (def io (list (fn (_ . prompt) (if (null? in) () ((fn (_ l) (set! in (rest in)) l) (first in))))
                  (fn (_ text) (set! out (pair text out)))
                  (fn (_) #f)))
    (run io)
    (Str8 join "" (List reverse out))))

; Each line of TEXT written as a line of its own, so a spec's expected
; output can be the whole of it.
(def spec-lines
  (fn (_ text) (List for-each (fn (_ l) (display l) (display "\n")) (Str8 split "\n" text))))

; TEXT with what changes from run to run taken out: an info line's time
; and nps, and the statistics after a move an engine plays or suggests
; and after a line of its thinking.
(def spec-untimed
  (fn (_ text)
    (def drop-timing
      (fn (self ws)
        (match ((null? ws) ())
               ((if (str=? (first ws) "time") #t (str=? (first ws) "nps")) (self (rest (rest ws))))
               (#t (pair (first ws) (self (rest ws)))))))
    (def cut-stats
      (fn (_ l)
        (def at (Str8 split "  (" l))
        (if (null? (rest at)) l (first at))))
    (Str8 join "\n"
      (List map
        (fn (_ l)
          (match ((Str8 starts? "info depth" l) (Str8 join " " (drop-timing (Str8 split " " l))))
                 ((Str8 includes? " plays " l) (cut-stats l))
                 ((Str8 includes? " suggests " l) (cut-stats l))
                 ((Str8 starts? "  " l) (cut-stats l))
                 (#t l)))
        (Str8 split "\n" text)))))

; The board interface's helpers: ROWS of SCREEN as text, right-trimmed
; and joined by newlines; ST drawn on SCREEN, the heap collected first,
; as the interface's loop does; KEYS pressed in ST; and ST's moves in
; long algebraic.
(import x/tui/screen)

(def spec-rows
  (fn (_ screen rows)
    (Str8 join "\n" (List map (fn (_ i) (Str8 trim-right (Screen row-text screen i))) rows))))

(def spec-draw!
  (fn (_ st screen)
    (Heap collect)
    (tui-draw! st screen)))

(def spec-keys! (fn (_ st keys) (List for-each (fn (_ k) (tui-key! st k)) keys)))

(def spec-moves (fn (_ st) (List map move-uci (game-moves (tui-game st)))))

; The coach's helpers: every search the coach of ST wants, made to depth
; D at most and reported, as the loops make them; the suggestion rows
; ST wants for the game's position, found to depth D; the view's coach
; card, its arrows with their squares named, the message; and a board
; coached from FEN, white yours.
(def spec-coach-run!
  (fn (self st d)
    (def w (tui-coach-wanted st))
    (unless (null? w)
      (tui-coach-found! st w
        (search-excluding (List ref 1 w) (List ref 2 w) (if (< d (List ref 3 w)) d (List ref 3 w)) 0 0 (fn (_) #f) (fn (_ r) ())))
      (Heap collect)
      (self st d))))

(def spec-rows-find!
  (fn (self st d)
    (def go
      (fn (self k)
        (def w (tui-suggest-wanted st))
        (unless (null? w)
          (search-excluding (first w) (rest w) d 0 0 (fn (_) #f) (fn (_ r) (tui-suggestion! st (first w) k r)))
          (Heap collect)
          (self (+ k 1)))))
    (go 0)))

(def spec-view-of (fn (_ st k) (rest (Assoc find k (tui-view st)))))

(def spec-arrows
  (fn (_ st) (List map (fn (_ a) (list (sq-name (first a)) (sq-name (List ref 1 a)) (List ref 2 a))) (spec-view-of st (lit arrows)))))

(def spec-coached (fn (_ fen) (tui-make (list (pair (lit coach) #t) (pair (lit fen) fen) (pair (lit side) (lit white))))))

; A time source for the board's (now) option: each read answers the next of
; TIMES, in milliseconds, and the last once they run out, so a puzzle's
; solve time is the same every run.
(def spec-clock
  (fn (_ times)
    (def left times)
    (fn (_) ((fn (_ t) (unless (null? (rest left)) (set! left (rest left))) t) (first left)))))

; The lines of the box KEYS open in ST that begin with one of STARTS,
; each box closed again after.
(def spec-box-lines
  (fn (_ st keys starts)
    (spec-keys! st keys)
    (def items (rest (Assoc find (lit choice) (tui-view st))))
    (spec-keys! st (List map (fn (_ k) (lit escape)) keys))
    (List filter (fn (_ l) (List any? (fn (_ s) (Str8 starts? s l)) starts)) (List map first items))))

; A scratch file's path, the file there and empty.
(def spec-scratch
  (fn (_ prefix) ((fn (_ t) (File close (first t)) (rest t)) (File temp prefix))))

; What ST's settings box, board box and puzzles box say of each setting.
(def spec-setting-lines
  (fn (_ st)
    (List append (spec-box-lines st (list ",") (list "w b a" "1 2 5 0" "j " "s "))
                 (spec-box-lines st (list "," "o") (list "c " "k " "m " "x " "g " "d " "p "))
                 (spec-box-lines st (list "z") (list "o " "u ")))))

; TEXT's characters, each a key to press.
(def spec-chars
  (fn (_ text) (List map (fn (_ i) (Str8 slice i (+ i 1) text)) (List range 0 (Str8 length text)))))
