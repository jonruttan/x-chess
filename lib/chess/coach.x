; # x-chess -- a chess engine on x-lang
;
; ## chess/coach.x -- what the coach says of a move and its line
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The words the coach puts to a search's findings, kept apart from the
; board view (chess/tui), which decides what to search and when.  A
; line is a list of moves from a position; a score is the side to
; move's, in centipawns, as chess/search gives it.
;
; What a move does is read from the move and its line only: a mate, the
; material the line wins, else what the move itself is (a capture, a
; check, castling, a promotion).

(module chess/coach)

(import x/core/doors io-display-to-str int/)
(import chess/board PAWN KNIGHT BISHOP ROOK QUEEN KING FLAG-EP FLAG-CASTLE move-flags move-from move-to move-promo
  pos-piece pos-side pos-copy pos-fen pos-from-fen piece-kind make! in-check? sq-name)
(import chess/pst pst-worth)
(import chess/search mate-score? mate-in)
(import chess/san move-san)

; How much a move loses, from these many centipawns, before it is an
; inaccuracy, a mistake, a blunder.  A threat is one that gains at least
; a mistake's worth.
(def coach-inaccuracy 70)
(def coach-mistake 150)
(def coach-blunder 300)

(def %kind-names (list "" "pawn" "knight" "bishop" "rook" "queen" "king"))

; The kind of piece on SQ of P as said: "knight".
(def coach-kind-name (fn (_ p sq) (List ref (piece-kind (pos-piece p sq)) %kind-names)))

; "The knight on f3": the piece on SQ of P.
(def coach-piece-text (fn (_ p sq) (Str8 append "The " (coach-kind-name p sq) " on " (sq-name sq))))

; What side S has on P, in centipawns, kings aside.
(def %material
  (fn (_ p s)
    (List fold
      (fn (_ sum i)
        ((fn (_ pc) (if (if (< 0 pc) (= (- pc (piece-kind pc)) s) #f) (+ sum (pst-worth (piece-kind pc))) sum))
         (pos-piece p (+ (* (int/ i 8) 16) (- i (* 8 (int/ i 8)))))))
      0 (List range 0 64))))

; The material LINE wins for P's side to move, played out on a copy.
(def coach-line-gain
  (fn (_ p line)
    (def s (pos-side p))
    (def q (pos-copy p))
    (def before (- (%material q s) (%material q (- 8 s))))
    (List for-each (fn (_ m) (make! q m)) line)
    (- (- (%material q s) (%material q (- 8 s))) before)))

; GAIN as said: "a pawn", "the exchange", "a piece", "a rook", "a
; queen", or "" for less than half a pawn.  Each is the worth of what is
; won, less half a pawn's.
(def %gains
  (list (pair QUEEN "a queen") (pair ROOK "a rook") (pair KNIGHT "a piece") (pair (lit exchange) "the exchange") (pair PAWN "a pawn")))

(def %gain-worth
  (fn (_ k) (if (eq? k (lit exchange)) (- (pst-worth ROOK) (pst-worth BISHOP)) (pst-worth k))))

(def coach-gain-text
  (fn (_ gain)
    ((fn (_ g) (if (null? g) "" (rest g)))
     (List find (fn (_ g) (not (< gain (- (%gain-worth (first g)) (int/ (pst-worth PAWN) 2))))) %gains))))

; What move M of P does, the first of LINE, scored SCORE for P's side to
; move: "it mates in 2", "it wins a knight", "it takes the rook", "it
; checks", "it castles", "it promotes", or "".
(def coach-does
  (fn (_ p line score)
    (def m (first line))
    (def taken (if (< 0 (move-flags m)) (if (= 1 (move-flags m)) PAWN 0) 0))
    (def victim (piece-kind (pos-piece p (move-to m))))
    (def gain (coach-gain-text (coach-line-gain p line)))
    (def checks ((fn (_ q) (make! q m) (in-check? q)) (pos-copy p)))
    (match
      ((if (mate-score? score) (< 0 score) #f) (Str8 append "it mates in " (io-display-to-str (mate-in score))))
      ((not (str=? gain "")) (Str8 append "it wins " gain))
      ((< 0 victim) (Str8 append "it takes the " (List ref victim %kind-names)))
      ((= taken PAWN) "it takes the pawn")
      (checks "it checks")
      ((= (move-flags m) FLAG-CASTLE) "it castles")
      ((< 0 (move-promo m)) "it promotes")
      (#t ""))))

; The first move of LINE in P as SAN, WHAT said of it, then what it does
; after a colon when there is something to say: "Nf3 was better: it
; wins a pawn."
(def %san-does
  (fn (_ p line score what)
    ((fn (_ d) (Str8 append (move-san p (first line)) what (if (str=? d "") "" (Str8 append ": " d)) "."))
     (coach-does p line score))))

; The verdict on a move that lost LOSS centipawns: best, good,
; inaccuracy, mistake or blunder.  BEST? is whether it was the best.
(def coach-verdict
  (fn (_ loss best?)
    (match (best? (lit best))
           ((< (- coach-blunder 1) loss) (lit blunder))
           ((< (- coach-mistake 1) loss) (lit mistake))
           ((< (- coach-inaccuracy 1) loss) (lit inaccuracy))
           (#t (lit good)))))

(def coach-verdict-text
  (fn (_ v)
    (match ((eq? v (lit best)) "Best move") ((eq? v (lit only)) "Only move") ((eq? v (lit good)) "Good")
           ((eq? v (lit inaccuracy)) "Inaccuracy") ((eq? v (lit mistake)) "Mistake") (#t "Blunder"))))

; LOSS centipawns as said: "1.20".
(def %pawns
  (fn (_ loss)
    (Str8 append (io-display-to-str (int/ loss 100)) "."
      ((fn (_ c) (Str8 append (if (< c 10) "0" "") (io-display-to-str c))) (- loss (* 100 (int/ loss 100)))))))

; What the coach says of move M of P, judged by search rows of P, each
; (SCORE MOVE LINE) for P's side to move, best first: BEST the best row,
; NEXT the next best or (), MINE M's own row or () when M is BEST's.
; Answers (VERDICT LINES ARROWS), an arrow (FROM TO KIND).
(def coach-judge
  (fn (_ p m best next mine)
    (def after ((fn (_ q) (make! q m) q) (pos-copy p)))
    (def san (move-san p m))
    (def only? (if (null? next) #f (< (- coach-mistake 1) (- (first best) (first next)))))
    (def does ((fn (_ d) (if (str=? d "") "" (Str8 append ": " d))) (coach-does p (List ref 2 best) (first best))))
    (if (null? mine)
      (match
        ((null? next) (list (lit only) (list (Str8 append san " was the only move" does ".")) ()))
        (only? (list (lit only)
                 (list (Str8 append san " was the only good move" does ".")
                       (Str8 append "The next best, " (move-san p (List ref 1 next)) ", loses "
                         (%pawns (- (first best) (first next))) "."))
                 ()))
        (#t (list (lit best) (list (Str8 append san " is the engine's choice too" does ".")) ())))
      (do (def loss (%max 0 (- (first best) (first mine))))
          (def v (coach-verdict loss #f))
          (def reply (if (null? (rest (List ref 2 mine))) () (rest (List ref 2 mine))))
          (def better (List ref 2 best))
          (def better-line (%san-does p better (first best) (if (eq? v (lit good)) " was a little better" " was better")))
          (def answer-line (if (null? reply) () (%san-does after reply (- 0 (first mine)) " answers it")))
          (def mated (if (mate-score? (first mine)) (< (first mine) 0) #f))
          (list v
            (List append
              (list (Str8 append san (if mated (Str8 append " allows mate in " (io-display-to-str (- 0 (mate-in (first mine))))) (Str8 append " loses " (%pawns loss))) "."))
              (if (if (eq? v (lit good)) #t (null? answer-line)) () (list answer-line))
              (list better-line))
            (List append
              (if (if (eq? v (lit good)) #t (null? reply)) () (list (list (move-from (first reply)) (move-to (first reply)) (lit answer))))
              (list (list (move-from (first better)) (move-to (first better)) (lit better)))))))))

(def %max (fn (_ a b) (if (< a b) b a)))

; P with the other side to move, as if the side to move passed: for a
; threat search.  () when the side to move is in check, which no pass
; leaves legal.
(def coach-passed
  (fn (_ p)
    (if (in-check? p) ()
      ((fn (_ f) (pos-from-fen (Str8 join " " (list (List ref 0 f) (if (str=? (List ref 1 f) "w") "b" "w") (List ref 2 f) "-" (List ref 4 f) (List ref 5 f)))))
       (List reject (fn (_ w) (str=? w "")) (Str8 split " " (pos-fen p)))))))

; The threat a search of PASSED (coach-passed's) found, given its report
; R and SCORE, the best score of the side whose move it really is: when
; it gains a mistake's worth or more, (LINE ARROWS), else ().
(def coach-threat
  (fn (_ passed r score)
    (def gain (+ (List ref 1 r) score))
    (def line (List ref 5 r))
    (if (if (null? line) #t (< gain coach-mistake)) ()
      (do (def m (first line))
          (def who (if (= (pos-side passed) 0) "White" "Black"))
          (def d (coach-does passed line (List ref 1 r)))
          (list (Str8 append who " threatens " (if (Str8 starts? "it mates" d) "mate: " "") (move-san passed m)
                  (if (if (str=? d "") #t (Str8 starts? "it mates" d)) "" (Str8 append ": " d)) ".")
                (list (list (move-from m) (move-to m) (lit threat))))))))

; The idea a hint first gives for move M of P, its LINE scored SCORE.
(def coach-idea
  (fn (_ p line score)
    (def d (coach-does p line score))
    (def checks ((fn (_ q) (make! q (first line)) (in-check? q)) (pos-copy p)))
    (match
      ((Str8 starts? "it mates" d) (Str8 append "There is a mate in " (io-display-to-str (mate-in score)) "."))
      ((Str8 starts? "it wins" d) (Str8 append (if checks "A check " "A move ") (Str8 slice 3 (Str8 length d) d) "."))
      ((Str8 starts? "it takes" d) "Look for a capture.")
      (checks "Look for a check.")
      ((= (move-flags (first line)) FLAG-CASTLE) "Think of your king: castle.")
      (#t "No tactic here: find a better square for a piece."))))

(provide chess/coach coach-inaccuracy coach-mistake coach-blunder coach-kind-name coach-piece-text coach-line-gain
  coach-gain-text coach-does coach-verdict coach-verdict-text coach-judge coach-passed coach-threat coach-idea)
