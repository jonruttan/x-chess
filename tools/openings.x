; # x-chess -- a chess engine on x-lang
;
; ## tools/openings.x -- the opening table x-chess ships, cut from lichess's
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Run by tools/openings.sh.  Reads lichess's chess-openings TSV files
; (ECO, name, PGN, a header line first), named in $OPENINGS_IN, plays
; each line's moves from the start and writes $OPENINGS_OUT: a line each,
; ECO, name and the key of the position the moves reach (openings-key), tabs
; between.  A position reached by more than one line keeps the first.

(import x/sys/file)
(import x/core/doors io-display-to-str int/)
(import chess/base)

(def %fields (fn (_ l) (Str8 split "\t" l)))

; The SAN moves of PGN movetext, the move numbers left out.
(def %sans
  (fn (_ pgn) (List reject (fn (_ w) (if (str=? w "") #t (Str8 ends? "." w))) (Str8 split " " pgn))))

; The key of the position SANS reach from the start, or () when one does
; not read as a legal move.
(def %key-of
  (fn (_ sans)
    (def p (pos-from-fen fen-start))
    (def go
      (fn (self ws)
        (if (null? ws) (openings-key p)
          ((fn (_ m) (if (null? m) () (do (make! p m) (self (rest ws))))) (move-parse p (first ws))))))
    (go sans)))

(def %seen (Dict make 8192))

(def %out ())
(def %count 0)
(def %bad 0)
(def %lines 0)

(def %file!
  (fn (_ path)
    (def next (puzzle-lines path))
    (next)
    (def go
      (fn (self)
        (def l (next))
        (unless (null? l)
          (do ((fn (_ f)
                 (when (= (List length f) 3)
                   ((fn (_ key)
                      (match ((null? key) (set! %bad (+ %bad 1)))
                             ((not (null? (%seen get key))) ())
                             (#t (do (%seen set! key #t)
                                     (set! %count (+ %count 1))
                                     (set! %out (pair (Str8 append (first f) "\t" (List ref 1 f) "\t" key "\n") %out))))))
                    (%key-of (%sans (List ref 2 f))))))
               (%fields l))
              (set! %lines (+ %lines 1))
              (when (= 0 (- %lines (* 50 (int/ %lines 50)))) (Heap collect))
              (self)))))
    (go)))

(List for-each %file! (List reject (fn (_ w) (str=? w "")) (Str8 split " " (Sys getenv "OPENINGS_IN"))))
(File write-all (Sys getenv "OPENINGS_OUT") (Str8 join "" (List reverse %out)))
(display (Str8 append "openings: " (io-display-to-str %count) " positions, " (io-display-to-str %bad) " lines that did not read\n"))
