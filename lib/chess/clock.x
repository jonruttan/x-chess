; # x-chess -- a chess engine on x-lang
;
; ## chess/clock.x -- a chess clock: each side's time, and the engine's share of it
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A time control is (BASE . INC) in milliseconds: the time each side
; starts with and what a move made adds to the mover's (Fischer's
; increment).  It is written M+S, minutes and seconds: 5+3.
;
; A clock is a Vector: 0 the base, 1 the increment, 2 and 3 white's and
; black's time left, 4 the side whose time runs (0 white, 8 black) or
; -1, 5 the time it began running from, 6 the times left before each
; move made, newest first, for taking moves back.  The time is any count
; of milliseconds the caller keeps: the clock is only ever handed NOW.

(module chess/clock)

(import x/core/doors io-display-to-str int/ int% int*)
(import chess/board parse-int)

; The control TEXT says, M+S or M: (BASE . INC), or () when it says none.
(def clock-control
  (fn (_ text)
    (def parts (if (str? text) (Str8 split "+" text) ()))
    (def mins (if (null? parts) () (parse-int (first parts))))
    (def secs (match ((null? parts) ())
                     ((null? (rest parts)) 0)
                     ((null? (rest (rest parts))) (parse-int (first (rest parts))))
                     (#t ())))
    (if (if (number? mins) (if (number? secs) (if (< 0 mins) (not (< secs 0)) #f) #f) #f)
      (pair (* mins 60000) (* secs 1000))
      ())))

; Control C as written: 5+3.
(def clock-control-text
  (fn (_ c) (Str8 append (io-display-to-str (int/ (first c) 60000)) "+" (io-display-to-str (int/ (rest c) 1000)))))

; A clock of control C, neither side's time running.
(def clock-make
  (fn (_ c) (Vector of (first c) (rest c) (first c) (first c) -1 0 ())))

(def %slot (fn (_ side) (if (= side 0) 2 3)))

(def clock-base (fn (_ k) (Vector ref 0 k)))
(def clock-increment (fn (_ k) (Vector ref 1 k)))
(def clock-running (fn (_ k) (Vector ref 4 k)))

; What SIDE has left at NOW, its time running counted.
(def clock-left
  (fn (_ k side now)
    (def left (Vector ref (%slot side) k))
    (if (= (Vector ref 4 k) side) (- left (- now (Vector ref 5 k))) left)))

; The time running stopped at NOW, what it used taken from its side.
(def clock-stop!
  (fn (_ k now)
    (def side (Vector ref 4 k))
    (unless (< side 0)
      (do (Vector set! (%slot side) (clock-left k side now) k)
          (Vector set! 4 -1 k)))))

; SIDE's time runs from NOW; the other's, if it ran, stops.
(def clock-start!
  (fn (_ k side now)
    (clock-stop! k now)
    (Vector set! 4 side k)
    (Vector set! 5 now k)))

; SIDE has moved at NOW: the times before kept for clock-undo!, its time
; stopped and the increment added when it was running, and the other
; side's time running.
(def clock-moved!
  (fn (_ k side now)
    (def ran (= (Vector ref 4 k) side))
    (Vector set! 6 (pair (pair (Vector ref 2 k) (Vector ref 3 k)) (Vector ref 6 k)) k)
    (clock-stop! k now)
    (when ran (Vector set! (%slot side) (+ (Vector ref (%slot side) k) (Vector ref 1 k)) k))
    (clock-start! k (- 8 side) now)))

; The last move made taken back: the times as they were before it, no
; time running.
(def clock-undo!
  (fn (_ k)
    (Vector set! 4 -1 k)
    (def h (Vector ref 6 k))
    (unless (null? h)
      (do (Vector set! 2 (first (first h)) k)
          (Vector set! 3 (rest (first h)) k)
          (Vector set! 6 (rest h) k)))))

; Whether SIDE's time has run out at NOW.
(def clock-fallen? (fn (_ k side now) (not (< 0 (clock-left k side now)))))

; MS of time left as a clock shows it: 4:32, 1:02:05 from an hour, and
; tenths under ten seconds, 9.4.  None left is 0.0.
(def clock-text
  (fn (_ ms)
    (def t (if (< ms 0) 0 ms))
    (def s (int/ t 1000))
    (def two (fn (_ n) (Str8 pad-left 2 #\0 (io-display-to-str n))))
    (match ((< s 10) (Str8 append (io-display-to-str s) "." (io-display-to-str (int/ (int% t 1000) 100))))
           ((< s 3600) (Str8 append (io-display-to-str (int/ s 60)) ":" (two (int% s 60))))
           (#t (Str8 append (io-display-to-str (int/ s 3600)) ":" (two (int% (int/ s 60) 60)) ":" (two (int% s 60)))))))

; Whether MS left is short: under ten seconds, where the tenths are shown.
(def clock-low? (fn (_ ms) (< ms 10000)))

; How long to think, in milliseconds, with LEFT on the clock, INC added a
; move and TOGO moves to make in it (30 when unknown): LEFT over two more
; than TOGO (over 30 for a TOGO under 1) and three quarters of the
; increment, never under 50, never more than half of what is left.
(def clock-budget
  (fn (_ left inc togo)
    ((fn (_ ms) (if (< (int/ left 2) ms) (int/ left 2) ms))
     ((fn (_ ms) (if (< ms 50) 50 ms)) (+ (int/ left (if (< togo 1) 30 (+ togo 2))) (int/ (int* inc 3) 4))))))

; The togo clock-budget takes when no count of moves is given.
(def clock-togo 30)

(provide chess/clock clock-control clock-control-text clock-make clock-base clock-increment clock-running clock-left
  clock-start! clock-stop! clock-moved! clock-undo! clock-fallen? clock-text clock-low? clock-budget clock-togo)
