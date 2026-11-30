; # x-chess -- a chess engine on x-lang
;
; ## chess/puzzle.x -- puzzles: a position, the moves that solve it
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A puzzle is a position with the side to move the solver's, and its
; solution in long algebraic: the solver's moves with the replies between
; them.  The solver's move is right when it is the solution's, any move
; that mates solves the puzzle, and in a mate a move that still forces
; mate in the moves left is right, chess/mate finding the defence.
;
; Puzzles come from the set here, made for this bundle, from the library
; cut from the lichess database that the bundle ships (lib/chess/puzzles.csv,
; tools/puzzle-library.sh), or from any file of lines of the lichess
; puzzle database's CSV (PuzzleId,FEN,Moves,Rating,...,Themes,
; ...), whose FEN is the position before the opponent's move that sets
; the puzzle: that move is made, and the rest are the solution.  Both
; carry the database's theme names (mateIn2, fork, crushing, ...), which
; is what a puzzle is chosen by.
;
; A puzzle is a Vector: 0 the FEN, 1 the solution, 2 its name or "", 3
; its rating or 0, 4 its id, 5 its themes.

(module chess/puzzle)

(import chess/board pos-from-fen pos-fen pos-copy make! move-uci move-parse-uci legal-moves in-check? parse-int)
(import x/core/doors int/ int% str-make str-byte-sub io-display-to-str)
(import chess/mate mate-forced)
(import x/sys/file)
(import x/sys/bundle)
(import x/sys/gc)
(import x/type/dict)

(def puzzle-make
  (fn (_ fen solution name rating id themes)
    (def z (Vector make 6 ()))
    (Vector set! 0 fen z)
    (Vector set! 1 solution z)
    (Vector set! 2 name z)
    (Vector set! 3 rating z)
    (Vector set! 4 id z)
    (Vector set! 5 themes z)
    z))

(def puzzle-fen (fn (_ z) (Vector ref 0 z)))
(def puzzle-solution (fn (_ z) (Vector ref 1 z)))
(def puzzle-rating (fn (_ z) (Vector ref 3 z)))
(def puzzle-id (fn (_ z) (Vector ref 4 z)))
(def puzzle-themes (fn (_ z) (Vector ref 5 z)))

; How many moves of the solver's the solution takes.
(def puzzle-length (fn (_ z) (+ 1 (int/ (- (List length (puzzle-solution z)) 1) 2))))

; N of the mateInN theme, or 0 for a puzzle that is not a mate.
(def puzzle-mate-in
  (fn (_ z)
    (def t (List find (fn (_ t) (Str8 starts? "mateIn" t)) (puzzle-themes z)))
    (if (null? t) 0 ((fn (_ n) (if (null? n) 0 n)) (parse-int (Str8 slice 6 (Str8 length t) t))))))

(def %headings
  (list (pair "fork" "A fork") (pair "pin" "A pin") (pair "skewer" "A skewer")
        (pair "discoveredAttack" "A discovered attack") (pair "doubleCheck" "Double check")
        (pair "hangingPiece" "A piece left hanging") (pair "trappedPiece" "A trapped piece")
        (pair "promotion" "Promotion") (pair "sacrifice" "A sacrifice")))

; What the puzzle asks, from its themes: Mate in 2, A fork, ..., and its
; name after it when it has one.
(def puzzle-title
  (fn (_ z)
    (def n (puzzle-mate-in z))
    (def themes (puzzle-themes z))
    (def named (List find (fn (_ t) (not (null? (Assoc find t %headings)))) themes))
    (def heading
      (match ((< 0 n) (Str8 append "Mate in " (io-display-to-str n)))
             ((not (null? named)) (rest (Assoc find named %headings)))
             ((null? themes) "A puzzle")
             (#t (first themes))))
    (if (str=? (Vector ref 2 z) "") heading (Str8 append heading ": " (Vector ref 2 z)))))

; What the puzzle asks as it is set, its theme kept for a hint: Mate in
; 2, else A puzzle, and its name after it when it has one.
(def puzzle-ask
  (fn (_ z)
    (def n (puzzle-mate-in z))
    (def heading (if (< 0 n) (Str8 append "Mate in " (io-display-to-str n)) "A puzzle"))
    (if (str=? (Vector ref 2 z) "") heading (Str8 append heading ": " (Vector ref 2 z)))))

; The first rung of a puzzle's hint: its theme, "A fork.", or OTHER when
; it names none puzzle-ask does not already say.
(def puzzle-idea
  (fn (_ z other)
    (def named (List find (fn (_ t) (not (null? (Assoc find t %headings)))) (puzzle-themes z)))
    (if (null? named) other (Str8 append (rest (Assoc find named %headings)) "."))))

; Whether THEMES hold THEME: "" is any puzzle's, and mate any mate's.
(def %has-theme?
  (fn (_ themes theme)
    (match ((str=? theme "") #t)
           ((str=? theme "mate") (List any? (fn (_ t) (Str8 starts? "mateIn" t)) themes))
           (#t (List any? (fn (_ t) (str=? t theme)) themes)))))

; Whether puzzle Z has THEME, as %has-theme? takes it.
(def puzzle-has? (fn (_ z theme) (%has-theme? (puzzle-themes z) theme)))

; Whether rating R is from LOW to HIGH, 0 being no bound; a puzzle with
; no rating (0) always is.
(def %rated?
  (fn (_ r low high)
    (if (= r 0) #t (if (if (= low 0) #t (< (- low 1) r)) (if (= high 0) #t (< r (+ high 1))) #f))))

; Whether puzzle Z has THEME and is rated from LOW to HIGH, as
; puzzle-file-source takes them.
(def puzzle-in? (fn (_ z theme low high) (if (puzzle-has? z theme) (%rated? (puzzle-rating z) low high) #f)))

; --- the set ------------------------------------------------------------------------
;
; Each entry: the FEN, the solution, the name, the themes, the ID; easiest
; first.  An ID is xc and two digits, never the five letters of a lichess
; puzzle's, and stays the puzzle's when others are put among them.
; tests/specs/11-puzzles.spec.md checks that each mate mates in the moves
; its theme says and no fewer, and that each crushing line wins material.

(def %set
  (list
    (list "6k1/5ppp/8/8/8/8/5PPP/R5K1 w - - 0 1" "a1a8" "The back rank" "mate mateIn1 backRankMate" "xc01")
    (list "6rk/6pp/8/6N1/8/8/8/6K1 w - - 0 1" "g5f7" "Smothered" "mate mateIn1 smotheredMate" "xc02")
    (list "r1bqkb1r/pppp1ppp/2n2n2/4p2Q/2B1P3/8/PPPP1PPP/RNB1K1NR w KQkq - 4 4" "h5f7" "Too soon for the knight" "mate mateIn1 opening" "xc03")
    (list "k7/8/1K6/8/8/8/8/7Q w - - 0 1" "h1h8" "The king helps" "mate mateIn1 endgame" "xc04")
    (list "6k1/5ppp/8/8/8/8/Q4PPP/1R4K1 w - - 0 1" "b1b8" "Back rank again" "mate mateIn1 backRankMate" "xc05")
    (list "4k3/8/4K3/8/8/8/8/R7 w - - 0 1" "a1a8" "The opposition" "mate mateIn1 endgame" "xc06")
    (list "3k4/8/3K4/8/8/8/8/5Q2 w - - 0 1" "f1f8" "Queen to the edge" "mate mateIn1 endgame" "xc07")
    (list "6k1/5ppp/r7/8/8/8/5PPP/3RR1K1 w - - 0 1" "d1d8" "Too far to block" "mate mateIn1 backRankMate" "xc08")
    (list "7k/8/8/8/8/8/R7/1R5K w - - 0 1" "a2a7 h8g8 b1b8" "The ladder" "mate mateIn2 endgame" "xc09")
    (list "r1b2k1r/ppp1bppp/8/1B1Q4/5q2/2P5/PPP2PPP/R3R1K1 w - - 1 1" "d5d8 e7d8 e1e8" "The queen as bait" "mate mateIn2 backRankMate sacrifice" "xc10")
    (list "5r1k/6pp/7N/8/8/1Q6/8/6K1 w - - 0 1" "b3g8 f8g8 h6f7" "Philidor's smothered mate" "mate mateIn2 smotheredMate sacrifice" "xc11")
    (list "rn1qkbnr/ppp2ppp/3p4/4N3/2B1P3/2N5/PPPP1PPP/R1BbK2R w KQkq - 0 6" "c4f7 e8e7 c3d5" "Légal's trap" "mate mateIn2 opening sacrifice" "xc12")
    (list "k7/8/2K5/8/8/8/8/7R w - - 0 1" "c6c7 a8a7 h1a1" "A waiting move" "mate mateIn2 endgame" "xc13")
    (list "4k3/8/3K4/8/8/8/8/7R w - - 0 1" "h1f1 e8d8 f1f8" "Take the square" "mate mateIn2 endgame" "xc14")
    (list "7k/8/5K2/8/8/8/8/1Q6 w - - 0 1" "f6g6 h8g8 b1b8" "The king steps up" "mate mateIn2 endgame" "xc15")
    (list "r5k1/5Npp/8/8/8/1Q6/8/6K1 w - - 0 1" "f7h6 g8h8 b3g8 a8g8 h6f7" "Philidor's legacy" "mate mateIn3 smotheredMate doubleCheck sacrifice" "xc16")
    (list "q3k3/8/8/3N4/8/8/5PPP/6K1 w - - 0 1" "d5c7 e8d7 c7a8" "The king and the queen" "crushing fork" "xc17")
    (list "r5k1/6pp/8/8/8/8/5PPP/3Q2K1 w - - 0 1" "d1d5 g8f8 d5a8" "Check, then the rook" "crushing fork" "xc18")
    (list "q7/8/8/3k4/8/8/PP6/4KB2 w - - 0 1" "f1g2 d5e6 g2a8" "Through the king" "crushing skewer" "xc19")
    (list "3k4/1p6/8/8/3q4/8/1P6/R3K3 w - - 0 1" "a1d1 d4d1 e1d1" "The queen cannot move" "crushing pin" "xc20")
    (list "4k3/8/8/4B3/8/8/4R2K/q7 w - - 0 1" "e5a1" "Out of the way, with check" "crushing discoveredAttack" "xc21")))

; The puzzles made for this bundle.
(def puzzle-set
  (fn (_)
    (List map (fn (_ e) (puzzle-make (first e) (%words (List ref 1 e)) (List ref 2 e) 0 (List ref 4 e) (%words (List ref 3 e))))
      %set)))

(def %words (fn (_ s) (List reject (fn (_ w) (str=? w "")) (Str8 split " " s))))

; --- the lichess database -----------------------------------------------------------

; The fields of a line of the CSV, or () for a line that is not a
; puzzle's (the header, or one too short or with no rating); the rating
; and the themes of a puzzle's fields.
(def %fields
  (fn (_ line)
    (def bare (if (Str8 ends? "\r" line) (str-byte-sub line 0 (- (Str8 length line) 1)) line))
    ((fn (_ fs) (if (< (List length fs) 8) () (if (null? (parse-int (List ref 3 fs))) () fs)))
     (Str8 split "," bare))))
(def %fields-rating (fn (_ fs) (parse-int (List ref 3 fs))))
(def %fields-themes (fn (_ fs) (%words (List ref 7 fs))))

; The puzzle LINE of the lichess CSV holds, or () when it holds none (the
; header, or a line that does not read).
(def puzzle-from-csv
  (fn (_ line)
    (def fields (%fields line))
    (guard (e ())
      (if (null? fields) ()
        (do (def p (pos-from-fen (List ref 1 fields)))
            (def moves (%words (List ref 2 fields)))
            (def setup (move-parse-uci p (first moves)))
            (if (null? setup) ()
              (do (make! p setup)
                  (puzzle-make (pos-fen p) (rest moves) "" (%fields-rating fields)
                    (first fields) (%fields-themes fields)))))))))

; --- sources ------------------------------------------------------------------------
;
; A source is a function of no arguments answering the next puzzle, or ()
; when there are no more.

(def puzzle-list-source
  (fn (_ zs)
    (def left zs)
    (fn (_) (if (null? left) () ((fn (_ z) (set! left (rest left)) z) (first left))))))

; The lines of the file at PATH, read a block at a time as they are asked
; for: a function answering the next, or () after the last.  Raises an
; io Err when the file cannot be opened.
(def puzzle-lines
  (fn (_ path)
    (def fd (File open path (lit rdonly)))
    (when (< fd 0) (Err raise (lit io) (Str8 append "cannot open " path) path))
    ; whole lines not yet taken, and the start of the next
    (def lines ())
    (def part "")
    (def done #f)
    (def fill!
      (fn (_)
        (def buf (str-make 65536))
        (def n (File read fd buf 65536))
        (if (< 0 n)
          ((fn (_ ls) (set! lines (List init ls)) (set! part (List last ls)))
           (Str8 split "\n" (Str8 append part (str-byte-sub buf 0 n))))
          (do (set! done #t) (File close fd)))))
    ; x collects only when asked, and splitting a line into its fields
    ; makes about half a megabyte of garbage: a collect every 64 lines
    ; bounds a long read
    (def taken 0)
    (fn (self)
      (set! taken (+ taken 1))
      (when (= 0 (int% taken 64)) (Heap collect))
      (match
        ((not (null? lines)) ((fn (_ l) (set! lines (rest lines)) l) (first lines)))
        (done (if (str=? part "") () ((fn (_ l) (set! part "") l) part)))
        (#t (do (fill!) (self)))))))

; The lines of the lichess CSV at PATH whose puzzles have THEME ("" for
; any, as puzzle-has? takes it) and are rated from LOW to HIGH (0 for no
; bound), read as they are asked for: the database runs to millions of
; lines.  A line without the theme's name anywhere in it is passed over
; before it is split, which is most of the cost of reading one.  Raises
; an io Err when the file cannot be opened.
(def puzzle-file-lines
  (fn (_ path theme low high)
    (def line (puzzle-lines path))
    (def needle (if (str=? theme "mate") "mateIn" theme))
    (fn (self)
      (def l (line))
      (def fs (if (null? l) () (if (if (str=? needle "") #f (null? (Str8 index-of needle l))) () (%fields l))))
      (match ((null? l) ())
             ((null? fs) (self))
             ((if (%has-theme? (%fields-themes fs) theme) (%rated? (%fields-rating fs) low high) #f) l)
             (#t (self))))))

; The ID of the puzzle a line of the lichess CSV holds, read without
; making the puzzle.
(def puzzle-line-id
  (fn (_ line) ((fn (_ i) (if (null? i) line (str-byte-sub line 0 i))) (Str8 index-of "," line))))

; The puzzles the lines of LINES hold, those that do not read passed
; over: a source.  Making a puzzle of a line is most of the cost of
; setting one, and is put off until it is asked for.
(def puzzle-parsed
  (fn (_ lines)
    (fn (self) ((fn (_ l) (if (null? l) () ((fn (_ z) (if (null? z) (self) z)) (puzzle-from-csv l)))) (lines)))))

; The puzzles of the lichess CSV at PATH with THEME rated from LOW to
; HIGH, as puzzle-file-lines takes them, read as they are asked for: a
; line is made a puzzle only once its theme and rating are known to fit.
(def puzzle-file-source
  (fn (_ path theme low high) (puzzle-parsed (puzzle-file-lines path theme low high))))

; The puzzles of SOURCE with THEME rated from LOW to HIGH, as
; puzzle-file-source takes them.
(def puzzle-filter
  (fn (_ source theme low high)
    (fn (self)
      ((fn (_ z)
         (match ((null? z) ())
                ((puzzle-in? z theme low high) z)
                (#t (self))))
       (source)))))

; What SOURCE gives, puzzles or the lines that hold them, in an order
; drawn at random, ROLL answering a number below its argument: a source.
; The first asked for reads them all.
(def puzzle-shuffled
  (fn (_ source roll)
    (def left ())
    (def read? #f)
    (fn (_)
      (unless read?
        (do (set! read? #t)
            (def v (Vector from-list (%drain source)))
            ; Fisher-Yates, from the last down
            (def swap!
              (fn (self i)
                (when (< 0 i)
                  (do (def j (roll (+ i 1)))
                      (def t (Vector ref i v))
                      (Vector set! i (Vector ref j v) v)
                      (Vector set! j t v)
                      (self (- i 1))))))
            (swap! (- (Vector length v) 1))
            (set! left (Vector ->list v))))
      (if (null? left) () ((fn (_ z) (set! left (rest left)) z) (first left))))))

; One of what SOURCE gives drawn at random, ROLL answering a number below
; its argument: a source that gives it, then no more.  The source is read
; through keeping one: the Nth replaces it at a draw of one in N, so each
; is as likely as any other, and a file of millions of lines is read
; holding only the one.
(def puzzle-one
  (fn (_ source roll)
    (def done #f)
    (def pick
      (fn (self n kept)
        ((fn (_ z) (if (null? z) kept (self (+ n 1) (if (= 0 (roll n)) z kept)))) (source))))
    (fn (_) (if done () (do (set! done #t) (pick 1 ()))))))

(def %drain (fn (self source) ((fn (_ z) (if (null? z) () (pair z (self source)))) (source))))

; --- the library --------------------------------------------------------------------

; The path of the puzzles the bundle ships, or () when it was not loaded
; as a bundle and so does not know where it is.
(def puzzle-library
  (fn (_)
    (def root (Bundle root "chess"))
    (if (str? root) (Str8 append root "/lib/chess/puzzles.csv") ())))

; How many of the puzzles in the CSV at PATH have each theme in each
; band, from the .counts file beside it (tools/puzzle-library.sh writes
; it): a Dict of "THEME LOW HIGH" to the count, THEME * for any, or ()
; when there is no such file.
(def puzzle-counts
  (fn (_ path)
    (def next (if (Str8 ends? ".csv" path)
                (guard (e ()) (puzzle-lines (Str8 append (str-byte-sub path 0 (- (Str8 length path) 4)) ".counts")))
                ()))
    (def d (Dict make 512))
    (def read
      (fn (self)
        (def l (next))
        (unless (null? l)
          (do ((fn (_ ws) (when (= (List length ws) 4)
                            (d set! (Str8 append (first ws) " " (List ref 1 ws) " " (List ref 2 ws)) (parse-int (List ref 3 ws)))))
               (%words l))
              (self)))))
    (if (null? next) () (do (read) d))))

; Of COUNTS, as puzzle-counts gives them, how many puzzles have THEME
; ("" for any) rated from LOW to HIGH, or () when it is not known.
(def puzzle-count
  (fn (_ counts theme low high)
    (if (null? counts) ()
      (counts get (Str8 append (if (str=? theme "") "*" theme) " " (io-display-to-str low) " " (io-display-to-str high))))))

; The range TEXT gives, LOW-HIGH, LOW- or -HIGH: (low . high), 0 for no
; bound, or () when it does not read as one.
(def puzzle-range
  (fn (_ text)
    (def parts (Str8 split "-" text))
    (def num (fn (_ s) (if (str=? s "") 0 (parse-int s))))
    (if (if (= (List length parts) 2) (not (str=? text "-")) #f)
      ((fn (_ lo hi) (if (if (null? lo) #t (null? hi)) () (pair lo hi))) (num (first parts)) (num (List ref 1 parts)))
      ())))

; --- solving ------------------------------------------------------------------------

; Whether M, made in a copy of P, mates.
(def %mates?
  (fn (_ p m)
    (def q (pos-copy p))
    (make! q m)
    (if (null? (legal-moves q)) (in-check? q) #f)))

; What the solver's move M in P is for puzzle Z with LEFT of its solution
; still to play, and the line to play on after it: (right . LINE) with
; the reply first, (solved . ()), or (wrong . LEFT).  A move that mates
; solves any puzzle, as lichess has it; in a mate, a move that still
; forces mate in the moves left is right too, answered by the defence
; that holds out longest (chess/mate, 5 s at most).
(def puzzle-judge
  (fn (_ z p m left)
    (def k (+ 1 (int/ (List length left) 2)))
    (match
      ((str=? (move-uci m) (first left))
        (if (null? (rest left)) (pair (lit solved) ()) (pair (lit right) (rest left))))
      ((%mates? p m) (pair (lit solved) ()))
      ((if (< 0 (puzzle-mate-in z)) (< 1 k) #f) (%mate-kept p m k left))
      (#t (pair (lit wrong) left)))))

; The verdict on M in P, which does not mate, when K of the solver's
; moves are left: right with the longest defence when every reply is
; still mated within K - 1, else wrong.
(def %mate-kept
  (fn (_ p m k left)
    (def q (pos-copy p))
    (make! q m)
    ((fn (_ line) (if (if (eq? line (lit escape)) #t (null? line)) (pair (lit wrong) left) (pair (lit right) (List map move-uci line))))
     (mate-forced q (- k 1) 5000))))

(provide chess/puzzle puzzle-make puzzle-fen puzzle-solution puzzle-title puzzle-ask puzzle-idea puzzle-rating puzzle-id
  puzzle-themes puzzle-mate-in puzzle-has? puzzle-filter puzzle-range puzzle-library
  puzzle-length puzzle-set puzzle-from-csv puzzle-judge puzzle-list-source puzzle-file-source puzzle-in? puzzle-lines
  puzzle-counts puzzle-count puzzle-shuffled puzzle-one puzzle-file-lines puzzle-line-id puzzle-parsed)
