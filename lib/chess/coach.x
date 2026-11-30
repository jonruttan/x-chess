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

(import x/core/doors io-display-to-str int/ int&)
(import chess/board PAWN KNIGHT BISHOP ROOK QUEEN KING FLAG-EP FLAG-CASTLE move-flags move-from move-to move-promo
  pos-piece pos-side pos-copy pos-fen pos-from-fen piece-kind piece-colour make! in-check? legal-moves sq-name sq-rank)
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
    (def term (%first-term (coach-terms p m)))
    (def named (fn (_ sqs) (Str8 join " and the " (List map (fn (_ sq) (List ref (piece-kind (%after-piece p m sq)) %kind-names)) sqs))))
    (match
      ((if (null? term) #f (eq? (first term) (lit back-rank))) "it mates on the back rank")
      ((if (mate-score? score) (< 0 score) #f) (Str8 append "it mates in " (io-display-to-str (mate-in score))))
      ((if (null? term) #f (eq? (first term) (lit fork))) (Str8 append "it forks the " (named (rest term))))
      ((if (null? term) #f (eq? (first term) (lit pin))) (Str8 append "it pins the " (named (rest term))))
      ((if (null? term) #f (eq? (first term) (lit skewer))) (Str8 append "it skewers the " (named (rest term))))
      ((if (null? term) #f (eq? (first term) (lit discovered)))
        (if (= KING (piece-kind (%after-piece p m (first (rest term))))) "it uncovers a check"
          (Str8 append "it uncovers an attack on the " (named (rest term)))))
      ((not (str=? gain "")) (Str8 append "it wins " gain))
      ((< 0 victim) (Str8 append "it takes the " (List ref victim %kind-names)))
      ((= taken PAWN) "it takes the pawn en passant")
      (checks "it checks")
      ((= (move-flags m) FLAG-CASTLE) "it castles")
      ((< 0 (move-promo m)) "it promotes")
      (#t ""))))

; --- terms ---------------------------------------------------------------------------
;
; The patterns a move makes, each (TERM SQUARE...), the squares those of
; the pieces it is made against: fork (the moved piece attacks two,
; each the king or worth more than it), pin and skewer (a bishop, rook
; or queen moved attacks a piece with another of the same side behind
; it: the one behind the king or worth more, a pin; the one in front,
; a skewer), discovered (moving the piece uncovers a bishop, rook or
; queen of the same side on the king or a piece worth more), back-rank
; (a rook or queen mates a king on its first rank), en-passant,
; promotion, castling.

(def %on? (fn (_ sq) (if (< -1 sq) (if (< sq 128) (= 0 (int& sq 136)) #f) #f)))

(def %knight-steps (list 33 31 18 14 -33 -31 -18 -14))
(def %king-steps (list 1 -1 16 -16 15 17 -15 -17))
(def %diagonals (list 15 17 -15 -17))
(def %straights (list 1 -1 16 -16))

; The piece on SQ once M is made in P.
(def %after-piece (fn (_ p m sq) ((fn (_ q) (make! q m) (pos-piece q sq)) (pos-copy p))))

; The worth of piece PC, a king above every other.
(def %worth (fn (_ pc) (if (= KING (piece-kind pc)) (* 2 (pst-worth QUEEN)) (pst-worth (piece-kind pc)))))

; The steps a piece of KIND moves along, and whether it slides.
(def %steps
  (fn (_ kind)
    (match ((= kind KNIGHT) (pair %knight-steps #f)) ((= kind KING) (pair %king-steps #f))
           ((= kind BISHOP) (pair %diagonals #t)) ((= kind ROOK) (pair %straights #t))
           ((= kind QUEEN) (pair (List append %diagonals %straights) #t)) (#t (pair () #f)))))

; The squares of Q the piece of side S on SQ attacks that hold a piece of
; the other side.
(def %hits
  (fn (_ q sq s)
    (def pc (pos-piece q sq))
    (def kind (piece-kind pc))
    (def enemy? (fn (_ t) (if (< 0 (pos-piece q t)) (not (= (piece-colour (pos-piece q t)) s)) #f)))
    (if (= kind PAWN)
      (List filter (fn (_ t) (if (%on? t) (enemy? t) #f)) (if (= s 0) (list (+ sq 15) (+ sq 17)) (list (- sq 15) (- sq 17))))
      ((fn (_ st)
         (List fold
           (fn (_ acc d)
             (if (rest st)
               ((fn (_ t) (if (if (< -1 t) (enemy? t) #f) (pair t acc) acc)) (%ray-end q sq d))
               ((fn (_ t) (if (if (%on? t) (enemy? t) #f) (pair t acc) acc)) (+ sq d))))
           () (first st)))
       (%steps kind)))))

; The first square with a piece from SQ along D in Q, or -1.
(def %ray-end
  (fn (self q sq d)
    ((fn (_ t) (match ((not (%on? t)) -1) ((< 0 (pos-piece q t)) t) (#t (self q t d)))) (+ sq d))))

; Whether a piece of KIND slides along D.
(def %slides-along?
  (fn (_ kind d)
    (match ((= kind QUEEN) #t)
           ((= kind ROOK) (List includes? d %straights))
           ((= kind BISHOP) (List includes? d %diagonals))
           (#t #f))))

(def %fork
  (fn (_ q to s)
    (def mine (%worth (pos-piece q to)))
    (def big (List filter (fn (_ t) ((fn (_ w) (if (= w (* 2 (pst-worth QUEEN))) #t (< mine w))) (%worth (pos-piece q t)))) (%hits q to s)))
    ; the two worth most, the king first: "it forks the king and the rook"
    (if (< 1 (List length big))
      (pair (lit fork) (List take 2 (List sort (fn (_ a b) (< (%worth (pos-piece q b)) (%worth (pos-piece q a)))) big)))
      ())))

; A pin or a skewer by the slider on TO, or ().
(def %line-through
  (fn (_ q to s)
    (def kind (piece-kind (pos-piece q to)))
    (def found
      (List filter (fn (_ x) (not (null? x)))
        (List map
          (fn (_ d)
            (def a (%ray-end q to d))
            (def b (if (< -1 a) (%ray-end q a d) -1))
            (if (if (< -1 b) (if (= (piece-colour (pos-piece q a)) (- 8 s)) (= (piece-colour (pos-piece q b)) (- 8 s)) #f) #f)
              (match ((< (%worth (pos-piece q a)) (%worth (pos-piece q b))) (list (lit pin) a))
                     ((< (%worth (pos-piece q b)) (%worth (pos-piece q a))) (list (lit skewer) a))
                     (#t ()))
              ()))
          (List filter (fn (_ d) (%slides-along? kind d)) (List append %diagonals %straights)))))
    (if (null? found) () (first found))))

; An attack uncovered by moving from FROM: (discovered SQUARE), SQUARE
; the piece it falls on, or ().
(def %discovered
  (fn (_ p q from to s)
    (def found
      (List filter (fn (_ x) (not (null? x)))
        (List map
          (fn (_ d)
            (def behind (%ray-end p from (- 0 d)))
            (def ahead (%ray-end q from d))
            (if (if (< -1 behind) (if (< -1 ahead) (if (not (= ahead to)) (= (piece-colour (pos-piece p behind)) s) #f) #f) #f)
              (if (if (%slides-along? (piece-kind (pos-piece p behind)) d) (= (piece-colour (pos-piece q ahead)) (- 8 s)) #f)
                (if (< (%worth (pos-piece p behind)) (%worth (pos-piece q ahead))) (list (lit discovered) ahead) ())
                ())
              ()))
          (List append %diagonals %straights))))
    (if (null? found) () (first found))))

; The patterns move M of P makes, as the note above says.
(def coach-terms
  (fn (_ p m)
    (def s (pos-side p))
    (def q ((fn (_ q) (make! q m) q) (pos-copy p)))
    (def to (move-to m))
    (def kind (piece-kind (pos-piece q to)))
    (def king ((fn (_ k) (if (null? k) -1 k)) (List find (fn (_ sq) (= (pos-piece q sq) (+ (- 8 s) KING))) (%squares))))
    (def mated (if (in-check? q) (null? (legal-moves q)) #f))
    (List filter (fn (_ x) (not (null? x)))
      (list (if (if mated (if (if (= kind ROOK) #t (= kind QUEEN)) (if (< -1 king) (if (= (sq-rank king) (if (= s 0) 7 0)) (= (sq-rank to) (sq-rank king)) #f) #f) #f) #f)
              (list (lit back-rank)) ())
            (%fork q to s)
            (if (%slides-along? kind 1) (%line-through q to s) (if (%slides-along? kind 15) (%line-through q to s) ()))
            (%discovered p q (move-from m) to s)
            (if (= (move-flags m) FLAG-EP) (list (lit en-passant)) ())
            (if (< 0 (move-promo m)) (list (lit promotion)) ())
            (if (= (move-flags m) FLAG-CASTLE) (list (lit castling)) ())))))

(def %squares (fn (_) (List map (fn (_ i) (+ (* (int/ i 8) 16) (- i (* 8 (int/ i 8))))) (List range 0 64))))

(def %first-term (fn (_ terms) (if (null? terms) () (first terms))))

; What TERM means, a line.
(def %meanings
  (list (pair (lit fork) "A fork: one piece attacks two at once.")
        (pair (lit pin) "A pin: the piece cannot move without exposing one behind it.")
        (pair (lit skewer) "A skewer: an attack through one piece to another behind it.")
        (pair (lit discovered) "A discovered attack: a move that uncovers another's attack.")
        (pair (lit back-rank) "A back-rank mate: the king shut in on its first rank.")
        (pair (lit exchange) "The exchange: a rook won for a bishop or a knight.")
        (pair (lit en-passant) "En passant: a pawn takes one that passed it by two squares.")
        (pair (lit promotion) "Promotion: a pawn on the last rank becomes a piece.")
        (pair (lit castling) "Castling: the king two squares over, the rook beside it.")))

(def coach-meaning (fn (_ term) ((fn (_ e) (if (null? e) "" (rest e))) (Assoc find term %meanings))))

; The terms of the first move of LINE in P worth a meaning: the first
; pattern its move makes, and the exchange when that is what its line
; wins.
(def coach-line-terms
  (fn (_ p line)
    (def t (%first-term (coach-terms p (first line))))
    (List append (if (null? t) () (list (first t)))
      (if (str=? (coach-gain-text (coach-line-gain p line)) "the exchange") (list (lit exchange)) ()))))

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

; The terms coach-judge's words use for move M of P, given the rows it
; was: those of the best move's line, then, when ANSWER? (the answer is
; said, as it is unless the move was good), those of the answer's.
(def coach-judge-terms
  (fn (_ p m best mine answer?)
    (def reply (if (null? mine) () (rest (List ref 2 mine))))
    (List append (coach-line-terms p (List ref 2 best))
      (if (if answer? (not (null? reply)) #f) (coach-line-terms ((fn (_ q) (make! q m) q) (pos-copy p)) reply) ()))))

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

; The terms of the threat coach-threat found in PASSED, given its report R.
(def coach-threat-terms
  (fn (_ passed r) (if (null? (List ref 5 r)) () (coach-line-terms passed (List ref 5 r)))))

; The idea a hint first gives for move M of P, its LINE scored SCORE.
(def coach-idea
  (fn (_ p line score)
    (def d (coach-does p line score))
    (def checks ((fn (_ q) (make! q (first line)) (in-check? q)) (pos-copy p)))
    (def term ((fn (_ t) (if (null? t) () (first t))) (%first-term (coach-terms p (first line)))))
    (match
      ((eq? term (lit back-rank)) "There is a mate on the back rank.")
      ((Str8 starts? "it mates" d) (Str8 append "There is a mate in " (io-display-to-str (mate-in score)) "."))
      ((eq? term (lit fork)) "Look for a fork.")
      ((eq? term (lit pin)) "Look for a pin.")
      ((eq? term (lit skewer)) "Look for a skewer.")
      ((eq? term (lit discovered)) "Look for a discovered attack.")
      ((Str8 starts? "it wins" d) (Str8 append (if checks "A check " "A move ") (Str8 slice 3 (Str8 length d) d) "."))
      ((Str8 starts? "it takes" d) "Look for a capture.")
      (checks "Look for a check.")
      ((= (move-flags (first line)) FLAG-CASTLE) "Think of your king: castle.")
      (#t "No tactic here: find a better square for a piece."))))

(provide chess/coach coach-inaccuracy coach-mistake coach-blunder coach-kind-name coach-piece-text coach-line-gain
  coach-gain-text coach-does coach-verdict coach-verdict-text coach-judge coach-passed coach-threat coach-idea
  coach-terms coach-meaning coach-line-terms coach-judge-terms coach-threat-terms)
