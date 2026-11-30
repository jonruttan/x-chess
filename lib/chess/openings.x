; # x-chess -- a chess engine on x-lang
;
; ## chess/openings.x -- the opening a game is in, by its position
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; lib/chess/openings.tsv names the openings: a line each of ECO, name
; and the key (openings-key) of the position the opening's moves reach, cut
; from lichess's chess-openings (CC0) by tools/openings.sh.  A game is
; named by the deepest of its positions in the table, so moves played
; in another order are named the same.  lib/chess/openings-notes.xon
; holds a note on each of the main families, a form each:
;
;     ("Italian Game" "One of the oldest openings, ..." "...")
;
; the family the part of a name before its colon.

(module chess/openings)

(import x/sys/file)
(import x/sys/bundle)
(import x/codec/xon)
(import x/type/dict)
(import x/core/doors str-byte-sub io-display-to-str)
(import chess/board pos-from-fen pos-key pos-fen pos-copy make!)
(import chess/san move-san)
(import chess/puzzle puzzle-lines)

; The key the table keeps P under: pos-key's, the en passant square
; left out, so that the position a pawn's two-square move reaches is the
; one its moves in another order reach.
(def openings-key
  (fn (_ p) ((fn (_ k) (str-byte-sub k 0 (Str8 last-index-of " " k))) (pos-key p))))

; The path of FILE in the bundle's lib/chess, or () when it was not
; loaded as a bundle.
(def %shipped
  (fn (_ file)
    ((fn (_ root) (if (str? root) (Str8 append root "/lib/chess/" file) ())) (Bundle root "chess"))))

(def openings-path (fn (_) (%shipped "openings.tsv")))
(def openings-notes-path (fn (_) (%shipped "openings-notes.xon")))

; The table at PATH: a Dict of key to (ECO . NAME), or () when it cannot
; be read.
(def openings-load
  (fn (_ path)
    (if (null? path) ()
      (guard (e ())
        (do (def next (puzzle-lines path))
            (def d (Dict make 8192))
            (def go
              (fn (self)
                (def l (next))
                (unless (null? l)
                  (do ((fn (_ f) (when (= (List length f) 3) (d set! (List ref 2 f) (pair (first f) (List ref 1 f)))))
                       (Str8 split "\t" l))
                      (self)))))
            (go)
            d)))))

; The notes at PATH: an alist of family to its lines, or () when they
; cannot be read.
(def openings-notes-load
  (fn (_ path)
    (if (null? path) ()
      (guard (e ())
        (List map (fn (_ f) (pair (first f) (rest f)))
          (List filter (fn (_ f) (if (pair? f) (str? (first f)) #f)) (Xon parse (File read-all path))))))))

; The family of opening NAME: "Italian Game" of "Italian Game: Giuoco
; Piano".
(def openings-family
  (fn (_ name) ((fn (_ i) (if (null? i) name (str-byte-sub name 0 i))) (Str8 index-of ":" name))))

; The move number MOVE of P is played at, as said before it: "7." for
; White's, "7..." for Black's.
(def %number
  (fn (_ p)
    ((fn (_ f) (Str8 append (List ref 5 f) (if (str=? (List ref 1 f) "w") "." "...")))
     (List reject (fn (_ w) (str=? w "")) (Str8 split " " (pos-fen p))))))

; The opening of the game from START played MOVES, in TABLE: (ECO NAME
; PLY FIRST OUT), PLY the number of moves that reached the deepest
; position in the table, FIRST the number that first reached its
; family, OUT the move the game left the book with ("7...h6"), or ""
; while its last position is the deepest.  () when no position of it is
; in the table.
(def openings-of
  (fn (_ table start moves)
    (def p (pos-from-fen start))
    (def found ())
    (def hits ())
    (def out "")
    (def go
      (fn (self ply ms)
        ((fn (_ e) (unless (null? e) (do (set! found (list e ply)) (set! hits (pair (list (openings-family (rest e)) ply) hits)))))
         (table get (openings-key p)))
        (unless (null? ms)
          (do (when (if (null? found) #f (= ply (List ref 1 found)))
                (set! out (Str8 append (%number p) (move-san p (first ms)))))
              (make! p (first ms))
              (self (+ ply 1) (rest ms))))))
    (go 0 moves)
    (if (null? found) ()
      (do (def e (first found))
          (def ply (List ref 1 found))
          (def family (openings-family (rest e)))
          (def first-ply (List ref 1 (List last (List filter (fn (_ h) (str=? (first h) family)) hits))))
          (list (first e) (rest e) ply first-ply (if (= ply (List length moves)) "" out))))))

; The note on FAMILY in NOTES, its lines, or ().  A family that ends
; Accepted or Declined is looked for without it too.
(def openings-note
  (fn (_ notes family)
    (def find (fn (_ f) ((fn (_ e) (if (null? e) () (rest e))) (List find (fn (_ n) (str=? (first n) f)) notes))))
    (def bare
      (match ((Str8 ends? " Accepted" family) (str-byte-sub family 0 (- (Str8 length family) 9)))
             ((Str8 ends? " Declined" family) (str-byte-sub family 0 (- (Str8 length family) 9)))
             (#t family)))
    ((fn (_ n) (if (null? n) (find bare) n)) (find family))))

(provide chess/openings openings-key openings-path openings-notes-path openings-load openings-notes-load openings-family
  openings-of openings-note)
