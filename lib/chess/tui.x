; # x-chess -- a chess engine on x-lang
;
; ## chess/tui.x -- the board on a whole terminal: its state, keys and drawing
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; What the terminal shows and what a key does to it, kept apart from the
; terminal itself (chess/app) so that a spec can press keys and read the
; screen back.  The board takes the left of the screen, its squares as
; large as the terminal allows; beside it a bar shows who stands better,
; and to the right are the score, the engine's suggestions when asked
; for, its thinking and the moves.  The side at
; the top and the side at the bottom each have a strip with their name,
; what they have taken and their clock.
;
; A move is made by typing it (SAN or long algebraic, then Enter), by
; clicking its square and then where it goes, or with the arrows and
; Enter.  Keys that cannot begin a move are commands: ? lists them.
;
; The state is a Vector; the slots are named below.

(module chess/tui)

(import x/tui/screen)
(import x/tui/style)
(import x/sys/file)
(import x/core/doors io-display-to-str int/ int% int* int+ int- int&)
(import chess/board PAWN KNIGHT BISHOP ROOK QUEEN KING FLAG-EP FLAG-CASTLE move-flags pos-piece pos-side pos-full pos-copy piece-kind piece-colour
  sq-file sq-rank sq-make sq-name move-from move-to move-promo move-uci move-parse-uci make! in-check? legal-moves
  pos-from-fen pos-fen fen-start parse-int chess-roll)
(import chess/search mate-score? mate-in)
(import chess/game game-new game-pos game-start game-moves game-play! game-undo! game-result game-pgn)
(import chess/san move-san moves-san move-parse)
(import chess/player player-builtin player-start player-name player-quit!)
(import chess/puzzle puzzle-fen puzzle-title puzzle-ask puzzle-idea puzzle-rating puzzle-id puzzle-solution puzzle-judge puzzle-set
  puzzle-list-source puzzle-file-lines puzzle-line-id puzzle-parsed puzzle-shuffled puzzle-one puzzle-range
  puzzle-library puzzle-counts puzzle-count)
(import chess/record record-path record-load record-add! record-solved? record-played? record-best record-unsolved
  record-score)
(import chess/daily daily-path daily-fetch daily-get)
(import chess/settings settings-path settings-load settings-store!)
(import chess/coach coach-judge coach-verdict-text coach-passed coach-threat coach-idea coach-piece-text
  coach-meaning coach-judge-terms coach-threat-terms)
(import chess/openings openings-path openings-notes-path openings-load openings-notes-load openings-family openings-of openings-note)
(import chess/clock clock-control clock-control-text clock-make clock-base clock-increment clock-running clock-left
  clock-start! clock-stop! clock-moved! clock-undo! clock-fallen? clock-text clock-low? clock-budget clock-togo)

(def %game 0)
(def %view 1)       ; the side at the bottom: 0 white, 8 black
(def %cursor 2)     ; the square the arrows move, 0x88
(def %sel 3)        ; the square picked up, or -1
(def %human 4)      ; white, black or both
(def %engine 5)     ; the player the engine is
(def %ms 6)
(def %depth 7)
(def %thinking 8)   ; lines of the engine's thinking, newest first
(def %msg 9)
(def %input 10)     ; a move being typed
(def %review 11)    ; the ply shown when going back through the game, or -1
(def %show-think 12)
(def %letters 13)   ; letters for the pieces, not their figures
(def %analyse 14)
(def %quit 15)
(def %stats 16)     ; the line about the search in hand
(def %eval 17)      ; the score last drawn, a row of %scores, or ()
(def %boxes 18)     ; the boxes open over the board, the one shown first: see %open!
(def %cursor-on 19)
(def %hint 20)      ; a move shown as a hint, or 0
(def %command 21)   ; a : command being typed, or ()
(def %promo 22)     ; the squares of a promotion waiting for its piece, or ()
(def %start-cache 23) ; (start FEN position . its counts), parsed once a game
(def %san-cache 24)   ; (start FEN, moves, sans): the SAN of the moves last drawn
(def %puzzle 25)      ; puzzles being solved: see tui-puzzles!, or ()
(def %coach 26)       ; whether your moves are judged
(def %rung 27)        ; the hint ladder: (FEN RUNG SQUARE), the rung given for the position, or ()
(def %free-28 28)     ; free: was whether the choice of puzzles was shown
(def %band 29)        ; the rating band the choice picks from, an index of %bands
(def %record 30)      ; the puzzles finished, read at first need: see chess/record
(def %record-path 31) ; the file they are kept in
(def %counts-read 32) ; (the library's counts, or ()) once read: see %library-counts
(def %pending 33)     ; work to do once the screen is drawn: a function of the state, or ()
(def %daily 34)       ; (path . fetch) for the puzzle of the day: see chess/daily
(def %theme 35)       ; how the board is drawn: one of %themes
(def %order 36)       ; the order puzzles are set in: easiest, random, or one (one at random)
(def %skip 37)        ; whether puzzles solved before are passed over
(def %now 38)         ; a function answering the milliseconds since some time
(def %roll 39)        ; a function answering a number below its argument, drawn at random
(def %scores 40)      ; the positions scored: (FEN score depth), white's view, newest first
(def %suggest 41)     ; whether the engine suggests your moves
(def %suggested 42)   ; its suggestions: (FEN done? rows), a row (score move sans depth line), or ()
(def %marked 43)      ; the move the board marks as a hint, or 0, set as it is drawn
(def %free-44 44)    ; free: was whether the settings box was shown
(def %settings-path 45) ; the file the settings are kept in: see chess/settings
(def %sound 46)      ; how loud the window plays its sounds: off, soft or full
(def %cues 47)       ; the sounds due, oldest first, a few at most: see tui-cues-take!
(def %free-48 48)     ; free: was whether the board box was shown
(def %coords 49)      ; whether the ranks and files are named
(def %mark-last 50)   ; whether the last move's squares are marked
(def %mark-check 51)  ; whether a king in check is marked
(def %mark-moves 52)  ; whether where a piece picked up can go is marked
(def %slide 53)       ; how a move slides in a window: one of %slides
(def %music 54)       ; whether the window plays its music
(def %judge 55)       ; your move being judged: see %judge-next, or ()
(def %verdict 56)     ; the coach on your last move: (VERDICT LINES ARROWS MEANINGS), or ()
(def %threat 57)      ; (FEN . THREAT), THREAT as coach-threat answers it with MEANINGS after, for the position it was looked for in
(def %spotted 58)     ; the square the hint ladder marks, or -1, set as it is drawn
(def %control 59)     ; the time control games are played at, (BASE . INC), or #f for none
(def %timer 60)       ; the game's clock, as chess/clock makes it, or ()
(def %fell 61)        ; the game lost or drawn on time, (RESULT . REASON), or ()
(def %ticked 62)      ; (AT . TEXT): when the clocks were last read and what they showed
(def %volume 63)      ; how loud the music plays: the mixer's gain, a percent, one of %volumes
(def %openings 64)    ; the opening table, read at first need: unread, () when it cannot be, or a Dict
(def %notes 65)       ; the notes on the openings, read as the table is: unread or an alist
(def %opening 66)     ; (KEY . OPENING), the game's opening as openings-of answers it, for the game KEY names
(def %said 67)        ; the terms whose meanings were said this game
(def %page 68)        ; the help page shown, from 0
(def %slots 69)

(def %get (fn (_ st i) (Vector ref i st)))
(def %max (fn (_ a b) (if (< a b) b a)))
(def %min (fn (_ a b) (if (< a b) a b)))
(def %put! (fn (_ st i v) (Vector set! i v st)))

; How loud the music can play, the mixer's gain in percent: 0 to 100,
; stepped by tens in the settings.
(def tui-volume? (fn (_ v) (if (number? v) (if (< v 0) #f (< v 101)) #f)))

; The settings kept between runs, each (NAME OK? VALUE): OK? whether a
; stored value will do, VALUE the state's.  A setting is read in tui-make
; and stored with %store!.
(def %stored
  (list (list (lit side) (fn (_ v) (if (eq? v (lit white)) #t (if (eq? v (lit black)) #t (eq? v (lit both)))))
              (fn (_ st) (%get st %human)))
        (list (lit ms) (fn (_ v) (if (number? v) (< 0 v) #f)) (fn (_ st) (%get st %ms)))
        (list (lit board) (fn (_ v) (if (str? v) (not (null? (tui-theme v))) #f)) (fn (_ st) (first (%get st %theme))))
        (list (lit coach) boolean? (fn (_ st) (%get st %coach)))
        (list (lit suggest) boolean? (fn (_ st) (%get st %suggest)))
        (list (lit order) (fn (_ v) (not (null? (Assoc find v %orders)))) (fn (_ st) (%get st %order)))
        (list (lit skip) boolean? (fn (_ st) (%get st %skip)))
        (list (lit sound) (fn (_ v) (List includes? (%loudness v) %sounds)) (fn (_ st) (%get st %sound)))
        (list (lit coords) boolean? (fn (_ st) (%get st %coords)))
        (list (lit mark-last) boolean? (fn (_ st) (%get st %mark-last)))
        (list (lit mark-check) boolean? (fn (_ st) (%get st %mark-check)))
        (list (lit mark-moves) boolean? (fn (_ st) (%get st %mark-moves)))
        (list (lit letters) boolean? (fn (_ st) (%get st %letters)))
        (list (lit slide) (fn (_ v) (not (null? (Assoc find v %slides)))) (fn (_ st) (%get st %slide)))
        (list (lit music) boolean? (fn (_ st) (%get st %music)))
        (list (lit music-volume) tui-volume? (fn (_ st) (%get st %volume)))
        (list (lit clock) (fn (_ v) (if (eq? v #f) #t (if (str? v) (not (null? (clock-control v))) #f)))
              (fn (_ st) ((fn (_ c) (if c (clock-control-text c) #f)) (%get st %control))))))

; How a move slides in a window: the choice, its milliseconds, what is
; said of it.
(def %slides (list (list (lit off) 0 "off") (list (lit quick) 170 "quick") (list (lit slow) 340 "slow")))

; The setting NAME stored as the state has it.
(def %store!
  (fn (_ st name)
    (settings-store! (%get st %settings-path) name ((List ref 2 (Assoc find name %stored)) st))))

; A board view of game G: OPTS as play-run takes them.  A setting OPTS do
; not give is the one stored, else its default.
(def tui-make
  (fn (_ opts)
    (def opt (fn (_ k d) ((fn (_ p) (if (null? p) d (rest p))) (Assoc find k opts))))
    (def st (Vector make %slots ()))
    (%put! st %settings-path (opt (lit settings) (settings-path)))
    (def kept (settings-load (%get st %settings-path)))
    (def pick
      (fn (_ k d)
        (def s (Assoc find k kept))
        (opt k (if (null? s) d (if ((List ref 1 (Assoc find k %stored)) (rest s)) (rest s) d)))))
    (%put! st %game (game-new (opt (lit fen) ())))
    (%put! st %human (pick (lit side) (lit white)))
    (%put! st %view (if (eq? (%get st %human) (lit black)) 8 0))
    (%put! st %cursor (if (eq? (%get st %human) (lit black)) 100 4))
    (%put! st %sel -1)
    (%put! st %engine (opt (lit engine) (player-builtin)))
    (%put! st %ms (pick (lit ms) 5000))
    (%put! st %depth (opt (lit depth) 64))
    (%put! st %thinking ())
    (%put! st %msg "")
    (%put! st %input "")
    (%put! st %review -1)
    (%put! st %show-think #t)
    (%put! st %letters (pick (lit letters) #f))
    (%put! st %analyse #f)
    (%put! st %quit #f)
    (%put! st %stats "")
    (%put! st %boxes ())
    (%put! st %page 0)
    (%put! st %cursor-on #f)
    (%put! st %hint 0)
    (%put! st %marked 0)
    (%put! st %spotted -1)
    (%put! st %openings (lit unread))
    (%put! st %notes (lit unread))
    (%put! st %suggest (pick (lit suggest) #f))
    (%put! st %coach (pick (lit coach) #f))
    (%put! st %sound (%loudness (pick (lit sound) (lit full))))
    (%put! st %music (pick (lit music) #f))
    (%put! st %volume (pick (lit music-volume) 30))
    (%put! st %cues ())
    (%put! st %coords (pick (lit coords) #t))
    (%put! st %mark-last (pick (lit mark-last) #t))
    (%put! st %mark-check (pick (lit mark-check) #t))
    (%put! st %mark-moves (pick (lit mark-moves) #t))
    (%put! st %slide (pick (lit slide) (lit quick)))
    (%put! st %band 0)
    (%put! st %record-path (opt (lit record) (record-path)))
    (%put! st %daily (opt (lit daily) (pair (daily-path) daily-fetch)))
    (%put! st %theme ((fn (_ t) (if (null? t) (first %themes) t)) (tui-theme (pick (lit board) (opt (lit board-default) "")))))
    (%put! st %order (pick (lit order) (lit easiest)))
    (%put! st %skip (pick (lit skip) #t))
    (%put! st %now (opt (lit now) (%clock-from (Sys time-of-day))))
    (%put! st %control ((fn (_ v) (if (str? v) (clock-control v) #f)) (pick (lit clock) #f)))
    (%clock-new! st)
    (%put! st %roll (opt (lit roll) chess-roll))
    (unless (null? (opt (lit puzzles) ())) (tui-puzzles! st (opt (lit puzzles) ())))
    (unless (null? (opt (lit puzzle-lines) ())) (tui-puzzle-lines! st (opt (lit puzzle-lines) ())))
    st))

(def tui-game (fn (_ st) (%get st %game)))

; --- sounds -------------------------------------------------------------------------
;
; What is heard is said here as a cue, a name chess/sound plays; a front
; end that plays none never takes them, and only the last few are kept.
; The names: move, capture, castle, check, illegal, win, loss, draw,
; solved.

(def %cue!
  (fn (_ st name)
    ((fn (_ c) (%put! st %cues (List append (if (< 3 (List length c)) (rest c) c) (list name)))) (%get st %cues))))

; The cues due, oldest first, taken: none are due after.
(def tui-cues-take!
  (fn (_ st) ((fn (_ c) (%put! st %cues ()) c) (%get st %cues))))

(def tui-sound (fn (_ st) (%get st %sound)))
(def tui-music (fn (_ st) (%get st %music)))
(def tui-music-volume (fn (_ st) (%get st %volume)))

; M played in game G, its cue said: a check, a castle, a capture or a
; move.
(def %game-play!
  (fn (_ st g m)
    (def p (game-pos g))
    (def flags (move-flags m))
    (def took (if (< 0 (int& flags FLAG-EP)) #t (not (= 0 (pos-piece p (move-to m))))))
    (def side (pos-side p))
    (game-play! g m)
    (when (%timed? st) ((fn (_ now) (clock-moved! (%get st %timer) side now) (%clock-follow! st now)) (%now-ms st)))
    (%cue! st (match ((in-check? (game-pos g)) (lit check))
                     ((< 0 (int& flags FLAG-CASTLE)) (lit castle))
                     (took (lit capture))
                     (#t (lit move))))))

; --- the clock ----------------------------------------------------------------------
;
; With a time control chosen (%control), a game is played on a clock
; (%timer).  The clocks start with the game's first move; then the side
; to move's runs while the game goes on, but not in a puzzle, in
; analysis or while a box is shown.  A side whose time runs out loses,
; or draws when the other has only its king and so cannot mate (FIDE's
; Laws of Chess, 6.9).  A move is timed as it is made; tui-tick! reads
; the clocks and looks for a fallen flag, and the loops call it while
; they wait and between a search's nodes.

; The controls the settings box offers after off: some of lichess's
; quick pairings, bullet to classical.
(def %controls (list "1+0" "3+2" "5+3" "10+5" "15+10" "30+20"))

; The control TEXT says, M+S, or #f for off or one it does not say.
(def %control-of (fn (_ text) ((fn (_ c) (if (null? c) #f c)) (clock-control text))))

; The control chosen as written: off, or M+S.
(def %control-name (fn (_ st) ((fn (_ c) (if c (clock-control-text c) "off")) (%get st %control))))

(def %now-ms (fn (_ st) ((%get st %now))))

; The game's clock made new: one of the control chosen, or none.
(def %clock-new!
  (fn (_ st)
    (def c (%get st %control))
    (%put! st %timer (if c (clock-make c) ()))
    (%put! st %fell ())
    (%put! st %ticked (pair 0 ""))))

; Whether the game is played on its clock: there is one, and no puzzle.
(def %timed? (fn (_ st) (if (null? (%get st %timer)) #f (null? (%get st %puzzle)))))

; How the game stands: lost or drawn on time, else as game-result says.
(def %result (fn (_ st) (if (null? (%get st %fell)) (game-result (%get st %game)) (%get st %fell))))

(def tui-fell? (fn (_ st) (not (null? (%get st %fell)))))

; Whether the side to move's time runs.
(def %clock-runs?
  (fn (_ st)
    (match ((not (%timed? st)) #f)
           ((not (null? (%result st))) #f)
           ((null? (game-moves (%get st %game))) #f)
           ((%get st %analyse) #f)
           ((%boxed? st) #f)
           (#t #t))))

; The side to move's time running at NOW, or stopped, as %clock-runs? says.
(def %clock-follow!
  (fn (_ st now)
    (def k (%get st %timer))
    (def side (pos-side (game-pos (%get st %game))))
    (match ((%clock-runs? st) (unless (= (clock-running k) side) (clock-start! k side now)))
           ((< -1 (clock-running k)) (clock-stop! k now))
           (#t ()))))

; The clocks as shown at NOW, both in a string.
(def %clock-texts
  (fn (_ st now)
    ((fn (_ k) (Str8 append (clock-text (clock-left k 0 now)) " " (clock-text (clock-left k 8 now)))) (%get st %timer))))

; The clocks read: each side's time running or stopped as the state asks,
; a fallen flag the game's end.  Whether they show something new since
; last read: fell when the flag fell, else #t or #f.  They are read again
; for what they show a twentieth of a second on at the soonest.
(def tui-tick!
  (fn (_ st)
    (if (not (%timed? st)) #f
      ((fn (_ now)
         (def k (%get st %timer))
         (%clock-follow! st now)
         (def side (clock-running k))
         (match ((if (< -1 side) (clock-fallen? k side now) #f) (do (%flag! st side now) (lit fell)))
                ((< (- now (first (%get st %ticked))) 50) #f)
                (#t ((fn (_ old text) (%put! st %ticked (pair now text)) (not (str=? text old)))
                     (rest (%get st %ticked)) (%clock-texts st now)))))
       (%now-ms st)))))

; Whether SIDE has only its king in P.
(def %king-alone?
  (fn (_ p side)
    (List all? (fn (_ i) ((fn (_ pc) (if (= pc 0) #t (if (= (piece-colour pc) side) (= (piece-kind pc) KING) #t)))
                          (pos-piece p (+ (* (int/ i 8) 16) (int% i 8)))))
      (List range 0 64))))

; SIDE's flag fell at NOW: the game lost, or drawn when the other cannot mate.
(def %flag!
  (fn (_ st side now)
    (clock-stop! (%get st %timer) now)
    (%put! st %fell (pair (match ((%king-alone? (game-pos (%get st %game)) (- 8 side)) "1/2-1/2") ((= side 0) "0-1") (#t "1-0")) "time"))
    (%put! st %ticked (pair now (%clock-texts st now)))
    (%put! st %sel -1)
    (%put! st %promo ())
    (%ended! st (%get st %fell))))

; SIDE's clock as shown at NOW: (TEXT RUNNING? LOW?), or () when the game
; is not played on one.
(def %clock-shown
  (fn (_ st side now)
    (if (not (%timed? st)) ()
      ((fn (_ k) ((fn (_ left) (list (clock-text left) (= (clock-running k) side) (clock-low? left))) (clock-left k side now)))
       (%get st %timer)))))

; How long the engine thinks: its share of its clock, else the time a move.
(def tui-think-ms
  (fn (_ st)
    (if (not (%timed? st)) (%get st %ms)
      ((fn (_ k) (clock-budget (clock-left k (pos-side (game-pos (%get st %game))) (%now-ms st)) (clock-increment k) clock-togo))
       (%get st %timer)))))

; The clocks as an outside engine is told them, (WHITE BLACK WHITE-INC
; BLACK-INC) in milliseconds, or () when the game is not on one.
(def tui-think-times
  (fn (_ st)
    (if (not (%timed? st)) ()
      ((fn (_ k now) (list (%max 0 (clock-left k 0 now)) (%max 0 (clock-left k 8 now)) (clock-increment k) (clock-increment k)))
       (%get st %timer) (%now-ms st)))))

; How the engine is timed, as said: 5 s a move, or a 5+3 clock.
(def tui-pace
  (fn (_ st)
    ((fn (_ c) (if c (Str8 append (clock-control-text c) " clock") (Str8 append (io-display-to-str (int/ (%get st %ms) 1000)) " s a move")))
     (%get st %control))))

; The time control C chosen, or #f for none: kept, and the game's clock
; when no move has been made, else the next game's.
(def %control!
  (fn (_ st c)
    (%put! st %control c)
    (%store! st (lit clock))
    (def fresh (if (null? (game-moves (%get st %game))) (null? (%get st %puzzle)) #f))
    (when fresh (%clock-new! st))
    (%put! st %msg (Str8 append (if c (Str8 append "Playing on a " (clock-control-text c) " clock") "Playing without a clock")
                     (if fresh "." " from the next game.")))))

; The control after the one chosen in the settings box's list, round to off.
(def %next-control
  (fn (_ st)
    (def names (pair "off" %controls))
    (def more (List drop-while (fn (_ n) (not (str=? n (%control-name st)))) names))
    (%control-of (if (if (null? more) #t (null? (rest more))) "off" (first (rest more))))))

(def tui-quit? (fn (_ st) (%get st %quit)))
(def tui-engine (fn (_ st) (%get st %engine)))
(def tui-depth (fn (_ st) (%get st %depth)))
(def tui-ms (fn (_ st) (%get st %ms)))
(def tui-analysing? (fn (_ st) (%get st %analyse)))
(def tui-message! (fn (_ st text) (%put! st %msg text)))
(def tui-sel (fn (_ st) (%get st %sel)))

(def %side-name (fn (_ side) (if (= side 0) "White" "Black")))

; Whether the engine is to move: not over, not looking back, not
; analysing, and the side to move not yours.
(def tui-engine-to-move?
  (fn (_ st)
    (def side (pos-side (game-pos (%get st %game))))
    (match
      ((not (null? (%get st %puzzle))) #f)
      ((%get st %analyse) #f)
      ((not (null? (%result st))) #f)
      ((< -1 (%get st %review)) #f)
      ((eq? (%get st %human) (lit both)) #f)
      ((eq? (%get st %human) (lit white)) (= side 8))
      (#t (= side 0)))))

; --- the engine's reports ---------------------------------------------------------

; A score for people, white's view: +0.35, or #3 for mate in three.
(def %score-text
  (fn (_ s)
    (if (mate-score? s)
      (Str8 append "#" (io-display-to-str (mate-in s)))
      (Str8 append (if (< s 0) "-" "+")
        (io-display-to-str (int/ (if (< s 0) (- 0 s) s) 100)) "."
        ((fn (_ c) (Str8 append (if (< c 10) "0" "") (io-display-to-str c))) (int% (if (< s 0) (- 0 s) s) 100))))))

(def %seconds
  (fn (_ us) (Str8 append (io-display-to-str (int/ us 1000000)) "." (io-display-to-str (int/ (int% us 1000000) 100000)) " s")))

; Report R of a search of P: a line of thinking, the score turned to
; white's view, and the figures the panel heads them with.
(def tui-report!
  (fn (_ st p r)
    (def white-score (if (= (pos-side p) 0) (List ref 1 r) (- 0 (List ref 1 r))))
    (def line (Str8 append (Str8 pad-left 3 #\space (io-display-to-str (List ref 0 r))) " "
                (Str8 pad-left 6 #\space (%score-text white-score)) "  "
                (Str8 join " " (moves-san p (List ref 5 r)))))
    (%put! st %thinking (List take 12 (pair line (%get st %thinking))))
    (tui-scored! st p r)
    (%put! st %stats
      (Str8 append "depth " (io-display-to-str (List ref 0 r)) " · "
        (io-display-to-str (List ref 2 r)) " nodes · " (%seconds (List ref 3 r))))))

(def tui-thinking-clear!
  (fn (_ st) (%put! st %thinking ()) (%put! st %stats "")))

; --- scores ------------------------------------------------------------------------
;
; Every position scored is kept by its FEN, white's view, so the bar and
; the score follow the position shown: a move, a move taken back, a step
; back through the game.  A deeper score of a position replaces a
; shallower one; the oldest go past %score-limit.

(def %score-limit 256)

(def %white-view (fn (_ p s) (if (= (pos-side p) 0) s (- 0 s))))

(def %score-find (fn (_ st fen) (List find (fn (_ e) (str=? (first e) fen)) (%get st %scores))))

(def %score-put!
  (fn (_ st fen score depth)
    (def old (%score-find st fen))
    (unless (if (null? old) #f (< depth (List ref 2 old)))
      (%put! st %scores
        (List take %score-limit (pair (list fen score depth) (List reject (fn (_ e) (str=? (first e) fen)) (%get st %scores))))))))

; Report R of a search of P kept as P's score.  A book move's report,
; of depth 0, has none.
(def tui-scored!
  (fn (_ st p r)
    (when (< 0 (List ref 0 r)) (%score-put! st (pos-fen p) (%white-view p (List ref 1 r)) (List ref 0 r)))))

; A mate score, white's view, one ply on: the mate a ply nearer.
(def %ply-on (fn (_ s) (match ((not (mate-score? s)) s) ((< 0 s) (+ s 1)) (#t (- s 1)))))

; Whether the position shown is one still to be solved.
(def %puzzle-open? (fn (_ st) (if (null? (%get st %puzzle)) #f (not (null? (%pz st 2))))))

; The position shown when it wants a score: none kept, not the game's
; end, not a puzzle being solved.  Else ().
(def tui-unscored
  (fn (_ st)
    (def p (first (%shown st)))
    (match
      ((%puzzle-open? st) ())
      ((not (null? (%score-find st (pos-fen p)))) ())
      ((if (< (%get st %review) 0) (not (null? (%result st))) #f) ())
      ((null? (legal-moves p)) ())
      (#t p))))

; --- suggestions -------------------------------------------------------------------
;
; With s on, the engine suggests your moves: the best, then the best of
; the others, and so on, each found by a search that passes over the
; moves found before (search-excluding).  The rows are kept for the
; position they are of.

(def %suggestions-wanted 3)

(def %suggesting? (fn (_ st) (if (%get st %suggest) (null? (%get st %puzzle)) #f)))

(def %suggested-for
  (fn (_ st fen) ((fn (_ s) (if (null? s) () (if (str=? (first s) fen) s ()))) (%get st %suggested))))

(def %suggest!
  (fn (_ st)
    (if (not (null? (%get st %puzzle))) (%put! st %msg "In a puzzle: {i} shows a hint, {m} the move.")
      (do (%put! st %suggest (not (%get st %suggest)))
          (%store! st (lit suggest))
          (%put! st %msg (if (%get st %suggest) "The engine suggests your moves: {s} stops." "Suggestions are off."))))))

; When suggestions are wanted: (P . MOVES), P the game's position and
; MOVES those suggested so far, which the next search passes over.
; Else ().
(def tui-suggest-wanted
  (fn (_ st)
    (def p (game-pos (%get st %game)))
    (def s (if (if (if (%suggesting? st) #t (%coaching? st)) (null? (%cannot-move st)) #f) (%suggested-for st (pos-fen p)) (lit no)))
    (match
      ((eq? s (lit no)) ())
      ((null? s) (if (null? (legal-moves p)) () (pair p ())))
      ((List ref 1 s) ())
      ((not (< (List length (List ref 2 s)) (if (%suggesting? st) %suggestions-wanted %coach-rows))) ())
      (#t (pair p (List map (fn (_ row) (List ref 1 row)) (List ref 2 s)))))))

; Report R of the search for P's suggestion K, counted from 0: that row
; set, the rows after it dropped.  The first is P's score too.
(def tui-suggestion!
  (fn (_ st p k r)
    (def fen (pos-fen p))
    (def old (%suggested-for st fen))
    (def rows (if (null? old) () (List take k (List ref 2 old))))
    (def row (list (%white-view p (List ref 1 r)) (List ref 4 r) (moves-san p (List ref 5 r)) (List ref 0 r) (List ref 5 r)))
    (%put! st %suggested (list fen #f (List append rows (list row))))
    (when (= k 0) (tui-scored! st p r))))

; The suggestions for P are all found.
(def tui-suggested!
  (fn (_ st p)
    (def s (%suggested-for st (pos-fen p)))
    (%put! st %suggested (list (pos-fen p) #t (if (null? s) () (List ref 2 s))))))

; The engine's move M made; R, when given, is the report it came from.
; When M is the move R chose, R's score, a ply shallower, is the new
; position's.  A move found after the engine's flag fell is not made.
(def tui-engine-played!
  (fn (_ st m . more)
    (unless (tui-fell? st) (%engine-played! st m (if (null? more) () (first more))))))

(def %engine-played!
  (fn (_ st m r)
    (def g (%get st %game))
    (def san (move-san (game-pos g) m))
    (def carried
      (if (if (null? r) #f (if (< 1 (List ref 0 r)) (= (List ref 4 r) m) #f))
        (%ply-on (%white-view (game-pos g) (List ref 1 r))) ()))
    (%game-play! st g m)
    (unless (null? carried) (%score-put! st (pos-fen (game-pos g)) carried (- (List ref 0 r) 1)))
    (%put! st %hint 0)
    (%put! st %msg (Str8 append (player-name (%get st %engine)) " plays " san))
    (%after-move! st)))

; --- the coach ----------------------------------------------------------------------
;
; With j on, in a game, the coach looks at each of your positions while
; you think: the best two moves, found as suggestions are (shown only
; when s is on too), then a threat, the other side's best were you to
; pass.  When you move, your move is judged against the best from the
; same position by the same search: x-chess's own, to the depth the best
; was searched to, whichever engine plays.  The engine's reply waits
; for the judging.  chess/coach puts the findings into words.

(def %coach-rows 2)

(def %coaching? (fn (_ st) (if (%get st %coach) (if (null? (%get st %puzzle)) (not (%get st %analyse)) #f) #f)))

; The time a coach's search has: as a suggestion's.
(def %coach-ms (fn (_ st) (%min 2000 (%get st %ms))))

(def %coach-clear!
  (fn (_ st) (%put! st %judge ()) (%put! st %verdict ()) (%put! st %threat ()) (%put! st %rung ())))

; The suggestions found for P as the coach's rows, (SCORE MOVE LINE
; DEPTH), the score P's side to move's.
(def %rows-of
  (fn (_ st p)
    (def s (%suggested-for st (pos-fen p)))
    (List map (fn (_ row) (list (%white-view p (first row)) (List ref 1 row) (List ref 4 row) (List ref 3 row)))
      (if (null? s) () (List ref 2 s)))))

; A coach's row of report R.
(def %row-of (fn (_ r) (list (List ref 1 r) (List ref 4 r) (List ref 5 r) (List ref 0 r))))

; The depth the best of ROWS was searched to, 1 at least.
(def %row-depth (fn (_ rows) (if (null? rows) 1 (%max 1 (List ref 3 (first rows))))))

; Your move M of P to be judged, when the coach is on: the judging
; holds (P M ROWS MINE), MINE M's own row once searched.
(def %judge-start!
  (fn (_ st p m)
    (%put! st %verdict ())
    (%put! st %threat ())
    (%put! st %judge (if (%coaching? st) (list p m (%rows-of st p) ()) ()))
    (%judge-try! st)))

; The search the judging wants next, as tui-coach-wanted answers it, or
; () when it has what it needs.
(def %judge-next
  (fn (_ st)
    (def j (%get st %judge))
    (def p (first j))
    (def m (List ref 1 j))
    (def rows (List ref 2 j))
    (def legal (legal-moves p))
    (match
      ((null? rows) (list (lit row) p () 64 (%coach-ms st)))
      ((= (List ref 1 (first rows)) m)
        (if (if (= 1 (List length legal)) #t (< 1 (List length rows))) ()
          (list (lit row) p (list m) 64 (%coach-ms st))))
      ((null? (List ref 3 j))
        ; your move alone, as deep as the best was searched
        (list (lit mine) p (List reject (fn (_ o) (= o m)) legal) (%row-depth rows) (* 2 (%coach-ms st))))
      (#t ()))))

; The judging finished when it has all it wants: the verdict said.
(def %judge-try!
  (fn (_ st)
    (def j (%get st %judge))
    (when (if (null? j) #f (null? (%judge-next st)))
      (do (def p (first j))
          (def m (List ref 1 j))
          (def rows (List ref 2 j))
          (def after ((fn (_ q) (make! q m) (pos-fen q)) (pos-copy p)))
          (def v (coach-judge p m (first rows) (if (< 1 (List length rows)) (List ref 1 rows) ())
                   (if (= (List ref 1 (first rows)) m) () (List ref 3 j))))
          (%put! st %judge ())
          (%put! st %verdict
            (list (first v) (List ref 1 v)
              (List map (fn (_ a) (List append a (list (if (eq? (List ref 2 a) (lit answer)) after (pos-fen p))))) (List ref 2 v))
              (%meanings! st (coach-judge-terms p m (first rows) (if (= (List ref 1 (first rows)) m) () (List ref 3 j))
                               (not (eq? (first v) (lit good)))))))))))

; The meanings of TERMS not yet said this game, as lines, the terms said
; from now on.
(def %meanings!
  (fn (_ st terms)
    (def new (List reject (fn (_ t) (not (null? (List find (fn (_ s) (eq? s t)) (%get st %said))))) terms))
    (def once (List fold (fn (_ acc t) (if (null? (List find (fn (_ s) (eq? s t)) acc)) (List append acc (list t)) acc)) () new))
    (%put! st %said (List append (%get st %said) once))
    (List map coach-meaning once)))

; The search the coach wants now, or (): (KIND P EXCEPT DEPTH MS), to be
; made as search-excluding makes it, P searched with the moves of
; EXCEPT passed over.  Its last report goes to tui-coach-found!.  KIND
; is row (one of the best), mine (your move alone) or threat.  Your
; move's judging comes first, and holds the engine's reply back.
(def tui-coach-wanted
  (fn (_ st)
    (if (not (null? (%get st %judge))) (%judge-next st) (%threat-next st))))

; The threat search wanted in the game's position, or (): once its best
; move is known, on your move, when none was looked for there yet.
(def %threat-next
  (fn (_ st)
    (def p (game-pos (%get st %game)))
    (def fen (pos-fen p))
    (def rows (if (%coaching? st) (if (null? (%cannot-move st)) (%rows-of st p) ()) ()))
    (match
      ((null? rows) ())
      ((if (null? (%get st %threat)) #f (str=? (first (%get st %threat)) fen)) ())
      (#t ((fn (_ passed)
             (if (null? passed) (do (%put! st %threat (pair fen ())) ())
               (list (lit threat) passed () (%row-depth rows) (%coach-ms st))))
           (coach-passed p))))))

; Report R of the search WANTED (tui-coach-wanted's), or () when it
; found no move.
(def tui-coach-found!
  (fn (_ st wanted r)
    (def kind (first wanted))
    (def p (List ref 1 wanted))
    (def j (%get st %judge))
    (def row (if (null? r) () (%row-of r)))
    (match
      ((eq? kind (lit threat))
        ((fn (_ g)
           (def rows (%rows-of st g))
           (%put! st %threat
             (pair (pos-fen g)
               ((fn (_ t) (if (null? t) () (List append t (list (%meanings! st (coach-threat-terms p r))))))
                (if (if (null? r) #t (null? rows)) () (coach-threat p r (first (first rows))))))))
         (game-pos (%get st %game))))
      ((null? j) ())
      ((null? row) (%put! st %judge ()))
      ((eq? kind (lit row))
        (do (%put! st %judge (list (first j) (List ref 1 j) (List append (List ref 2 j) (list row)) (List ref 3 j)))
            (%judge-try! st)))
      (#t (do (%put! st %judge (list (first j) (List ref 1 j) (List ref 2 j) row))
              (%judge-try! st))))))

; What the coach card says: (HEADING LINES), or () with the coach off.
(def %coach-card
  (fn (_ st)
    (def v (%get st %verdict))
    (def t (%threat-shown st))
    (if (not (%coaching? st)) ()
      (list (match ((not (null? (%get st %judge))) "judging")
                   ((not (null? v)) (coach-verdict-text (first v)))
                   (#t ""))
            (List append (%opening-lines st)
              (if (null? v) () (List append (List ref 1 v) (List ref 3 v)))
              (if (null? t) () (pair (first t) (List ref 2 t))))))))

; What is read at first need into slot I by READ of PATH: () when there
; is none to read.
(def %read-once!
  (fn (_ st i read path)
    (when (eq? (%get st i) (lit unread)) (%put! st i (read path)))
    (%get st i)))

; The game's opening, as openings-of answers it, or ().
(def %opening-of
  (fn (_ st)
    (def g (%get st %game))
    (def table (%read-once! st %openings openings-load (openings-path)))
    (def key (Str8 append (game-start g) "|" (io-display-to-str (List length (game-moves g))) "|" (pos-fen (game-pos g))))
    (def c (%get st %opening))
    (match ((null? table) ())
           ((if (null? c) #f (str=? (first c) key)) (rest c))
           (#t ((fn (_ o) (%put! st %opening (pair key o)) o) (openings-of table (game-start g) (game-moves g)))))))

; The coach's lines on the opening: its name, then the move the game
; left the book with, or the note on its family for the few moves after
; the game first came to it.
(def %opening-lines
  (fn (_ st)
    (def o (%opening-of st))
    (if (null? o) ()
      (do (def ply (List length (game-moves (%get st %game))))
          (def notes (%read-once! st %notes openings-notes-load (openings-notes-path)))
          (pair (Str8 append (first o) " " (List ref 1 o))
            (match ((not (str=? (List ref 4 o) "")) (list (Str8 append "Out of the book with " (List ref 4 o) ".")))
                   ((< (- ply (List ref 3 o)) 4) (openings-note notes (openings-family (List ref 1 o))))
                   (#t ())))))))

; The threat in the position shown, when it is the game's and yours to
; move: (LINE ARROWS), or ().
(def %threat-shown
  (fn (_ st)
    (def t (%get st %threat))
    (if (if (null? t) #t (if (null? (rest t)) #t (< -1 (%get st %review)))) ()
      (if (str=? (first t) (pos-fen (game-pos (%get st %game)))) (rest t) ()))))

; The arrows the coach draws on P, the position shown: (FROM TO KIND).
(def %coach-arrows
  (fn (_ st p)
    (def fen (pos-fen p))
    (def v (%get st %verdict))
    (def t (%threat-shown st))
    (List append
      (List map (fn (_ a) (List take 3 a))
        (List filter (fn (_ a) (str=? (List ref 3 a) fen)) (if (if (null? v) #t (not (%coaching? st))) () (List ref 2 v))))
      (if (null? t) () (List ref 1 t)))))

(def %coach!
  (fn (_ st)
    (%put! st %coach (not (%get st %coach)))
    (%coach-clear! st)
    (%store! st (lit coach))
    (%put! st %msg (if (%get st %coach) "The coach judges your moves and warns of threats: j stops." "The coach is off."))))

; --- hints --------------------------------------------------------------------------
;
; i climbs a ladder, a rung a press: the idea, the piece, the square.
; In a game the move is the engine's best, found if need be (the loop
; searches when tui-loop-key? says so, then calls tui-hint!); in a
; puzzle it is the solution's, and the first rung the puzzle's theme.

; The best known for the game's position: (MOVE LINE SCORE), or ().
(def %best-known
  (fn (_ st)
    ((fn (_ rows) (if (null? rows) () ((fn (_ r) (list (List ref 1 r) (List ref 2 r) (first r))) (first rows))))
     (%rows-of st (game-pos (%get st %game))))))

; Move M found for a hint by the loop's search, R its report when given.
(def tui-hint!
  (fn (_ st m . more)
    (def p (game-pos (%get st %game)))
    (def r (if (null? more) (list 0 0 0 0 m (list m)) (first more)))
    (when (null? (%suggested-for st (pos-fen p))) (tui-suggestion! st p 0 r))
    (%hint-step! st)))

; i: the next rung for the position.
(def %hint-step!
  (fn (_ st)
    (def p (game-pos (%get st %game)))
    (def fen (pos-fen p))
    (def z (if (null? (%get st %puzzle)) () (%pz st 1)))
    (def left (if (null? z) () (%pz st 2)))
    (def best
      (if (null? z) (%best-known st)
        (if (null? left) ()
          ((fn (_ line) (list (first line) line 0))
           ((fn (_ q) (List map (fn (_ u) ((fn (_ mv) (make! q mv) mv) (move-parse-uci q u))) left)) (pos-copy p))))))
    (def was (%get st %rung))
    (def n (if (if (null? was) #f (str=? (first was) fen)) (%min 3 (+ 1 (List ref 1 was))) 1))
    (unless (null? best)
      (do (def m (first best))
          (unless (null? z) (%pz! st 5 #t))
          (%put! st %rung (list fen n (if (< 1 n) (move-from m) -1)))
          (%put! st %hint (if (= n 3) m 0))
          (%put! st %msg
            (Str8 append "Hint: "
              (match ((= n 3) (move-san p m))
                     ((= n 2) (Str8 append (coach-piece-text p (move-from m)) "."))
                     ((null? z) (coach-idea p (List ref 1 best) (List ref 2 best)))
                     (#t (puzzle-idea z (coach-idea p (List ref 1 best) (List ref 2 best)))))
              (if (= n 3) "" "  {i} again for more."))))))))

; The square the hint ladder marks in the position shown, or -1.
(def %spot
  (fn (_ st)
    (def r (%get st %rung))
    (if (if (null? r) #t (< -1 (%get st %review))) -1
      (if (str=? (first r) (pos-fen (game-pos (%get st %game)))) (List ref 2 r) -1))))
; --- moves -------------------------------------------------------------------------

; After a move: the game's end said, if it has come.
(def %after-move!
  (fn (_ st) ((fn (_ r) (unless (null? r) (%ended! st r))) (game-result (%get st %game)))))

; The game ended with result R: heard, and said.
(def %ended!
  (fn (_ st r)
    ; a puzzle's end is heard as solved, not as a game's
    (when (null? (%get st %puzzle))
      (%cue! st (match ((str=? (first r) "1/2-1/2") (lit draw))
                       ((eq? (%get st %human) (lit both)) (lit win))
                       ((eq? (%get st %human) (lit white)) (if (str=? (first r) "1-0") (lit win) (lit loss)))
                       (#t (if (str=? (first r) "0-1") (lit win) (lit loss))))))
    (%put! st %msg (Str8 append (%over-text r) ".  {n} starts a new game, {u} takes a move back."))))

; Result R, (RESULT . REASON), as said: White wins by checkmate, Black
; wins on time, Drawn on time against a lone king.
(def %over-text
  (fn (_ r)
    (match ((not (str=? (rest r) "time")) (Str8 append (%result-text (first r)) " by " (rest r)))
           ((str=? (first r) "1/2-1/2") "Drawn on time against a lone king")
           (#t (Str8 append (%result-text (first r)) " on time")))))

(def %result-text
  (fn (_ r)
    (match ((str=? r "1-0") "White wins")
           ((str=? r "0-1") "Black wins")
           (#t "Drawn"))))

; Whether SIDE is one you play.
(def %yours-side?
  (fn (_ st side)
    (match ((%get st %analyse) #t)
           ((eq? (%get st %human) (lit both)) #t)
           ((eq? (%get st %human) (lit white)) (= side 0))
           (#t (= side 8)))))

; Whether the side to move is one you play.
(def %yours? (fn (_ st) (%yours-side? st (pos-side (game-pos (%get st %game))))))

; The position a move is made in: the game's, or the one looked back at.
(def %at (fn (_ st) (if (< (%get st %review) 0) (game-pos (%get st %game)) (first (%shown st)))))

; Play on from the ply looked back at: the moves after it are dropped,
; the clocks taken back with them.
(def %branch!
  (fn (_ st)
    (def g (%get st %game))
    (List for-each
      (fn (_ i) (game-undo! g) (unless (null? (%get st %timer)) (clock-undo! (%get st %timer))))
      (List range 0 (- (List length (game-moves g)) (%get st %review))))
    (%put! st %fell ()) (%put! st %review -1) (%put! st %hint 0) (%coach-clear! st)))

(def %play-move!
  (fn (_ st m)
    (def before (pos-copy (game-pos (%get st %game))))
    (%game-play! st (%get st %game) m)
    (%judge-start! st before m)
    (%put! st %sel -1)
    (%put! st %input "")
    (%put! st %hint 0)
    (%put! st %promo ())
    (%put! st %msg "")
    (when (%get st %analyse) (tui-thinking-clear! st))
    (%after-move! st)))

; Move M made: judged first when a puzzle is being solved.  Made while
; looking back, the game is played on from there.
(def %play!
  (fn (_ st m)
    (def dropped (if (< (%get st %review) 0) 0 (- (List length (game-moves (%get st %game))) (%get st %review))))
    (when (< -1 (%get st %review)) (%branch! st))
    (if (if (null? (%get st %puzzle)) #t (%get st %analyse)) (%play-move! st m) (%puzzle-move! st m "Right.  "))
    (when (if (< 0 dropped) (str=? (%get st %msg) "") #f)
      (%put! st %msg (Str8 append "Played on from there: " (io-display-to-str dropped)
                       (if (= dropped 1) " later move is dropped." " later moves are dropped."))))))

; Whether a move can be made now, and if not, why: a message, or ().
(def %cannot-move
  (fn (_ st)
    (match
      ((< -1 (%get st %review)) "You are looking back: End returns to the game.")
      ((not (null? (%result st))) "The game is over: n starts a new one, u takes a move back.")
      ((not (%yours? st)) "It is not your move.")
      (#t ()))))

; Whether a move can be made where the board shows, and if not, why:
; looking back at a game, your move there plays on from it.
(def %cannot-play
  (fn (_ st)
    (match
      ((< (%get st %review) 0) (%cannot-move st))
      ((not (null? (%get st %puzzle))) (%cannot-move st))
      ((not (%yours-side? st (pos-side (%at st)))) "It is not your move here: [ or ] steps to one that is.")
      (#t ()))))

(def %move-typed!
  (fn (_ st text)
    (def why (%cannot-play st))
    (def m (if (null? why) (move-parse (%at st) text) ()))
    (match
      ((not (null? why)) (%put! st %msg why))
      ((null? m) (do (%cue! st (lit illegal)) (%put! st %msg (%not-legal (%at st) text))))
      (#t (%play! st m)))
    (%put! st %input "")))

; Why TEXT is no move in P.  A promotion named without its piece is told
; how it is written, for a queen and the others.
(def %not-legal
  (fn (_ p text)
    (def q ((fn (_ m) (if (null? m) (move-parse p (Str8 append text "=Q")) m)) (move-parse p (Str8 append text "q"))))
    (if (null? q) (Str8 append "Not a legal move here: " text)
      (Str8 append text " promotes: say to what, " (move-uci q) " or " (move-san p q)
        " for a queen; r, b or n for the others."))))

; The legal moves from square FROM.
(def %moves-from
  (fn (_ st from) (List filter (fn (_ m) (= (move-from m) from)) (legal-moves (%at st)))))

; Pick up or put down at SQ.
(def %pick!
  (fn (_ st sq)
    (def p (%at st))
    (def pc (pos-piece p sq))
    (def own (if (< 0 pc) (= (piece-colour pc) (pos-side p)) #f))
    (def why (%cannot-play st))
    (def sel (%get st %sel))
    (match
      ((not (null? why)) (%put! st %msg why))
      ((= sel sq) (%put! st %sel -1))
      (own (do (%put! st %sel sq) (%put! st %msg "")))
      ((= sel -1) (%put! st %msg "Pick up one of your pieces."))
      (#t (%put-down! st sel sq)))))

(def %put-down!
  (fn (_ st from to)
    (def ms (List filter (fn (_ m) (= (move-to m) to)) (%moves-from st from)))
    (match
      ((null? ms) (do (%cue! st (lit illegal)) (%put! st %sel -1) (%put! st %msg "Not a legal move.")))
      ((null? (rest ms)) (%play! st (first ms)))
      (#t (do (%put! st %promo (pair from to))
              (%put! st %msg "Promote to: click a piece, or q queen, r rook, b bishop, n knight"))))))

; The pieces a promotion waiting for its piece offers, as (SQUARE . KIND):
; down the file of the square put down on, from it toward the middle.
(def %promo-choices
  (fn (_ st)
    (def to (rest (%get st %promo)))
    (def step (if (= (sq-rank to) 7) -1 1))
    (List map (fn (_ i) (pair (sq-make (sq-file to) (+ (sq-rank to) (* i step))) (List ref i (list QUEEN ROOK BISHOP KNIGHT))))
      (List range 0 4))))

; The kind of piece the promotion picker offers on SQ, or 0.
(def %promo-kind-at
  (fn (_ st sq)
    (if (null? (%get st %promo)) 0
      ((fn (_ c) (if (null? c) 0 (rest c))) (List find (fn (_ c) (= (first c) sq)) (%promo-choices st))))))

(def %promo-off!
  (fn (_ st msg) (%put! st %promo ()) (%put! st %sel -1) (%put! st %msg msg)))

; A key while a promotion waits: a letter or a click on the picker
; chooses; a button let go or a drag is not an answer.
(def %promo-key!
  (fn (_ st key)
    (match
      ((str? key) (%promote! st key))
      ((if (pair? key) (eq? (first key) (lit square)) #f)
        ((fn (_ kind) (if (< 0 kind) (%promote-kind! st kind) (%promo-off! st "No promotion made.")))
         (%promo-kind-at st (List ref 1 key))))
      ((if (pair? key) (eq? (first key) (lit mouse)) #f)
        (when (if (= (List ref 1 key) 0) (List ref 4 key) #f)
          ((fn (_ kind) (if (< 0 kind) (%promote-kind! st kind) (%promo-off! st "No promotion made.")))
           (%promo-kind-at st (%square-at st (- (List ref 3 key) 1) (- (List ref 2 key) 1))))))
      (#t (%promo-off! st "")))))

(def %promote!
  (fn (_ st letter)
    (%promote-kind! st (match ((str=? letter "q") QUEEN) ((str=? letter "r") ROOK) ((str=? letter "b") BISHOP)
                              ((str=? letter "n") KNIGHT) (#t 0)))))

(def %promote-kind!
  (fn (_ st kind)
    (def from (first (%get st %promo)))
    (def to (rest (%get st %promo)))
    (def m (List find (fn (_ m) (if (= (move-to m) to) (= (move-promo m) kind) #f)) (%moves-from st from)))
    (match
      ((null? m) (%promo-off! st "No promotion made."))
      (#t (do (%put! st %promo ()) (%play! st m))))))

; --- puzzles -----------------------------------------------------------------------
;
; Puzzle mode holds a Vector: 0 the source the puzzles come from, 1 the
; puzzle, 2 its solution still to play, 3 how many were solved, 4 how
; many tried, 5 whether this one was missed (a wrong move, a hint, the
; answer shown), 6 the clock's time when it was set, 7 how it was
; finished, (TITLE FACTS) as its card says it, or ().  You play the side
; to move; your right moves are answered with the solution's replies.

(def %pz (fn (_ st i) (Vector ref i (%get st %puzzle))))
(def %pz! (fn (_ st i v) (Vector set! i v (%get st %puzzle))))

; The puzzles finished, read from their file the first time they are
; asked for.
(def %record-of
  (fn (_ st)
    (when (null? (%get st %record)) (%put! st %record (record-load (%get st %record-path))))
    (%get st %record)))

; A clock of the milliseconds since TOD, a time of day (seconds .
; microseconds): counted from it, the seconds stay small on a 32-bit word.
(def %clock-from
  (fn (_ tod)
    (fn (_) ((fn (_ now) (+ (* 1000 (- (first now) (first tod))) (int/ (- (rest now) (rest tod)) 1000))) (Sys time-of-day)))))

; Solve the puzzles SOURCE gives, one after another, in the order and
; with those solved passed over or not as the choice has them.
(def tui-puzzles!
  (fn (_ st source) (%set-puzzles! st source puzzle-id (fn (_ s) s))))

; Solve the puzzles LINES of the lichess CSV hold, as tui-puzzles! does:
; a line is made a puzzle only once it is set.
(def tui-puzzle-lines!
  (fn (_ st lines) (%set-puzzles! st lines puzzle-line-id puzzle-parsed)))

; Set what SOURCE gives, ID-OF answering the ID of each and TO-PUZZLES
; making a source of puzzles of them.
(def %set-puzzles!
  (fn (_ st source id-of to-puzzles)
    (def kept (if (%get st %skip) (record-unsolved (%record-of st) source id-of) source))
    (def order (%get st %order))
    (def pz (Vector make 8 ()))
    (Vector set! 0
      (to-puzzles (match ((eq? order (lit random)) (puzzle-shuffled kept (%get st %roll)))
                         ((eq? order (lit one)) (puzzle-one kept (%get st %roll)))
                         (#t kept)))
      pz)
    (Vector set! 3 0 pz)
    (Vector set! 4 0 pz)
    (%put! st %puzzle pz)
    (%put! st %analyse #f)
    (%next-puzzle! st)))

; MS milliseconds as said: 12.4 s, or 2:05 from a minute.
(def %time-text
  (fn (_ ms)
    (def s (int/ ms 1000))
    (if (< s 60)
      (Str8 append (io-display-to-str s) "." (io-display-to-str (int/ (int% ms 1000) 100)) " s")
      (Str8 append (io-display-to-str (int/ s 60)) ":" (Str8 pad-left 2 #\0 (io-display-to-str (int% s 60)))))))

; What is said of puzzle Z finished before: "" when it was not.
(def %before-text
  (fn (_ st z)
    (def r (%record-of st))
    (def best (record-best r (puzzle-id z)))
    (match ((not (null? best)) (Str8 append "  Solved before in " (%time-text best) "."))
           ((record-solved? r (puzzle-id z)) "  Solved before.")
           ((record-played? r (puzzle-id z)) "  Missed before.")
           (#t ""))))

(def %count-text
  (fn (_ st) (Str8 append (io-display-to-str (%pz st 3)) " of " (io-display-to-str (%pz st 4)) " solved")))

(def %next-puzzle!
  (fn (_ st)
    (def z ((%pz st 0)))
    (if (null? z)
      (do (%put! st %msg (Str8 append "No more puzzles: " (%count-text st) "."))
          (%put! st %puzzle ())
          (%put! st %human (lit both)))
      (do (%put! st %game (game-new (puzzle-fen z)))
          (def side (pos-side (game-pos (%get st %game))))
          (%pz! st 1 z)
          (%pz! st 2 (puzzle-solution z))
          (%pz! st 4 (+ 1 (%pz st 4)))
          (%pz! st 5 #f)
          (%pz! st 7 ())
          (%put! st %human (if (= side 0) (lit white) (lit black)))
          (%put! st %view side)
          (%put! st %sel -1) (%put! st %review -1) (%put! st %hint 0) (%put! st %promo ())
          (%put! st %eval ()) (%coach-clear! st)
          (tui-thinking-clear! st)
          (%put! st %msg (Str8 append (puzzle-ask z) ": " (%side-name side) " to move." (%before-text st z)))
          (%pz! st 6 ((%get st %now)))))))

; z: the next puzzle, or the choice of puzzles when none is being solved.
(def %puzzle-key!
  (fn (_ st)
    (if (null? (%get st %puzzle)) (%open! st (lit choose)) (%next-puzzle! st))))

; The choice z offers of the library's puzzles: the key, the theme (as
; puzzle-file-lines takes it), and what is said of it.
(def %choices
  (list (list "1" "mateIn1" "Mate in one")
        (list "2" "mateIn2" "Mate in two")
        (list "3" "mateIn3" "Mate in three")
        (list "4" "mateIn4" "Mate in four")
        (list "5" "mateIn5" "Mate in five")
        (list "f" "fork" "Forks")
        (list "p" "pin" "Pins")
        (list "s" "skewer" "Skewers")
        (list "d" "discoveredAttack" "Discovered attacks")
        (list "t" "trappedPiece" "Trapped pieces")
        (list "h" "hangingPiece" "Pieces left hanging")
        (list "e" "endgame" "Endgames")
        (list "a" "" "All of them")))

; The rating bands < and > step through: what is said, low, high.
(def %bands
  (list (list "any rating" 0 0) (list "rated below 1000" 0 999) (list "rated 1000 to 1399" 1000 1399)
        (list "rated 1400 to 1799" 1400 1799) (list "rated 1800 to 2199" 1800 2199)
        (list "rated 2200 and up" 2200 0)))

; The orders o steps through: the order, and what is said of it.
(def %orders
  (list (pair (lit easiest) "easiest first") (pair (lit random) "in a random order") (pair (lit one) "one at random")))

; The lines of the library holding puzzles of THEME, in the band chosen,
; easiest first: a source.  Raises when the library cannot be read.
(def %chosen
  (fn (_ st theme)
    (def b (List ref (%get st %band) %bands))
    (def lib (puzzle-library))
    (when (null? lib) (Err raise (lit io) "the puzzle library is not there" ()))
    (puzzle-file-lines lib theme (List ref 1 b) (List ref 2 b))))

; Set the puzzles of THEME the choice picks, or say why there are none.
(def %start-chosen!
  (fn (_ st theme)
    (guard (e (%put! st %msg (Str8 append "x-chess: " (if (Err err? e) (e msg) (io-display-to-str e)))))
      (tui-puzzle-lines! st (%chosen st theme)))))

; KEY pressed with the choice shown: < and > another band, o another
; order, u the solved passed over or not, x the built-in puzzles, l the
; puzzle of the day, a theme's key its puzzles; any other closes the
; choice.
(def %choose-key!
  (fn (_ st key)
    (def c (if (str? key) (List find (fn (_ c) (str=? (first c) key)) %choices) ()))
    (match
      ((if (%is? key "<") #t (eq? key (lit left))) (%put! st %band (%max 0 (- (%get st %band) 1))))
      ((if (%is? key ">") #t (eq? key (lit right)))
        (%put! st %band (%min (- (List length %bands) 1) (+ (%get st %band) 1))))
      ((%is? key "o")
        (do (%put! st %order
              ((fn (_ at) (first (if (if (null? at) #t (null? (rest at))) (first %orders) (first (rest at)))))
               (List drop-while (fn (_ o) (not (eq? (first o) (%get st %order)))) %orders)))
            (%store! st (lit order))))
      ((%is? key "u") (do (%put! st %skip (not (%get st %skip))) (%store! st (lit skip))))
      ((%is? key "x") (do (%shut! st) (tui-puzzles! st (puzzle-list-source (puzzle-set)))))
      ((%is? key "l") (do (%shut! st) (%ask-daily! st)))
      ((null? c) (%back! st))
      (#t (do (%shut! st) (%start-chosen! st (List ref 1 c)))))))

; --- the settings box ---------------------------------------------------------------

; The engine's times the box offers: the key, the seconds.
(def %times (list (pair "1" 1) (pair "2" 2) (pair "5" 5) (pair "0" 10)))

; KEY pressed with the settings shown: w b a the side you play, a time's
; key the engine's time, c the next clock and (clock M+S) that one, v j t
; s l as in the game, o the board box, h the sound and (sound S) that
; one, k the music on or off, - and + (or =) its volume a step down or
; up; any other closes the box.
(def %settings-key!
  (fn (_ st key)
    (def time (if (str? key) (List find (fn (_ t) (str=? (first t) key)) %times) ()))
    (match
      ((%is? key "c") (%control! st (%next-control st)))
      ((if (pair? key) (eq? (first key) (lit clock)) #f) (%control! st (%control-of (List ref 1 key))))
      ((%is? key "w") (do (%put! st %human (lit white)) (%put! st %view 0) (%coach-clear! st) (%store! st (lit side))))
      ((%is? key "b") (do (%put! st %human (lit black)) (%put! st %view 8) (%coach-clear! st) (%store! st (lit side))))
      ((%is? key "a") (do (%put! st %human (lit both)) (%coach-clear! st) (%store! st (lit side))))
      ((not (null? time)) (do (%put! st %ms (* 1000 (rest time))) (%store! st (lit ms))))
      ((%is? key "v") (%put! st %view (- 8 (%get st %view))))
      ((%is? key "j") (%coach! st))
      ((%is? key "t") (%put! st %show-think (not (%get st %show-think))))
      ((%is? key "s") (%suggest! st))
      ((%is? key "l") (%analyse! st))
      ((%is? key "o") (%open! st (lit board)))
      ((%is? key "h") (do (%put! st %sound (%next-of %sounds (%get st %sound))) (%store! st (lit sound))))
      ((if (pair? key) (eq? (first key) (lit sound)) #f) (do (%put! st %sound (List ref 1 key)) (%store! st (lit sound))))
      ((%is? key "k") (%set! st %music (lit music) (not (%get st %music))))
      ((%is? key "-") (%volume-step! st -10))
      ((if (%is? key "+") #t (%is? key "=")) (%volume-step! st 10))
      (#t (%back! st)))))

; How loud the window's sounds are, and each as said.
(def %sounds (list (lit off) (lit soft) (lit full)))
(def %sound-name (fn (_ s) (match ((eq? s (lit off)) "off") ((eq? s (lit soft)) "soft") (#t "full"))))

; A loudness as stored: the settings file reads off as #f.
(def %loudness (fn (_ v) (if (eq? v #f) (lit off) v)))

; The music's volume a step of BY up or down, held to 0 to 100.
(def %volume-step!
  (fn (_ st by) (%set! st %volume (lit music-volume) (%max 0 (%min 100 (+ (%get st %volume) by))))))

; The one after X in XS, round to the first.
(def %next-of
  (fn (_ xs x) ((fn (_ more) (if (if (null? more) #t (null? (rest more))) (first xs) (first (rest more)))) (List drop-while (fn (_ y) (not (eq? y x))) xs))))

; A box's items, each (LINE TEXT KEY PILLS): LINE as the terminal shows
; it; TEXT as a window does, KEY what a click on the row presses (or ()),
; PILLS the buttons at its end, each (LABEL KEY ON?).
(def %line-item (fn (_ line) (list line line () ())))
(def %key-item (fn (_ line key) (list line line key ())))
(def %pills-item (fn (_ line text pills) (list line text () pills)))

(def %on-off (fn (_ on) (if on "on" "off")))

(def %toggle-item
  (fn (_ key what label on)
    (%pills-item (Str8 append key "        " what ": " (%on-off on)) label (list (list (%on-off on) key on)))))

; The rows the settings box and the menus share.
(def %side-item
  (fn (_ st)
    (def h (%get st %human))
    (%pills-item (Str8 append "w b a    you play " (match ((eq? h (lit both)) "both sides") ((eq? h (lit black)) "black") (#t "white")))
      "You play"
      (list (list "White" "w" (eq? h (lit white))) (list "Black" "b" (eq? h (lit black))) (list "Both" "a" (eq? h (lit both)))))))

(def %clock-item
  (fn (_ st)
    (%pills-item (Str8 append "c        the clock: " (%control-name st))
      "The clock"
      (List map (fn (_ n) (list n (list (lit clock) n) (str=? n (%control-name st)))) (pair "off" %controls)))))

(def %think-item
  (fn (_ st)
    (def secs (int/ (%get st %ms) 1000))
    (if (%get st %control)
      (%pills-item "1 2 5 0  the engine thinks by the clock" "The engine thinks by the clock" ())
      (%pills-item (Str8 append "1 2 5 0  the engine thinks " (io-display-to-str secs) " s")
        "The engine thinks"
        (List map (fn (_ t) (list (Str8 append (io-display-to-str (rest t)) " s") (first t) (= secs (rest t)))) %times)))))

(def %sound-item
  (fn (_ st)
    (%pills-item (Str8 append "h        sound in a window: " (%sound-name (%get st %sound)))
      "Sound"
      (List map (fn (_ s) (list (%sound-name s) (list (lit sound) s) (eq? s (%get st %sound)))) %sounds))))

(def %volume-item
  (fn (_ st)
    ((fn (_ vol)
       (%pills-item (Str8 append "- +      the music's volume: " vol)
         (Str8 append "Music volume " vol)
         (list (list "-" "-" #f) (list "+" "+" #f))))
     (Str8 append (io-display-to-str (%get st %volume)) "%"))))

(def %settings-items
  (fn (_ st)
    (list (%line-item "Settings") (%line-item "")
          (%side-item st)
          (%clock-item st)
          (%think-item st)
          (%pills-item "v        turn the board" "The board" (list (list "Turn" "v" #f)))
          (%pills-item "o        the board's look, marks and pieces" "Its look and marks" (list (list "Choose" "o" #f)))
          (%sound-item st)
          (%toggle-item "k" "music in a window" "Music" (%get st %music))
          (%volume-item st)
          (%toggle-item "j" "the coach" "The coach" (%get st %coach))
          (%toggle-item "t" "the engine's thinking shown" "The engine's thinking" (%get st %show-think))
          (%toggle-item "s" "suggested moves" "Suggested moves" (%get st %suggest))
          (%toggle-item "l" "analysis" "Analysis" (%get st %analyse))
          (%line-item "")
          (%line-item "any other key: back"))))

; --- the board box ------------------------------------------------------------------

; Setting SLOT, kept as NAME, to V.
(def %set!
  (fn (_ st slot name v) (%put! st slot v) (%store! st name)))

; KEY pressed with the board box shown: c the next look and (board NAME)
; that one, k m x g a setting on or off, d the next slide and (slide S)
; that one, p letters or figures and (pieces P) those; any other goes back
; to the settings.
(def %board-key!
  (fn (_ st key)
    (def keyed? (fn (_ head) (if (pair? key) (eq? (first key) head) #f)))
    (def next-slide
      (fn (_) ((fn (_ at) (first (if (if (null? at) #t (null? (rest at))) (first %slides) (first (rest at)))))
               (List drop-while (fn (_ s) (not (eq? (first s) (%get st %slide)))) %slides))))
    (match
      ((%is? key "c") (%board! st ""))
      ((keyed? (lit board)) (%board! st (List ref 1 key)))
      ((%is? key "k") (%set! st %coords (lit coords) (not (%get st %coords))))
      ((%is? key "m") (%set! st %mark-last (lit mark-last) (not (%get st %mark-last))))
      ((%is? key "x") (%set! st %mark-check (lit mark-check) (not (%get st %mark-check))))
      ((%is? key "g") (%set! st %mark-moves (lit mark-moves) (not (%get st %mark-moves))))
      ((%is? key "d") (%set! st %slide (lit slide) (next-slide)))
      ((keyed? (lit slide)) (%set! st %slide (lit slide) (List ref 1 key)))
      ((%is? key "p") (%set! st %letters (lit letters) (not (%get st %letters))))
      ((keyed? (lit pieces)) (%set! st %letters (lit letters) (eq? (List ref 1 key) (lit letters))))
      (#t (%back! st)))))

(def %board-items
  (fn (_ st)
    (def slide (Assoc find (%get st %slide) %slides))
    (def letters (%get st %letters))
    (list (%line-item "The board") (%line-item "")
          (%pills-item (Str8 append "c        its look: " (first (%get st %theme)))
            "Its look"
            (List map (fn (_ n) (list n (list (lit board) n) (str=? n (first (%get st %theme)))))
              (List reject (fn (_ n) (str=? n "ascii")) (tui-theme-names))))
          (%toggle-item "k" "the ranks and files named" "Coordinates" (%get st %coords))
          (%toggle-item "m" "the last move marked" "The last move" (%get st %mark-last))
          (%toggle-item "x" "a king in check marked" "A king in check" (%get st %mark-check))
          (%toggle-item "g" "where a piece can go marked" "Where a piece can go" (%get st %mark-moves))
          (%pills-item (Str8 append "d        a move slides: " (List ref 2 slide))
            "A move slides"
            (List map (fn (_ s) (list (List ref 2 s) (list (lit slide) (first s)) (eq? (first s) (first slide)))) %slides))
          (%pills-item (Str8 append "p        the pieces: " (if letters "letters" "figures"))
            "The pieces"
            (list (list "figures" (list (lit pieces) (lit figures)) (not letters))
                  (list "letters" (list (lit pieces) (lit letters)) letters)))
          (%line-item "")
          (%line-item "any other key: back"))))

; --- the boxes and the menu ----------------------------------------------------------
;
; The boxes open over the board are a stack, the one shown first: help
; (its pages), about (what the box under it is for), choose (the
; puzzles), settings, board, and the menu's boxes, menu and its sections
; game, engine, coach, puzzles, sound and helps.  Escape, or a key a box does not take, goes back a box; what
; leaves for the game, a puzzle chosen or a menu's entry acted on, shuts
; them all.

(def %box (fn (_ st) (if (null? (%get st %boxes)) () (first (%get st %boxes)))))
(def %boxed? (fn (_ st) (not (null? (%get st %boxes)))))
(def %open! (fn (_ st b) (%put! st %boxes (pair b (%get st %boxes)))))
(def %back! (fn (_ st) (unless (null? (%get st %boxes)) (%put! st %boxes (rest (%get st %boxes))))))
(def %shut! (fn (_ st) (%put! st %boxes ())))

; TEXT with its first letter a capital.
(def %capital
  (fn (_ text)
    ((fn (_ i) (if (null? i) text (Str8 append (Str8 slice i (+ i 1) "ABCDEFGHIJKLMNOPQRSTUVWXYZ") (Str8 slice 1 (Str8 length text) text))))
     (if (str=? text "") () (Str8 index-of (Str8 slice 0 1 text) "abcdefghijklmnopqrstuvwxyz")))))

; An entry of a menu: KEY, then LABEL, as the settings' rows are; a
; window shows LABEL with a capital, and the key as a button at the
; row's end, where the settings' rows have theirs.
(def %entry
  (fn (_ key label)
    (list (Str8 append (Str8 pad-right 9 #\space key) label) (%capital label) key (list (list key key #f)))))

; Each menu box's entries, (KEY KIND ARG): KIND open (the box ARG), set
; (a setting, as the settings box takes KEY; the box stays), page (the
; help open at page ARG, over the menu), act (the
; key as on the board, the boxes shut), text (the command line put up
; with ARG, (COMMAND SAY)) or do (ARG, a function of the state, the boxes
; shut).  A KEY that is a symbol stands for the keys (KEY VALUE) the
; pills of a row press.
(def %menus
  (list (list (lit menu) (list "g" (lit open) (lit game)) (list "b" (lit open) (lit board)) (list "e" (lit open) (lit engine))
              (list "c" (lit open) (lit coach)) (list "p" (lit open) (lit puzzles)) (list "s" (lit open) (lit sound))
              (list "h" (lit open) (lit helps)))
        (list (lit game) (list "n" (lit act) ()) (list "u" (lit act) ()) (list "w" (lit set) ()) (list "b" (lit set) ())
              (list "a" (lit set) ()) (list "c" (lit set) ()) (list (lit clock) (lit set) ()) (list "v" (lit set) ())
              (list "l" (lit set) ()) (list "m" (lit act) ())
              (list "f" (lit text) (list "fen " "Type the position as FEN, then Enter; Esc leaves it."))
              (list "p" (lit text) (list "save " "Type the file to save the game to, then Enter.")))
        (list (lit engine) (list "1" (lit set) ()) (list "2" (lit set) ()) (list "5" (lit set) ()) (list "0" (lit set) ())
              (list "t" (lit set) ())
              (list "d" (lit text) (list "depth " "Type how many plies deep the engine may look, then Enter."))
              (list "e" (lit text) (list "engine " "Type a UCI engine's program and its arguments, then Enter.")))
        (list (lit coach) (list "j" (lit set) ()) (list "s" (lit set) ()) (list "i" (lit act) ()))
        (list (lit puzzles) (list "z" (lit act) ()) (list "d" (lit do) (fn (_ st) (%ask-daily! st)))
              (list "t" (lit text) (list "puzzle " "Type a puzzle theme, fork or mateIn2 say, then Enter."))
              (list "f" (lit text) (list "puzzles " "Type a lichess puzzle file, then a theme and a rating range if you like.")))
        (list (lit sound) (list "h" (lit set) ()) (list (lit sound) (lit set) ()) (list "k" (lit set) ())
              (list "-" (lit set) ()) (list "+" (lit set) ()) (list "=" (lit set) ()))
        (list (lit helps) (list "m" (lit page) 0) (list "p" (lit page) 1) (list "c" (lit page) 2) (list "z" (lit page) 3)
              (list "k" (lit page) 4))))

; The entry KEY makes in the menu box shown, or ().
(def %menu-entry
  (fn (_ st key)
    ((fn (_ m)
       (if (null? m) ()
         (List find (fn (_ e) (if (str? (first e)) (%is? key (first e)) (if (pair? key) (eq? (first key) (first e)) #f))) (rest m))))
     (List find (fn (_ m) (eq? (first m) (%box st))) %menus))))

; What KEY does in the menu box shown: open, set, page, act, text, do, or ().
(def %menu-kind (fn (_ st key) ((fn (_ e) (if (null? e) () (List ref 1 e))) (%menu-entry st key))))

; KEY pressed with a menu box shown.
(def %menu-key!
  (fn (_ st key)
    (def e (%menu-entry st key))
    (def kind (if (null? e) () (List ref 1 e)))
    (def arg (if (null? e) () (List ref 2 e)))
    (match
      ((eq? kind (lit open)) (%open! st arg))
      ((eq? kind (lit set)) (%settings-key! st key))
      ((eq? kind (lit page)) (do (%put! st %page arg) (%open! st (lit help))))
      ((eq? kind (lit act)) (do (%shut! st) (%key! st key)))
      ((eq? kind (lit text)) (do (%shut! st) (%put! st %command (first arg)) (%put! st %msg (List ref 1 arg))))
      ((eq? kind (lit do)) (do (%shut! st) (arg st)))
      (#t (%back! st)))))

(def %menu-foot (list (%line-item "") (%line-item "Esc: back · ?: what this box is for")))

; The items of menu box B.
(def %menu-items
  (fn (_ st b)
    (def titled (fn (_ title rows) (List append (list (%line-item title) (%line-item "")) rows %menu-foot)))
    (match
      ((eq? b (lit menu))
        (titled "Menu" (list (%entry "g" "the game") (%entry "b" "the board") (%entry "e" "the engine") (%entry "c" "the coach")
                             (%entry "p" "puzzles") (%entry "s" "sound") (%entry "h" "help"))))
      ((eq? b (lit game))
        (titled "Game" (list (%entry "n" "a new game") (%entry "u" "take back a move") (%side-item st) (%clock-item st)
                             (%entry "v" "turn the board") (%toggle-item "l" "analysis" "Analysis" (%get st %analyse))
                             (%entry "m" "the engine moves now") (%entry "f" "set up a position...") (%entry "p" "save the game..."))))
      ((eq? b (lit engine))
        (titled "Engine" (list (%think-item st)
                               (%toggle-item "t" "the engine's thinking shown" "Its thinking shown" (%get st %show-think))
                               (%entry "d" (Str8 append "how deep it looks..." (if (< (%get st %depth) 64) (Str8 append " (" (io-display-to-str (%get st %depth)) ")") "")))
                               (%entry "e" (Str8 append "play another engine... (" (player-name (%get st %engine)) ")")))))
      ((eq? b (lit coach))
        (titled "Coach" (list (%toggle-item "j" "the coach" "The coach" (%get st %coach))
                              (%toggle-item "s" "suggested moves" "Suggested moves" (%get st %suggest))
                              (%entry "i" "a hint"))))
      ((eq? b (lit puzzles))
        (titled "Puzzles" (list (%entry "z" (if (null? (%get st %puzzle)) "choose puzzles" "the next puzzle"))
                                (%entry "d" "the puzzle of the day") (%entry "t" "puzzles on a theme...")
                                (%entry "f" "puzzles from a file..."))))
      ((eq? b (lit sound))
        (titled "Sound" (list (%sound-item st) (%toggle-item "k" "music in a window" "Music" (%get st %music)) (%volume-item st))))
      (#t (titled "Help" (list (%entry "m" "moving") (%entry "p" "the panel") (%entry "c" "the coach")
                              (%entry "z" "puzzles") (%entry "k" "the keys")))))))

; The items of the box shown, as a terminal shows them, or () for none.
(def %box-items
  (fn (_ st)
    (def b (%box st))
    (match ((null? b) ())
           ((eq? b (lit help)) (%help-items st (lit terminal)))
           ((eq? b (lit about)) (%about-items st))
           ((eq? b (lit choose)) (%choice-items st))
           ((eq? b (lit board)) (%board-items st))
           ((eq? b (lit settings)) (%settings-items st))
           (#t (%menu-items st b)))))

; The milliseconds a move slides in a window.
(def tui-slide-ms (fn (_ st) (List ref 1 (Assoc find (%get st %slide) %slides))))

; Fetch the puzzle of the day once the screen says so: the fetch takes
; seconds.
(def %ask-daily!
  (fn (_ st)
    (%put! st %msg "Asking lichess for the puzzle of the day...")
    (%put! st %pending %daily!)))

; Set the puzzle of the day, or say why there is none, or that it is
; solved.
(def %daily!
  (fn (_ st)
    (def d (%get st %daily))
    (guard (e (%put! st %msg (Str8 append "x-chess: " (if (Err err? e) (e msg) (io-display-to-str e)))))
      ((fn (_ got)
         (def z (first got))
         (if (if (%get st %skip) (record-solved? (%record-of st) (puzzle-id z)) #f)
           (%put! st %msg (Str8 append "You have solved today's puzzle, " (puzzle-id z) ", rated " (io-display-to-str (puzzle-rating z)) "."))
           (do (tui-puzzles! st (puzzle-list-source (list z)))
               (unless (str=? (rest got) "") (%put! st %msg (Str8 append "x-chess: " (rest got) ".  " (%get st %msg)))))))
       (daily-get (first d) (rest d))))))

; The work the screen waited for, done: whether there was any.
(def tui-work!
  (fn (_ st)
    ((fn (_ w) (if (null? w) #f (do (%put! st %pending ()) (w st) #t))) (%get st %pending))))

; The lines holding the puzzles of :puzzles FILE [THEME] [LOW-HIGH], as
; WORDS: a source.
(def %file-puzzles
  (fn (_ words)
    (def more (rest words))
    (def range-word (List find (fn (_ w) (not (null? (puzzle-range w)))) more))
    (def theme (List find (fn (_ w) (null? (puzzle-range w))) more))
    (def range (if (null? range-word) (pair 0 0) (puzzle-range range-word)))
    (puzzle-file-lines (first words) (if (null? theme) "" theme) (first range) (rest range))))

; Your move M in the puzzle, LEAD said before what follows when it is right.
(def %puzzle-move!
  (fn (_ st m lead)
    (def left (%pz st 2))
    (def p (game-pos (%get st %game)))
    (def verdict (if (null? left) (pair (lit free) ()) (puzzle-judge (%pz st 1) p m left)))
    (match
      ((eq? (first verdict) (lit free)) (%play-move! st m))
      ((eq? (first verdict) (lit wrong))
        (do (%pz! st 5 #t) (%cue! st (lit illegal))
            (%put! st %sel -1) (%put! st %input "")
            (%put! st %msg (Str8 append "Not " (move-san p m) ": try again.  {i} shows a hint, {m} the move."))))
      ((eq? (first verdict) (lit solved)) (%solved! st m lead))
      (#t (%right! st m lead (rest verdict))))))

(def %solved!
  (fn (_ st m lead)
    (%play-move! st m)
    (%finished! st lead)))

(def %finished!
  (fn (_ st lead)
    (%pz! st 2 ())
    (unless (%pz st 5) (do (%pz! st 3 (+ 1 (%pz st 3))) (%cue! st (lit solved))))
    (def ms (- ((%get st %now)) (%pz st 6)))
    (def best (record-best (%record-of st) (puzzle-id (%pz st 1))))
    (record-add! (%record-of st) (%pz st 1) (not (%pz st 5)) ms)
    (%pz! st 7
      (list (if (%pz st 5) "Done" (Str8 append "Solved in " (%time-text ms)))
            (Str8 append
              (match ((%pz st 5) "")
                     ((null? best) "")
                     ((< ms best) (Str8 append "Faster than your " (%time-text best) " · "))
                     (#t (Str8 append "Your best " (%time-text best) " · ")))
              (%count-text st))))
    (%put! st %msg
      (Str8 append lead
        (match ((%pz st 5) "Done")
               ((null? best) (Str8 append "Solved in " (%time-text ms)))
               ((< ms best) (Str8 append "Solved in " (%time-text ms) ", faster than your " (%time-text best)))
               (#t (Str8 append "Solved in " (%time-text ms) ", your best " (%time-text best))))
        " (" (%count-text st) "): z for the next puzzle."))))

; M was right: it is made, and the first of LEFT, the line on from it,
; is the reply.
(def %right!
  (fn (_ st m lead left)
    (%play-move! st m)
    (def g (%get st %game))
    (def reply (if (null? left) () (move-parse-uci (game-pos g) (first left))))
    (if (null? reply) (%finished! st lead)
      (do (def san (move-san (game-pos g) reply))
          (%game-play! st g reply)
          (%pz! st 2 (rest left))
          (%put! st %msg (Str8 append lead (%side-name (- 8 (pos-side (game-pos g)))) " replies " san ": your move."))))))

; m in a puzzle: the solution's next move made for you.
(def %puzzle-answer!
  (fn (_ st)
    (def left (if (null? (%get st %puzzle)) () (%pz st 2)))
    (unless (null? left)
      (do (def p (game-pos (%get st %game)))
          (def m (move-parse-uci p (first left)))
          (%pz! st 5 #t)
          (%puzzle-move! st m (Str8 append "The move is " (move-san p m) ".  "))))))

; --- keys --------------------------------------------------------------------------

; The characters a move is typed with, and once one is begun, the
; letters of a promotion in long algebraic (b7b8q), which are keys
; of their own on an empty line.
(def %move-chars "abcdefgh12345678NBRQKOo0x=+#-")
(def %promo-chars "qrn")

(def %move-char?
  (fn (_ st key)
    (if (str? key)
      (if (= (Str8 length key) 1)
        (if (Str8 includes? key %move-chars) #t
          (if (str=? (%get st %input) "") #f (Str8 includes? key %promo-chars)))
        #f)
      #f)))

(def %cursor-step!
  (fn (_ st df dr)
    ; the arrows move as the board is seen
    (def flip (if (= (%get st %view) 0) 1 -1))
    (def sq (%get st %cursor))
    (def f (+ (sq-file sq) (* df flip)))
    (def r (+ (sq-rank sq) (* dr flip)))
    (%put! st %cursor-on #t)
    (when (if (< -1 f) (if (< f 8) (if (< -1 r) (< r 8) #f) #f) #f)
      (%put! st %cursor (sq-make f r)))))

; The ply shown: the game's last, or the one looked back at.
(def %review-at
  (fn (_ st) (if (< (%get st %review) 0) (List length (game-moves (%get st %game))) (%get st %review))))

; Go back or forward through the game K plies: the ply shown.  A move
; clicked in a window's list, (ply N), goes to the ply after it.
(def %review!
  (fn (_ st k)
    (def n (List length (game-moves (%get st %game))))
    (def at (%review-at st))
    (def to (%max 0 (%min n (+ at k))))
    (%put! st %review (if (= to n) -1 to))
    (%put! st %sel -1)
    (%put! st %msg (if (= to n) "" (Str8 append "Looking back at move " (io-display-to-str (int/ (+ to 1) 2))
                                     ": [ and ] step, End returns, your move plays on from here.")))))

(def %new-game!
  (fn (_ st fen)
    (%put! st %game (game-new fen))
    (%put! st %sel -1) (%put! st %review -1) (%put! st %hint 0) (%put! st %promo ())
    (%put! st %eval ()) (%put! st %puzzle ()) (%coach-clear! st) (%put! st %said ())
    ; a new game opens with no move marked: suggestions are asked for again
    (%put! st %suggest #f)
    (%clock-new! st)
    (tui-thinking-clear! st)
    (%put! st %msg "A new game.")))

(def %undo!
  (fn (_ st)
    (def g (%get st %game))
    ; a move taken back takes the clocks back with it, a fallen flag too
    (def back! (fn (_) (game-undo! g) (unless (null? (%get st %timer)) (clock-undo! (%get st %timer)))))
    (match
      ((null? (game-moves g)) (%put! st %msg "There is no move to take back."))
      (#t (do (%put! st %fell ())
              (back!)
              ; your move and the engine's reply go back together
              (when (if (tui-engine-to-move? st) (not (null? (game-moves g))) #f) (back!))
              (%put! st %sel -1) (%put! st %review -1) (%put! st %hint 0) (%coach-clear! st)
              (%put! st %msg "Taken back."))))))

; Play the other side: the engine takes the one you had.
(def %swap!
  (fn (_ st)
    (def h (%get st %human))
    (%put! st %human (match ((eq? h (lit white)) (lit black)) ((eq? h (lit black)) (lit white)) (#t (lit both))))
    (%put! st %view (if (eq? (%get st %human) (lit black)) 8 0))
    (%coach-clear! st)
    (%put! st %msg (Str8 append "You play " (match ((eq? (%get st %human) (lit both)) "both sides")
                                               ((eq? (%get st %human) (lit black)) "black") (#t "white")) "."))))

; Key KEY pressed: the state changed, the clock running or stopped as it
; now asks (a box opened stops it).  The loop asks afterwards whether the
; engine is to think (tui-engine-to-move?, tui-wants).
(def tui-key!
  (fn (_ st key)
    (%key! st key)
    (when (%timed? st) (%clock-follow! st (%now-ms st)))))

(def %key!
  (fn (_ st key)
    (match
      ((not (null? (%get st %command))) (%command-key! st key))
      ((eq? key (lit menu)) (%open! st (lit menu)))
      ((eq? (%box st) (lit about)) (%back! st))
      ; ? with a box open says what the box is for
      ((if (%is? key "?") (%boxed? st) #f) (%open! st (lit about)))
      ((eq? (%box st) (lit choose)) (%choose-key! st key))
      ((eq? (%box st) (lit board)) (%board-key! st key))
      ((eq? (%box st) (lit settings)) (%settings-key! st key))
      ((eq? (%box st) (lit help)) (%help-key! st key))
      ((%boxed? st) (%menu-key! st key))
      ((not (null? (%get st %promo))) (%promo-key! st key))
      ((if (pair? key) (eq? (first key) (lit square)) #f) (%square-key! st (List ref 1 key)))
      ((if (pair? key) (eq? (first key) (lit mouse)) #f) (%mouse! st key))
      ((%move-char? st key) (%put! st %input (Str8 append (%get st %input) key)))
      ((eq? key (lit backspace))
        (%put! st %input (if (str=? (%get st %input) "") "" (Str8 slice 0 (- (Str8 length (%get st %input)) 1) (%get st %input)))))
      ((eq? key (lit enter))
        (if (str=? (%get st %input) "") (%pick! st (%get st %cursor)) (%move-typed! st (%get st %input))))
      ((str=? (if (str? key) key "") " ") (%pick! st (%get st %cursor)))
      ; Escape clears what is half done, and with nothing to clear opens the menu
      ((eq? key (lit escape))
        (if (if (str=? (%get st %input) "") (if (= (%get st %sel) -1) (= (%get st %hint) 0) #f) #f)
          (%open! st (lit menu))
          (do (%put! st %input "") (%put! st %sel -1) (%put! st %hint 0) (%put! st %msg ""))))
      ((eq? key (lit up)) (%cursor-step! st 0 1))
      ((eq? key (lit down)) (%cursor-step! st 0 -1))
      ((eq? key (lit left)) (%cursor-step! st -1 0))
      ((eq? key (lit right)) (%cursor-step! st 1 0))
      ((eq? key (lit home)) (%review! st -10000))
      ((eq? key (lit end)) (%review! st 10000))
      ((%is? key "[") (%review! st -1))
      ((%is? key "]") (%review! st 1))
      ((if (%is? key "q") #t (eq? key (lit interrupt))) (%put! st %quit #t))
      ((%is? key "?") (%open! st (lit help)))
      ((%is? key ",") (%open! st (lit settings)))
      ((if (pair? key) (eq? (first key) (lit ply)) #f) (%review! st (- (List ref 1 key) (%review-at st))))
      ((%is? key "u") (if (null? (%get st %puzzle)) (%undo! st) (%put! st %msg "In a puzzle: {z} goes on to the next one.")))
      ((%is? key "n") (%new-game! st ()))
      ((%is? key "v") (%put! st %view (- 8 (%get st %view))))
      ((%is? key "w") (%swap! st))
      ((%is? key "t") (%put! st %show-think (not (%get st %show-think))))
      ((%is? key "p") (%set! st %letters (lit letters) (not (%get st %letters))))
      ((%is? key "l") (%analyse! st))
      ((%is? key ":") (%put! st %command ""))
      ((%is? key "z") (%puzzle-key! st))
      ((%is? key "j") (%coach! st))
      ((%is? key "s") (%suggest! st))
      ((%is? key "i") (%hint-step! st))
      ((%is? key "m") (%puzzle-answer! st))
      (#t ()))))

(def %is? (fn (_ key s) (if (str? key) (str=? key s) #f)))

(def %analyse!
  (fn (_ st)
    (%put! st %analyse (not (%get st %analyse)))
    (%coach-clear! st)
    (tui-thinking-clear! st)
    (%put! st %msg (if (%get st %analyse) "Analysing: both sides are yours; l stops." "Analysis stopped."))))

; Whether the loop takes KEY itself, to run the engine: a hint (i) when
; the best move is not known yet, or a move now (m), but not in a
; puzzle, whose solution gives them.
(def tui-loop-key?
  (fn (_ st key)
    ; m and i do this only on the board, or from a menu's entry for them,
    ; which the menu closes for: not with a box open or a command typed
    (def entry? (eq? (%menu-kind st key) (lit act)))
    (def free (if entry? #t (if (%boxed? st) #f (null? (%get st %command)))))
    (def yes (if free (if (null? (%get st %puzzle)) (if (%is? key "i") (null? (%best-known st)) (%is? key "m")) #f) #f))
    (when (if yes entry? #f) (%shut! st))
    yes))

; --- the mouse ---------------------------------------------------------------------

; A press of the left button, KEY (mouse BUTTON COL ROW PRESS?), on a square.
(def %mouse!
  (fn (_ st key)
    (def b (List ref 1 key))
    (def col (- (List ref 2 key) 1))
    (def row (- (List ref 3 key) 1))
    (def sq (%square-at st row col))
    (when (if (= b 0) (if (List ref 4 key) (< -1 sq) #f) #f) (%square-key! st sq))))

; A square chosen, KEY (square SQ): by a click, or a piece let go on it.
(def %square-key! (fn (_ st sq) (%put! st %cursor sq) (%pick! st sq)))

; --- : commands --------------------------------------------------------------------

(def %command-key!
  (fn (_ st key)
    (def text (%get st %command))
    (match
      ((eq? key (lit enter)) (do (%put! st %command ()) (%run-command! st text)))
      ((eq? key (lit escape)) (%put! st %command ()))
      ((eq? key (lit backspace))
        (%put! st %command (if (str=? text "") () (Str8 slice 0 (- (Str8 length text) 1) text))))
      ((str? key) (%put! st %command (Str8 append text key)))
      (#t ()))))

(def %words (fn (_ line) (List reject (fn (_ w) (str=? w "")) (Str8 split " " line))))

; The PGN tags a game is saved with: on a clock, its TimeControl in
; seconds, BASE+INC, and the Termination when a flag fell.
(def %pgn-tags
  (fn (_ st)
    (def k (if (%timed? st) (%get st %timer) ()))
    (List append (list (pair "Event" "x-chess game"))
      (if (null? k) ()
        (list (pair "TimeControl" (Str8 append (io-display-to-str (int/ (clock-base k) 1000)) "+" (io-display-to-str (int/ (clock-increment k) 1000))))))
      (if (tui-fell? st) (list (pair "Termination" "time forfeit")) ()))))

(def %run-command!
  (fn (_ st line)
    (def words (%words line))
    (def cmd (if (null? words) "" (first words)))
    (def arg (if (null? words) "" (Str8 join " " (rest words))))
    (def n ((fn (_ v) (if (null? v) 0 v)) (parse-int arg)))
    (match
      ((str=? cmd "") ())
      ((str=? cmd "q") (%put! st %quit #t))
      ((str=? cmd "quit") (%put! st %quit #t))
      ((str=? cmd "new") (%new-game! st ()))
      ((str=? cmd "fen")
        (if (str=? arg "") (%put! st %msg (pos-fen (game-pos (%get st %game))))
          (guard (e (%put! st %msg (Str8 append "x-chess: " (e msg)))) (%new-game! st arg))))
      ((str=? cmd "time")
        (if (< 0 n) (do (%put! st %ms (* n 1000)) (%put! st %msg (Str8 append "The engine thinks " arg " s.")))
          (%put! st %msg "time takes a number of seconds")))
      ((str=? cmd "clock")
        (match ((str=? arg "") (%put! st %msg (if (%get st %control) (Str8 append "The clock is " (%control-name st) ".") "There is no clock.")))
               ((str=? arg "off") (%control! st #f))
               ((null? (clock-control arg)) (%put! st %msg "clock takes minutes and seconds added a move, M+S, or off"))
               (#t (%control! st (clock-control arg)))))
      ((str=? cmd "depth")
        (if (< 0 n) (do (%put! st %depth n) (%put! st %msg (Str8 append "The engine looks " arg " plies deep at most.")))
          (%put! st %msg "depth takes a number of plies")))
      ((str=? cmd "white") (do (%put! st %human (lit white)) (%put! st %view 0)))
      ((str=? cmd "black") (do (%put! st %human (lit black)) (%put! st %view 8)))
      ((str=? cmd "both") (%put! st %human (lit both)))
      ((str=? cmd "engine")
        (if (str=? arg "") (%put! st %msg (Str8 append "The engine is " (player-name (%get st %engine)) "."))
          (guard (e (%put! st %msg (Str8 append "x-chess: " (e msg))))
            (do (def pl (player-start arg))
                (player-quit! (%get st %engine))
                (%put! st %engine pl)
                (%put! st %msg (Str8 append "The engine is " (player-name pl) "."))))))
      ((str=? cmd "coach") (%coach! st))
      ((str=? cmd "suggest") (%suggest! st))
      ((str=? cmd "board") (%board! st arg))
      ((str=? cmd "puzzle")
        (match ((str=? arg "") (%open! st (lit choose))) ((str=? arg "daily") (%ask-daily! st)) (#t (%start-chosen! st arg))))
      ((str=? cmd "puzzles")
        (if (str=? arg "") (%put! st %msg "puzzles takes a file, then a theme and a rating range if you like")
          (guard (e (%put! st %msg (Str8 append "x-chess: " (e msg))))
            (tui-puzzle-lines! st (%file-puzzles (rest words))))))
      ((str=? cmd "save")
        (if (str=? arg "") (%put! st %msg "save takes a file name")
          (guard (e (%put! st %msg (Str8 append "x-chess: " (e msg))))
            (do (File write-all arg (game-pgn (%get st %game) (%pgn-tags st)
                                      ((fn (_ r) (if (null? r) "*" (first r))) (%result st))))
                (%put! st %msg (Str8 append "Saved to " arg "."))))))
      (#t (%put! st %msg (Str8 append "No such command: " cmd ".  {menu} reaches every command."))))))

; --- drawing -----------------------------------------------------------------------
;
; A theme is how the board is drawn: a row of %themes, (NAME FIGURES
; COLOURS), the colours the 256-colour palette's.  FIGURES says what a
; piece is drawn as: figures, each side the solid one in its own colour,
; or ascii, letters (white's in upper case) and no colour at all, the
; marks made with characters and reverse video.  COLOURS are the
; squares' backgrounds, light then dark, plain, of the last move, of the
; piece picked up, of the arrows' square and of a hint; a king in check's;
; white's and black's pieces; the dots on the squares a piece picked up
; can go to, and on the pieces it can take; and the bar's two sides.
; The pieces are bold in every theme.

(def %themes
  (list (list "wood" (lit figures) (list 180 137 186 143 114 71 117 74 116 73 203 231 16 65 160 253 238))
        (list "marble" (lit figures) (list 254 244 186 143 114 71 117 74 116 73 203 231 16 236 160 253 238))
        (list "slate" (lit figures) (list 146 60 186 143 114 71 146 103 180 137 203 231 16 24 160 253 238))
        (list "green" (lit figures) (list 108 65 186 143 179 136 110 67 116 73 167 231 16 22 160 253 238))
        (list "blue" (lit figures) (list 110 67 186 143 114 71 146 103 180 137 203 231 16 24 160 253 238))
        (list "grey" (lit figures) (list 248 242 186 143 114 71 117 74 116 73 203 231 16 236 160 253 238))
        ; a book's diagram hatches its dark squares, which a terminal cannot:
        ; they are a pale grey under near-white light ones
        (list "diagram" (lit figures) (list 254 249 186 143 114 71 117 74 116 73 203 231 16 236 160 253 238))
        (list "ascii" (lit ascii) (List repeat 17 ()))))

; The theme named NAME, or ().
(def tui-theme (fn (_ name) (List find (fn (_ t) (str=? (first t) name)) %themes)))
(def tui-theme-names (fn (_) (List map first %themes)))

(def %ascii? (fn (_ st) (eq? (List ref 1 (%get st %theme)) (lit ascii))))

; Colour I of the theme: 0 the light squares, as %themes lists them.
(def %colour (fn (_ st i) (List ref i (List ref 2 (%get st %theme)))))

; TEXT as the theme draws it: in ascii the separators and the typing
; cursor are ASCII too.
(def %plain
  (fn (_ st text)
    (if (%ascii? st) (Str8 replace "▏" "_" (Str8 replace "·" "|" text)) text)))

; :board NAME, or the next theme when NAME is empty.
(def %board!
  (fn (_ st name)
    (def names (tui-theme-names))
    (def next
      (fn (self l)
        (match ((null? l) (first names))
               ((str=? (first l) (first (%get st %theme))) (if (null? (rest l)) (first names) (first (rest l))))
               (#t (self (rest l))))))
    (def t (tui-theme (if (str=? name "") (next names) name)))
    (if (null? t)
      (%put! st %msg (Str8 append "No such board: " name ".  They are " (Str8 join ", " names) "."))
      (do (%put! st %theme t)
          (%store! st (lit board))
          (%put! st %msg (Str8 append "The " (first t) " board."))))))

; Square sizes: rows and columns a square takes, by the room there is.
(def %layout
  (fn (_ rows cols)
    (match ((if (< 28 rows) (< 85 cols) #f) (list 3 7))
           ((if (< 20 rows) (< 69 cols) #f) (list 2 5))
           (#t (list 1 3)))))

(def %layout-v (Vector make 2 1))

; The board's top row and left column on the screen.
(def %top 1)
(def %left 2)

; The square at screen ROW and COL, or -1.
(def %square-at
  (fn (_ st row col)
    (def h (Vector ref 0 %layout-v))
    (def w (Vector ref 1 %layout-v))
    (def r (if (< row %top) -1 (int/ (- row %top) h)))
    (def c (if (< col %left) -1 (int/ (- col %left) w)))
    (if (if (< -1 r) (if (< r 8) (if (< -1 c) (< c 8) #f) #f) #f) (%sq-of st r c) -1)))

; Board row R and column C, as seen, to a square.
(def %sq-of
  (fn (_ st r c) (if (= (%get st %view) 0) (sq-make c (- 7 r)) (sq-make (- 7 c) r))))

(def %figures-black (list "" "♟" "♞" "♝" "♜" "♛" "♚"))
(def %letters-list (list "" "P" "N" "B" "R" "Q" "K"))

; Piece PC as text: in ascii black's letters are in lower case; with
; letters asked for, both sides' in upper case and told apart by colour.
(def %piece-text
  (fn (_ st pc)
    (def k (piece-kind pc))
    (match ((%ascii? st) (if (= (piece-colour pc) 0) (List ref k %letters-list) (Str8 downcase (List ref k %letters-list))))
           ((%get st %letters) (List ref k %letters-list))
           (#t (List ref k %figures-black)))))

; Piece PC on a square drawn in SQ-STYLE: bold, in its side's colour,
; reversed with the square.
(def %piece-style
  (fn (_ st pc sq-style)
    (Style make (if (Style has? sq-style (lit reverse)) (list (lit bold) (lit reverse)) (list (lit bold)))
      (%colour st (if (= (piece-colour pc) 0) 11 12)) (Style bg sq-style))))

; The position shown: the game's, or the one looked back at.
(def %shown
  (fn (_ st)
    (def g (%get st %game))
    (def k (%get st %review))
    (if (< k 0) (pair (game-pos g) (if (null? (game-moves g)) 0 (List last (game-moves g))))
      (do (def p (%start-pos st))
          (def ms (List take k (game-moves g)))
          (List for-each (fn (_ m) (make! p m)) ms)
          (pair p (if (null? ms) 0 (List last ms)))))))

; What marks square SQ of P: check, sel, cur, hint, last or plain.
(def %mark
  (fn (_ st p sq last)
    (def pc (pos-piece p sq))
    (def hint (%get st %marked))
    (match
      ((< 0 (%promo-kind-at st sq)) (lit sel))
      ((if (%get st %mark-check) (if (= (piece-kind pc) KING) (if (= (piece-colour pc) (pos-side p)) (in-check? p) #f) #f) #f) (lit check))
      ((= sq (%get st %sel)) (lit sel))
      ((if (%get st %cursor-on) (= sq (%get st %cursor)) #f) (lit cur))
      ((if (< 0 hint) (if (= sq (move-from hint)) #t (= sq (move-to hint))) #f) (lit hint))
      ((= sq (%get st %spotted)) (lit hint))
      ((if (if (%get st %mark-last) (< 0 last) #f) (if (= sq (move-from last)) #t (= sq (move-to last))) #f) (lit last))
      (#t (lit plain)))))

(def %mark-colours (list (pair (lit plain) 0) (pair (lit last) 2) (pair (lit sel) 4) (pair (lit cur) 6) (pair (lit hint) 8)))

; Square SQ of P as (FILL . STYLE): the character it is filled with and
; its style.  In ascii a dark square is dotted, the last move's squares
; dashed, a hint's waved, and the others marked reversed.
(def %square
  (fn (_ st p sq last)
    (def light (= (int% (+ (sq-file sq) (sq-rank sq)) 2) 1))
    (def mark (%mark st p sq last))
    (if (%ascii? st)
      (match ((eq? mark (lit last)) (pair "-" 0))
             ((eq? mark (lit hint)) (pair "~" 0))
             ((eq? mark (lit plain)) (if light (pair " " 0) (pair "." (Style make (list (lit dim)) () ()))))
             (#t (pair (if light " " ".") (Style make (list (lit reverse)) () ()))))
      (pair " " (Style make () ()
                  (if (eq? mark (lit check)) (%colour st 10)
                    (%colour st (+ (rest (Assoc find mark %mark-colours)) (if light 0 1)))))))))

(def %draw-board!
  (fn (_ st screen)
    (def h (Vector ref 0 %layout-v))
    (def w (Vector ref 1 %layout-v))
    (def shown (%shown st))
    (def p (first shown))
    (def last (rest shown))
    (def targets (if (if (< (%get st %sel) 0) #t (if (not (%get st %mark-moves)) #t (not (null? (%get st %promo))))) ()
                   (List map move-to (%moves-from st (%get st %sel)))))
    (%put! st %marked (%hint-shown st))
    (%put! st %spotted (%spot st))
    (List for-each
      (fn (_ i)
        (def r (int/ i 8))
        (def c (int% i 8))
        (def sq (%sq-of st r c))
        (def square (%square st p sq last))
        (def fill (Str8 repeat w (first square)))
        (def sq-style (rest square))
        (def y (+ %top (* r h)))
        (def x (+ %left (* c w)))
        (List for-each (fn (_ k) (Screen put screen (+ y k) x fill sq-style)) (List range 0 h))
        ; the promotion picker's pieces stand over what is there
        (def pc ((fn (_ k) (if (< 0 k) (+ (pos-side p) k) (pos-piece p sq))) (%promo-kind-at st sq)))
        (def cy (+ y (int/ h 2)))
        (def cx (+ x (int/ w 2)))
        ; the mark on a square the piece picked up can go to: I the colour
        (def dot
          (fn (_ col ascii i)
            (Screen put screen cy col (if (%ascii? st) ascii (if (= i 13) "•" "·"))
              (Style make (if (Style has? sq-style (lit reverse)) (list (lit reverse)) ()) (%colour st i) (Style bg sq-style)))))
        (match
          ((< 0 pc) (Screen put screen cy cx (%piece-text st pc) (%piece-style st pc sq-style)))
          ((List includes? sq targets) (dot cx "*" 13))
          (#t ()))
        (when (if (< 0 pc) (List includes? sq targets) #f) (dot (- cx 1) "x" 14)))
      (List range 0 64))
    ; ranks down the left, files along the bottom
    (when (%get st %coords)
      (do (List for-each
            (fn (_ r)
              (Screen put screen (+ %top (* r h) (int/ h 2)) 0
                (io-display-to-str (if (= (%get st %view) 0) (- 8 r) (+ r 1))) (Style make (list (lit dim)) () ())))
            (List range 0 8))
          (List for-each
            (fn (_ c)
              (Screen put screen (+ %top (* 8 h)) (+ %left (* c w) (int/ w 2))
                (List ref (if (= (%get st %view) 0) c (- 7 c)) (list "a" "b" "c" "d" "e" "f" "g" "h"))
                (Style make (list (lit dim)) () ())))
            (List range 0 8))))))

; The hint the board marks: one asked for, else the engine's first
; suggestion for the game's position, else 0.
(def %hint-shown
  (fn (_ st)
    (def first-row
      (fn (_ s) (if (null? s) 0 (if (null? (List ref 2 s)) 0 (List ref 1 (first (List ref 2 s)))))))
    (match ((< 0 (%get st %hint)) (%get st %hint))
           ((not (%suggesting? st)) 0)
           ((< -1 (%get st %review)) 0)
           (#t (first-row (%suggested-for st (pos-fen (game-pos (%get st %game)))))))))

(def %abs (fn (_ n) (if (< n 0) (- 0 n) n)))

; White's share of the bar, in thousandths, for score S (white's view,
; or () for none): an even game half and half, a mate all of it.
(def %share
  (fn (_ s)
    (match ((null? s) 500)
           ((mate-score? s) (if (< 0 s) 1000 0))
           (#t (%max 30 (%min 970 (+ 500 (int/ (* s 1000) (+ 800 (%abs s))))))))))

(def %result-share (fn (_ r) (match ((str=? r "1-0") 1000) ((str=? r "0-1") 0) (#t 500))))

; Who stands better by score S, white's view: under 0.30 even, under
; 1.00 slightly better, under 2.50 better, from there winning.
(def %standing
  (fn (_ s)
    (def side (if (< 0 s) "White" "Black"))
    (match ((mate-score? s) (Str8 append side " mates in " (io-display-to-str (%abs (mate-in s)))))
           ((< (%abs s) 30) "Even")
           ((< (%abs s) 100) (Str8 append side " is slightly better"))
           ((< (%abs s) 250) (Str8 append side " is better"))
           (#t (Str8 append side " is winning")))))

; The material the sides have, in pawns, by a position's COUNTS: who
; leads, by how much.
(def %material-text
  (fn (_ counts)
    (def worth
      (fn (_ colour) (List fold (fn (_ n k) (+ n (* (List ref k %material) (Vector ref (+ colour k) counts)))) 0 (list 1 2 3 4 5))))
    (def lead (- (worth 0) (worth 8)))
    (match ((= lead 0) "material even")
           ((< 0 lead) (Str8 append "material White +" (io-display-to-str lead)))
           (#t (Str8 append "material Black +" (io-display-to-str (- 0 lead)))))))

; What is said of position P, shown: (SHARE SCORE STANDING DETAIL), the
; bar's white share, the score as text, who stands better, and the
; depth and material.  A position with no score yet is shown with the
; last one drawn, said to be scoring; a puzzle being solved is not
; scored, for its score would give it away.  COUNTS are P's %counts.
(def %assessment
  (fn (_ st p counts)
    (def over (if (< (%get st %review) 0) (%result st) ()))
    (def open (%puzzle-open? st))
    (def found (if open () (%score-find st (pos-fen p))))
    (unless (null? found) (%put! st %eval found))
    (def e (match (open ()) ((null? found) (%get st %eval)) (#t found)))
    (def material (%material-text counts))
    (match
      ((not (null? over))
        (list (%result-share (first over)) (first over) (%over-text over) material))
      (open (list 500 "" "not shown in a puzzle" material))
      ((null? e) (list 500 "" "not scored yet" material))
      (#t (list (%share (List ref 1 e)) (%score-text (List ref 1 e)) (%standing (List ref 1 e))
            (Str8 append (if (null? found) "scoring" (Str8 append "depth " (io-display-to-str (List ref 2 e)))) " · " material))))))

; A cell of a bar at ROW and COL, white's or black's.
(def %bar-cell!
  (fn (_ st screen row col white)
    (Screen put screen row col
      (if (if (%ascii? st) (not white) #f) ":" " ")
      (Style make (if (if (%ascii? st) white #f) (list (lit reverse)) ()) () (%colour st (if white 15 16))))))

; The bar beside the board: white's SHARE from the bottom, as the board
; is seen.
(def %draw-bar!
  (fn (_ st screen share)
    (def h (* 8 (Vector ref 0 %layout-v)))
    (def x (+ %left (* 8 (Vector ref 1 %layout-v)) 1))
    (def white-cells (int/ (+ (* share h) 500) 1000))
    (List for-each
      (fn (_ k)
        ; K counts from the bottom
        (%bar-cell! st screen (- (+ %top h) 1 k) x
          (if (= (%get st %view) 0) (< k white-cells) (< (- h 1 k) white-cells))))
      (List range 0 h))))

; --- the panel ---------------------------------------------------------------------

(def %material (list 0 1 3 3 5 9 0))

; How many of each piece P has, by its code, in one walk of the squares.
(def %counts
  (fn (_ p)
    (def counts (Vector make 16 0))
    (List for-each
      (fn (_ i) ((fn (_ pc) (Vector set! pc (+ 1 (Vector ref pc counts)) counts))
                 (pos-piece p (+ (* (int/ i 8) 16) (int% i 8)))))
      (List range 0 64))
    counts))

; What SIDE has taken from the other since the game's start, by the
; position's COUNTS: the figures, and its material lead in pawns.
(def %taken
  (fn (_ st counts side start)
    (def gone (%gone counts side start))
    (Str8 append (Str8 join "" (List map (fn (_ k) (%piece-text st (+ (- 8 side) k))) (first gone)))
      (if (< 0 (rest gone)) (Str8 append " +" (io-display-to-str (rest gone))) ""))))

; What SIDE has taken since the game's start, COUNTS the position's
; %counts and START those at the start: (KINDS . LEAD), the kinds queen
; first, and its material lead in pawns.
(def %gone
  (fn (_ counts side start)
    (def count (fn (_ colour kind) (Vector ref (+ colour kind) counts)))
    (def other (- 8 side))
    (def worth
      (fn (_ colour) (List fold (fn (_ n k) (+ n (* (List ref k %material) (count colour k)))) 0 (list 1 2 3 4 5))))
    (pair (List flat-map (fn (_ k) (List repeat (%max 0 (- (Vector ref (+ other k) start) (count other k))) k)) (list 5 4 3 2 1))
      (- (worth side) (worth other)))))

; SIDE's strip at ROW: its disc, who plays it, what it has taken, and on
; a clock its time at NOW, ending where the board does: reversed while
; it runs, red under ten seconds.
(def %strip!
  (fn (_ st screen row side p counts over start now)
    (def g (%get st %game))
    (def to-move (if (= (pos-side p) side) (null? over) #f))
    (def who
      (if (if (eq? (%get st %human) (lit both)) #t
            (if (eq? (%get st %human) (lit white)) (= side 0) (= side 8)))
        "You" (player-name (%get st %engine))))
    (def x (Screen put screen row %left
             (match ((%ascii? st) (if (= side 0) " W " " B ")) ((= side 0) " ○ ") (#t " ● "))
             (Style make (if to-move (list (lit bold) (lit reverse)) ()) () ())))
    (def x2 (Screen put screen row (+ x 1) (Str8 append who " (" (%side-name side) ")")
              (Style make (if to-move (list (lit bold)) ()) () ())))
    (def x3 (Screen put screen row (+ x2 2) (%taken st counts side start) (Style make () 244 ())))
    (def c (%clock-shown st side now))
    (unless (null? c)
      ((fn (_ text)
         (Screen put screen row (%max (+ x3 1) (- (+ %left (* 8 (Vector ref 1 %layout-v))) (Str8 length text))) text
           (Style make (pair (lit bold) (if (List ref 1 c) (list (lit reverse)) ())) (if (if (List ref 2 c) (not (%ascii? st)) #f) 196 ()) ())))
       (Str8 append " " (first c) " ")))))

(def %panel-x (fn (_ st) (+ %left (* 8 (Vector ref 1 %layout-v)) 4)))

(def %heading!
  (fn (_ screen row x text more)
    (def e (Screen put screen row x text (Style make (list (lit bold) (lit underline)) () ())))
    (Screen put screen row (+ e 2) more (Style make (list (lit dim)) () ()))))

; Whether cache C was made for a game from the start FEN of game G.  The
; FEN is the key: eq? does not tell one game's Vector from another's.
(def %cached-for? (fn (_ c g) (if (null? c) #f (str=? (first c) (game-start g)))))

; The game's start, (POSITION . its %counts): FEN is parsed once a game.
(def %start
  (fn (_ st)
    (def g (%get st %game))
    (unless (%cached-for? (%get st %start-cache) g)
      ((fn (_ p) (%put! st %start-cache (pair (game-start g) (pair p (%counts p))))) (pos-from-fen (game-start g))))
    (rest (%get st %start-cache))))

; A copy of the game's start position, and the counts of its pieces.
(def %start-pos (fn (_ st) (pos-copy (first (%start st)))))
(def %start-counts (fn (_ st) (rest (%start st))))

; How many leading moves A and B share.
(def %shared
  (fn (self a b n)
    (match ((null? a) n)
           ((null? b) n)
           ((= (first a) (first b)) (self (rest a) (rest b) (+ n 1)))
           (#t n))))

; The SAN of each of the game's moves.  Naming a move asks for the legal
; moves, so the names drawn last are kept, and only those of moves made
; since are found.
(def %sans
  (fn (_ st)
    (def g (%get st %game))
    (def ms (game-moves g))
    (def c (%get st %san-cache))
    (def n (if (%cached-for? c g) (%shared (List ref 1 c) ms 0) 0))
    (if (if (%cached-for? c g) (if (= n (List length ms)) (= n (List length (List ref 1 c))) #f) #f)
      (List ref 2 c)
      (do (def p (%start-pos st))
          (List for-each (fn (_ m) (make! p m)) (List take n ms))
          (def sans (List append (if (= n 0) () (List take n (List ref 2 c))) (moves-san p (List drop n ms))))
          (%put! st %san-cache (list (game-start g) ms sans))
          sans))))

; The moves as rows (number white black), each move a pair of its SAN
; and its ply: "..." stands for white's move when the game began with
; black to move.
(def %move-rows
  (fn (_ st)
    (def p (%start-pos st))
    (def sans (%sans st))
    (def numbered (List zip sans (List range 1 (+ 1 (List length sans)))))
    (def padded (if (= (pos-side p) 8) (pair (pair "..." 0) numbered) numbered))
    (def go
      (fn (self ms n acc)
        (if (null? ms) (List reverse acc)
          (self (if (null? (rest ms)) () (rest (rest ms))) (+ n 1)
            (pair (list n (first ms) (if (null? (rest ms)) (pair "" 0) (first (rest ms)))) acc)))))
    (go padded (pos-full p) ())))

(def %panel-title
  (fn (_ st)
    (match
      ((not (null? (%get st %puzzle)))
        (Str8 append "Puzzle " (io-display-to-str (%pz st 4)) " · " (%count-text st)
          ((fn (_ r) (if (< 0 r) (Str8 append " · rated " (io-display-to-str r)) "")) (puzzle-rating (%pz st 1)))))
      ((%get st %analyse) (Str8 append "Analysing with " (player-name (%get st %engine))))
      (#t (Str8 append "Playing " (player-name (%get st %engine))
            " · " (tui-pace st)
            (if (%get st %coach) " · coached" "") (if (%get st %suggest) " · suggesting" ""))))))

; The score at row Y: the heading with who stands better, the score and
; a bar of white's share across, then the depth and material.  A is the
; position's %assessment.
(def %draw-score!
  (fn (_ st screen x y a)
    (%heading! screen y x "Score" (List ref 2 a))
    (Screen put screen (+ y 1) x (List ref 1 a) (Style make (list (lit bold)) () ()))
    (def w (%max 8 (%min 24 (- (Screen cols screen) x 8))))
    (def white-cells (int/ (+ (* (first a) w) 500) 1000))
    (List for-each (fn (_ k) (%bar-cell! st screen (+ y 1) (+ x 7 k) (< k white-cells))) (List range 0 w))
    (Screen put screen (+ y 2) x (%plain st (List ref 3 a)) (Style make (list (lit dim)) () ()))))

; The engine's suggestions from row Y: a row each, the move, its score
; (white's view) and the line it expects.  The row after them.
(def %draw-suggested!
  (fn (_ st screen x y)
    (def s (%suggested-for st (pos-fen (game-pos (%get st %game)))))
    (def rows (if (null? s) () (List ref 2 s)))
    (%heading! screen y x "Suggested"
      (match ((not (null? (%cannot-move st))) "on your move")
             ((if (null? s) #t (not (List ref 1 s))) "looking")
             (#t "")))
    (List for-each
      (fn (_ i)
        (def row (List ref i rows))
        (def sans (List ref 2 row))
        (Screen put screen (+ y 1 i) x
          (Str8 append (io-display-to-str (+ i 1)) ". " (Str8 pad-right 7 #\space (if (null? sans) "" (first sans)))
            (Str8 pad-left 6 #\space (%score-text (first row))) "  " (Str8 join " " (if (null? sans) () (rest sans))))
          (Style make (if (= i 0) (list (lit bold)) ()) () ())))
      (List range 0 (List length rows)))
    (+ y 2 %suggestions-wanted)))

; The coach's card from row Y: its heading, the verdict beside it, and
; its lines.  The row after them.
(def %coach-lines 7)

(def %draw-coach!
  (fn (_ st screen x y card)
    (%heading! screen y x "Coach" (first card))
    (List for-each
      (fn (_ i) (Screen put screen (+ y 1 i) x (List ref i (List ref 1 card)) (Style make () () ())))
      (List range 0 (%min %coach-lines (List length (List ref 1 card)))))
    (+ y 2 %coach-lines)))

(def %draw-panel!
  (fn (_ st screen a)
    (def x (%panel-x st))
    (def rows (Screen rows screen))
    (def bottom (- rows 3))
    (Screen put screen 0 x (%plain st (%panel-title st)) (Style make (list (lit bold)) () ()))
    (%draw-score! st screen x 2 a)
    (def t0 (if (%suggesting? st) (%draw-suggested! st screen x 6) 6))
    (def card (%coach-card st))
    (def t (if (null? card) t0 (%draw-coach! st screen x t0 card)))
    (def think-rows (if (%get st %show-think) (%min 6 (%max 2 (int/ (- bottom t) 3))) 0))
    (when (%get st %show-think)
      (%heading! screen t x "Thinking" (%plain st (%get st %stats)))
      (List for-each
        (fn (_ i) (Screen put screen (+ t 1 i) x (List ref i (%get st %thinking))
                    (Style make (if (= i 0) () (list (lit dim))) () ())))
        (List range 0 (%min think-rows (List length (%get st %thinking))))))
    (def mv-top (if (%get st %show-think) (+ t 2 think-rows) t))
    (%heading! screen mv-top x "Moves" "")
    (def lines (%move-rows st))
    (def room (%max 1 (- bottom mv-top)))
    (def shown (if (< room (List length lines)) (List drop (- (List length lines) room) lines) lines))
    (def ply-shown (if (< (%get st %review) 0) (List length (game-moves (%get st %game))) (%get st %review)))
    (List for-each
      (fn (_ i)
        (def l (List ref i shown))
        (def y (+ mv-top 1 i))
        (Screen put screen y x (Str8 pad-left 4 #\space (Str8 append (io-display-to-str (first l)) ".")) (Style make (list (lit dim)) () ()))
        (Screen put screen y (+ x 5) (first (List ref 1 l)) (%move-style (List ref 1 l) ply-shown))
        (Screen put screen y (+ x 14) (first (List ref 2 l)) (%move-style (List ref 2 l) ply-shown)))
      (List range 0 (List length shown)))))

; A move of the rows, (SAN . ply), marked when it is the ply shown.
(def %move-style
  (fn (_ m ply-shown)
    (Style make (if (if (< 0 (rest m)) (= (rest m) ply-shown) #f) (list (lit reverse)) ()) () ())))

; --- help --------------------------------------------------------------------------
;
; The help box shows a page at a time, (TITLE LINES), paged with < and >.
; The keys page is each front end's own: a window's leaves out q and the
; : commands, which its menu reaches.

(def %keys-both
  (list "u      take back           n         new game"
        "v      turn the board      w         play the other side"
        "i      hint                m         the engine moves now"
        "l      analyse             t         show or hide thinking"
        "z      puzzles             j         the coach, on or off"
        "s      suggested moves     ,         settings"
        "[ ]    back, forward       Home End  first, last"
        "p      letters or figures  Esc       the menu"))

(def %keys-terminal
  (List append %keys-both
    (list "q      quit"
          ""
          ":fen FEN   :time S   :depth N   :engine CMD"
          ":save FILE   :white   :black   :both   :new   :clock M+S"
          ":puzzle [THEME]   :puzzles FILE [THEME] [LOW-HIGH]"
          ":coach   :suggest   :board [wood|marble|slate|green|blue|grey|ascii]"
          ""
          "? with a box open says what the box is for.")))

(def %keys-window
  (List append %keys-both
    (list ""
          "The buttons do as their keys do; a button's tip, held"
          "under the pointer, names its key.  ? or F1 with a box"
          "open says what the box is for.")))

(def %help-pages
  (list (list "Moving"
          (list "Type a move and press Enter: e4, Nf3, O-O, e7e8q."
                "Or click a piece, then its square; in a window, drag it."
                "Promote: b7b8q, or b8=Q in SAN; r b n for the others;"
                "clicked, pick one of the four shown down the file."
                ""
                "u takes a move back and n starts a new game; w plays"
                "the other side, v turns the board."
                "[ and ] step back and forward through the game, Home"
                "and End to its ends; a move clicked in the list is"
                "looked back at.  Your move there plays on from it."))
        (list "The panel"
          (list "Beside the board, from the top:"
                "the game: who is to move, and what was just said;"
                "SCORE: who stands better, in pawns, + for White, and"
                "the bar beside the board, White's share of the game;"
                "SUGGESTED (s): the engine's best moves for you;"
                "COACH (j): what your last move did, and any threat;"
                "ENGINE (t): what the engine is thinking, its lines;"
                "MOVES: the game's moves, each one to look back at."))
        (list "The coach"
          (list "With the coach on (j), each move of yours is judged"
                "against the engine's best: a slip, a mistake or a"
                "blunder is named, with the move that was better."
                "It warns of a threat: a fork, a pin, a skewer, a mate."
                "A term is explained the first time it comes up."
                "While the game is in the book it names the opening,"
                "and says a word on its family."
                ""
                "i is a hint: the idea first, then the piece, then the"
                "move, each time i is pressed again."))
        (list "Puzzles"
          (list "z chooses puzzles: a theme's key starts them; < and >"
                "choose the rating, o the order, u the solved ones."
                "Play the moves that win; the other side answers."
                "i is a hint, m shows the move, z goes on to the next"
                "puzzle and n leaves them."
                ""
                "The menu's Puzzles box has lichess's puzzle of the"
                "day, puzzles on a theme by name, and puzzles from a"
                "lichess puzzle file of your own."))
        (list "Keys" ())))

; Page I's lines, for FRONT, terminal or window.
(def %page-lines
  (fn (_ i front)
    (if (= i 4) (if (eq? front (lit window)) %keys-window %keys-terminal) (List ref 1 (List ref i %help-pages)))))

; The help box's items for FRONT: the page, a title over it, a foot that
; says which page and pills that turn it.
(def %help-items
  (fn (_ st front)
    (def i (%get st %page))
    (def at (Str8 append "page " (io-display-to-str (+ i 1)) " of " (io-display-to-str (List length %help-pages))))
    (List append
      (list (%line-item (Str8 append "Help: " (first (List ref i %help-pages)))) (%line-item ""))
      (List map (fn (_ l) (%line-item l)) (%page-lines i front))
      (list (%line-item "")
            (%pills-item (Str8 append "< >    " at " · Esc: back") (Str8 append (%capital at) " · Esc: back")
              (list (list "<" "<" #f) (list ">" ">" #f)))))))

; KEY pressed with the help shown: < and > turn the page, the arrows as
; they do, and any other key goes back.
(def %help-key!
  (fn (_ st key)
    (match ((if (%is? key "<") #t (eq? key (lit left))) (%put! st %page (%max 0 (- (%get st %page) 1))))
           ((if (%is? key ">") #t (eq? key (lit right))) (%put! st %page (%min (- (List length %help-pages) 1) (+ (%get st %page) 1))))
           (#t (%back! st)))))

; What each box is for, said by ? over it: (BOX LINES).
(def %abouts
  (list (list (lit menu)
          (list "The menu reaches every command, a box for each part:"
                "the game, the board, the engine, the coach, puzzles,"
                "sound and help.  Press an entry's key, or click it."))
        (list (lit game)
          (list "The game: a new one, a move taken back, the side you"
                "play, its clock, the board turned, analysis, and the"
                "engine's move now.  A position is set up, or the game"
                "saved, by typing on the line at the foot."))
        (list (lit board)
          (list "The board's look: its colours, its ranks and files"
                "named, the marks on the last move, a king in check and"
                "where a piece can go, how fast a move slides, and the"
                "pieces as figures or letters.  Each is kept."))
        (list (lit engine)
          (list "The engine: how long it thinks, whether its thinking"
                "is shown, how deep it may look, and which engine plays:"
                "x-chess's own, or a UCI engine you name."))
        (list (lit coach)
          (list "The coach judges your moves and warns of threats;"
                "suggestions are the engine's best moves for you; a"
                "hint is the idea, then the piece, then the move."))
        (list (lit puzzles)
          (list "Puzzles to solve: chosen by theme and rating, lichess's"
                "puzzle of the day, a theme by name, or a lichess"
                "puzzle file of your own."))
        (list (lit sound)
          (list "Sound in a window: the moves' sounds, off, soft or"
                "full; music; and the music's volume.  Each is kept."))
        (list (lit helps)
          (list "Help on moving, the panel, the coach, puzzles and"
                "the keys, a page each."))
        (list (lit help)
          (list "The help, a page at a time: < and > turn the pages."))
        (list (lit settings)
          (list "The settings: the side you play, the clock, the"
                "engine's time, the board, sound, the coach, the"
                "engine's thinking, suggestions and analysis.  Each"
                "is kept for the next time."))
        (list (lit choose)
          (list "Choose puzzles: a theme's key starts them, x-chess's"
                "own or lichess's puzzle of the day.  < and > choose"
                "the rating, o the order they come in, u whether those"
                "solved come again."))))

; The about box's items: what the box under it is for.
(def %about-items
  (fn (_ st)
    (def under (if (null? (rest (%get st %boxes))) () (first (rest (%get st %boxes)))))
    (def about (List find (fn (_ a) (eq? (first a) under)) %abouts))
    (List append
      (list (%line-item "What this box is for") (%line-item ""))
      (List map (fn (_ l) (%line-item l)) (if (null? about) () (List ref 1 about)))
      (list (%line-item "") (%line-item "Any key: back")))))

; --- messages -----------------------------------------------------------------------
;
; A message names a key as {KEY}: a terminal says the key, a window the
; button that does the same, or the key when no button does.

(def %terminal-words (list (pair "menu" "Esc")))

(def %window-words
  (fn (_ st)
    (list (pair "i" "Hint") (pair "s" "Suggest") (pair "z" "Puzzles") (pair "n" "New") (pair "u" "Take back")
          (pair "?" "Help") (pair "menu" "Menu")
          (pair "m" (match ((not (null? (%get st %puzzle))) "Show move") ((tui-engine-to-move? st) "Move now") (#t "Play for me"))))))

; TEXT with each {KEY} said as WORDS has it, (KEY . WORD), else as KEY.
(def %worded
  (fn (self text words)
    (def i (Str8 index-of "{" text))
    (def j (if (null? i) () (Str8 index-of "}" text)))
    (if (if (null? j) #t (< j i)) text
      ((fn (_ key)
         ((fn (_ w)
            (Str8 append (Str8 slice 0 i text) (if (null? w) key (rest w))
              (self (Str8 slice (+ j 1) (Str8 length text) text) words)))
          (List find (fn (_ w) (str=? (first w) key)) words)))
       (Str8 slice (+ i 1) j text)))))

(def %draw-help! (fn (_ st screen) (%draw-box! st screen 62 (List map first (%box-items st)))))

; LINES in a box W wide in the middle of the screen.
(def %draw-box!
  (fn (_ st screen w lines)
    (def h (+ 2 (List length lines)))
    (def y (%max 0 (int/ (- (Screen rows screen) h) 2)))
    (def x (%max 0 (int/ (- (Screen cols screen) w) 2)))
    (def style (if (%ascii? st) (Style make (list (lit reverse)) () ()) (Style make () 16 230)))
    (List for-each (fn (_ k) (Screen fill screen (+ y k) x w style)) (List range 0 h))
    (List for-each (fn (_ i) (Screen put screen (+ y 1 i) (+ x 3) (%plain st (List ref i lines)) style))
      (List range 0 (List length lines)))))

(def %keys-line
  "type or click a move · u back · v turn · i hint · m move now · l analyse · z puzzles · ? help · q quit")

(def %puzzle-keys-line
  "type or click a move · i hint · m show the move · z next puzzle · n leave · ? help · q quit")

; Draw ST on SCREEN, every cell.
(def tui-draw!
  (fn (_ st screen)
    (def rows (Screen rows screen))
    (def cols (Screen cols screen))
    (Screen clear screen)
    (if (if (< rows 14) #t (< cols 52))
      (Screen put screen 0 0 "Too small: x-chess needs 52 by 14." (Style make () () ()))
      (do
        (def lay (%layout rows cols))
        (Vector set! 0 (first lay) %layout-v)
        (Vector set! 1 (List ref 1 lay) %layout-v)
        (def h (first lay))
        (def p (first (%shown st)))
        (def counts (%counts p))
        (def a (%assessment st p counts))
        (%draw-board! st screen)
        (%draw-bar! st screen (first a))
        (def over (%result st))
        (def start (%start-counts st))
        (def now (if (%timed? st) (%now-ms st) 0))
        (%strip! st screen (+ %top (* 8 h) 1) (%get st %view) p counts over start now)
        (%strip! st screen 0 (- 8 (%get st %view)) p counts over start now)
        (%draw-panel! st screen a)
        (Screen put screen (- rows 2) 0 (%worded (%get st %msg) %terminal-words) (Style make (list (lit bold)) () ()))
        (Screen put screen (- rows 1) 0
          (%plain st
            (match ((not (null? (%get st %command))) (Str8 append ":" (%get st %command) "▏"))
                   ((not (str=? (%get st %input) "")) (Str8 append "Move: " (%get st %input) "▏   Enter plays it, Esc clears"))
                   ((null? (%get st %puzzle)) %keys-line)
                   (#t %puzzle-keys-line)))
          (Style make (if (if (null? (%get st %command)) (str=? (%get st %input) "") #f) (list (lit dim)) ()) () ()))
        (match ((eq? (%box st) (lit help)) (%draw-help! st screen))
               ((eq? (%box st) (lit choose)) (%draw-choice! st screen))
               ((%boxed? st) (%draw-box! st screen 58 (List map first (%box-items st))))
               (#t ()))))))

; How many of the library's puzzles have each theme in each band, read
; the first time the choice is shown: see puzzle-counts.
(def %library-counts
  (fn (_ st)
    (when (null? (%get st %counts-read))
      (%put! st %counts-read ((fn (_ lib) (pair (if (null? lib) () (puzzle-counts lib)) ())) (puzzle-library))))
    (first (%get st %counts-read))))

; The choice of puzzles z shows, in the band chosen: how many there are
; of each, and how many of each you have solved of those you finished.
(def %draw-choice! (fn (_ st screen) (%draw-box! st screen 58 (List map first (%choice-items st)))))

(def %choice-items
  (fn (_ st)
    (def b (List ref (%get st %band) %bands))
    (def counts (%library-counts st))
    (def count
      (fn (_ c)
        ((fn (_ n) (Str8 pad-left 4 #\space (if (null? n) "" (io-display-to-str n))))
         (puzzle-count counts (List ref 1 c) (List ref 1 b) (List ref 2 b)))))
    (def score
      (fn (_ c)
        ((fn (_ s) (if (= 0 (rest s)) "" (Str8 append (io-display-to-str (first s)) " of " (io-display-to-str (rest s)) " solved")))
         (record-score (%record-of st) (List ref 1 c) (List ref 1 b) (List ref 2 b)))))
    ((fn (_ title)
       (List append (list (%pills-item title title (list (list "<" "<" #f) (list ">" ">" #f))) (%line-item ""))
         (List map (fn (_ c) (%key-item (Str8 append (first c) "   " (Str8 pad-right 20 #\space (List ref 2 c)) (count c) "   " (score c)) (first c)))
           %choices)
         (list (%key-item "x   x-chess's own, unrated" "x") (%key-item "l   lichess's puzzle of the day" "l") (%line-item "")
               (%key-item (Str8 append "o   " (rest (Assoc find (%get st %order) %orders))) "o")
               (%key-item (if (%get st %skip) "u   those solved passed over" "u   those solved set again") "u")
               (%line-item "") (%line-item "< >  another rating · any other key: back to the game"))))
     (Str8 append "Puzzles, " (first b)))))

; --- the view a window draws -------------------------------------------------------
;
; What a front end other than the terminal draws, read from the state
; once a frame: an alist, each key a symbol.
;
;   pos last      the position shown and the move that led to it, or 0
;   view          the side at the bottom: 0 white, 8 black
;   sel targets   the square picked up (or -1) and where it can go
;   hint check    the move marked as a hint (or 0); the king in check (or -1)
;   spot          the square a hint names (or -1)
;   arrows        (FROM TO KIND)s, KIND hint, better, answer or threat
;   coach         the coach's card, (HEADING LINES), or () with it off
;   promo         the promotion picker's (SQUARE . KIND)s, or ()
;   share score standing detail   as the bar and the score panel say them
;   title msg input command keys  the panel's title, the message, a move or
;                 a : command being typed (or ()), the line of keys
;   strips        (TOP BOTTOM), each (WHO SIDE TO-MOVE? KINDS LEAD)
;   clocks        (TOP BOTTOM), each (TEXT RUNNING? LOW?), or () off a clock
;   rows ply      the move rows, as %move-rows, and the ply shown
;   stats thinking   the search's figures and its lines, or () when hidden
;   suggesting suggest-status suggested   whether suggestions are on, what
;                 the heading says, and rows (MOVE SCORE LINE)
;   over result   the result said and the result, "1-0" "0-1" or
;                 "1/2-1/2", or () for each
;   solved        a puzzle finished, (TITLE FACTS), or ()
;   msg msg-window   the message, worded for a terminal and for a window:
;                 the keys it names said as each takes them
;   help          the help box's items as a window shows them, or () when
;                 the help is not shown: its keys page is its own
;   choice        the items of the box shown, as %settings-items, or ()
;   puzzle review whether a puzzle is set; the ply looked back at, or -1
(def tui-view
  (fn (_ st)
    (def g (%get st %game))
    (def shown (%shown st))
    (def p (first shown))
    (def sel (%get st %sel))
    (def promo (not (null? (%get st %promo))))
    (def over (if (< (%get st %review) 0) (%result st) ()))
    (def start (%start-counts st))
    (def counts (%counts p))
    (def a (%assessment st p counts))
    (%put! st %marked (%hint-shown st))
    (%put! st %spotted (%spot st))
    (def king
      (fn (_) ((fn (_ k) (if (null? k) -1 k))
               (List find (fn (_ sq) (= (pos-piece p sq) (+ (pos-side p) KING)))
                 (List map (fn (_ i) (+ (* (int/ i 8) 16) (int% i 8))) (List range 0 64))))))
    (def who
      (fn (_ side)
        (if (if (eq? (%get st %human) (lit both)) #t (if (eq? (%get st %human) (lit white)) (= side 0) (= side 8)))
          "You" (player-name (%get st %engine)))))
    (def strip
      (fn (_ side)
        ((fn (_ gone) (list (who side) side (if (= (pos-side p) side) (null? (%result st)) #f) (first gone) (rest gone)))
         (%gone counts side start))))
    (def s (%suggested-for st (pos-fen (game-pos g))))
    (list (pair (lit pos) p)
          (pair (lit last) (rest shown))
          (pair (lit view) (%get st %view))
          (pair (lit sel) sel)
          (pair (lit targets) (if (if (< sel 0) #t promo) () (List map move-to (%moves-from st sel))))
          (pair (lit hint) (%get st %marked))
          (pair (lit spot) (%get st %spotted))
          (pair (lit arrows)
            (List append (if (< 0 (%get st %marked)) (list (list (move-from (%get st %marked)) (move-to (%get st %marked)) (lit hint))) ())
              (%coach-arrows st p)))
          (pair (lit coach) (%coach-card st))
          (pair (lit check) (if (if (%get st %mark-check) (in-check? p) #f) (king) -1))
          (pair (lit mark-last) (%get st %mark-last))
          (pair (lit mark-moves) (%get st %mark-moves))
          (pair (lit coords) (%get st %coords))
          (pair (lit letters) (%get st %letters))
          (pair (lit promo) (if promo (%promo-choices st) ()))
          (pair (lit share) (first a))
          (pair (lit score) (List ref 1 a))
          (pair (lit standing) (List ref 2 a))
          (pair (lit detail) (List ref 3 a))
          (pair (lit title) (%panel-title st))
          (pair (lit msg) (%worded (%get st %msg) %terminal-words))
          (pair (lit msg-window) (%worded (%get st %msg) (%window-words st)))
          (pair (lit input) (%get st %input))
          (pair (lit command) (%get st %command))
          (pair (lit keys) (if (null? (%get st %puzzle)) %keys-line %puzzle-keys-line))
          (pair (lit strips) (list (strip (- 8 (%get st %view))) (strip (%get st %view))))
          (pair (lit clocks) ((fn (_ now) (list (%clock-shown st (- 8 (%get st %view)) now) (%clock-shown st (%get st %view) now))) (if (%timed? st) (%now-ms st) 0)))
          (pair (lit rows) (%move-rows st))
          (pair (lit ply) (if (< (%get st %review) 0) (List length (game-moves g)) (%get st %review)))
          (pair (lit stats) (%get st %stats))
          (pair (lit thinking) (if (%get st %show-think) (%get st %thinking) ()))
          (pair (lit suggesting) (%suggesting? st))
          (pair (lit suggest-status)
            (match ((not (null? (%cannot-move st))) "on your move")
                   ((if (null? s) #t (not (List ref 1 s))) "looking")
                   (#t "")))
          (pair (lit suggested)
            (List map (fn (_ row) ((fn (_ sans) (list (if (null? sans) "" (first sans)) (%score-text (first row))
                                                       (Str8 join " " (if (null? sans) () (rest sans)))))
                                   (List ref 2 row)))
              (if (null? s) () (List ref 2 s))))
          (pair (lit over) (if (null? over) () (%over-text over)))
          (pair (lit result) (if (null? over) () (first over)))
          (pair (lit solved) (if (null? (%get st %puzzle)) () (%pz st 7)))
          (pair (lit help) (if (eq? (%box st) (lit help)) (%help-items st (lit window)) ()))
          (pair (lit choice) (%box-items st))
          (pair (lit puzzle) (not (null? (%get st %puzzle))))
          (pair (lit board) (first (%get st %theme)))
          ; what m does now: shows a puzzle's move, plays your move for
          ; you, or has the engine stop thinking and move
          (pair (lit m-does) (match ((not (null? (%get st %puzzle))) (lit show)) ((tui-engine-to-move? st) (lit stop)) (#t (lit play))))
          (pair (lit review) (%get st %review)))))

(provide chess/tui tui-make tui-game tui-quit? tui-engine tui-depth tui-ms tui-slide-ms tui-analysing? tui-message!
  tui-engine-to-move? tui-report! tui-thinking-clear! tui-engine-played! tui-hint! tui-key! tui-loop-key?
  tui-draw! tui-puzzles! tui-puzzle-lines! tui-work! tui-theme tui-theme-names tui-scored! tui-unscored tui-suggest-wanted
  tui-suggestion! tui-suggested! tui-coach-wanted tui-coach-found! tui-view tui-sel tui-cues-take! tui-sound tui-music tui-music-volume tui-volume?
  tui-tick! tui-fell? tui-think-ms tui-think-times tui-pace)
