; # x-chess -- a chess engine on x-lang
;
; ## chess/gui.x -- the board drawn as a picture, for a window
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Draws what tui-view says on an RGBA canvas (gfx/canvas): the board with
; the bar beside it and a strip for each side, and the panel of cards
; (the game, the score, the suggestions, the engine's thinking, the
; moves) over a row of buttons, on the board's right in a wide picture
; and under it in a tall one (see %lay).  A box over it all, the keys or what the view offers (the
; puzzles, the settings), has rows and pills to click.  It also says what
; a point of the picture is: a square, a key a click presses (a button,
; a move in the list, a box's row), or nothing.  The window
; (chess/window) owns the loop.
;
; The pieces are this file's own outlines, drawn once a size: a profile
; a piece is symmetric about, mirrored, or the knight's whole outline,
; each with circles and bars added, then lines and dots of detail.  A
; piece is flat, as a printed diagram's: its outline stroked, its body
; filled over the stroke's inner half, and its detail.
;
; Text is Roboto, set by gfx/face from its outlines: a string set once
; as a mask and kept, then stamped in its colour wherever it is wanted.
;
; Lengths in the piece outlines are hundredths of a square, x from the
; middle and y from the top; points handed to gfx/shape are in 256ths
; of a pixel.

(module chess/gui)

(import gfx/canvas)
(import gfx/shape)
(import gfx/face)
(import gfx/svg)
(import x/sys/gc)
(import x/core/doors io-display-to-str char->int str-byte-ref str-byte-len int/ int%)
(import chess/board PAWN KNIGHT BISHOP ROOK QUEEN KING pos-piece pos-side piece-kind piece-colour sq-make sq-file sq-rank
  move-from move-to pos-hash-lo pos-hash-hi)

; --- the layout ---------------------------------------------------------------------

(def %width 1180)
(def %height 760)
(def %sq 80)            ; a square's side
(def %bx 56)            ; the board's left and top
(def %by 60)
(def %bar-x 22)         ; the bar beside it
(def %bar-w 18)
(def %px 724)           ; the panel's left and width
(def %wide-pw 436)
(def %button-h 30)
(def %button-gap 8)
(def %buttons-y 680)
(def %score-x 904)      ; the score card's bar: its left and top; it ends
(def %score-y 144)      ; 16 short of the card's right (see %score-w)

; The picture is wide, the panel beside the board, or tall, for a window
; taller than it is wide: the board and its strips as they stand, and the
; panel under them as wide as the bar and the board span, the picture's
; sides the bar's distance from them.  The panel is laid out in its wide
; place and moved by its offset, to draw it and to point at it.  A gui's
; layout, its slot 28: (WIDTH HEIGHT OFFSET PANEL-WIDTH BUTTON-WIDTH).
(def %lay
  (fn (_ tall)
    (def pw (if tall (- (+ %bx (* 8 %sq)) %bar-x) %wide-pw))
    (list (if tall (+ %bx (* 8 %sq) %bar-x) %width)
          (if tall (* 2 %height) %height)
          (if tall (pair (- %bar-x %px) %height) (pair 0 0))
          pw
          (int/ (- pw (* 3 %button-gap)) 4))))

(def %w (fn (_ g) (first (Vector ref 28 g))))
(def %h (fn (_ g) (List ref 1 (Vector ref 28 g))))
(def %pw (fn (_ g) (List ref 3 (Vector ref 28 g))))
(def %button-w (fn (_ g) (List ref 4 (Vector ref 28 g))))
(def %score-w (fn (_ g) (- (+ %px (%pw g)) %score-x 16)))

; A point X Y of the picture as the panel lays it out.
(def %panel-x (fn (_ g x) (- x (first (List ref 2 (Vector ref 28 g))))))
(def %panel-y (fn (_ g y) (- y (rest (List ref 2 (Vector ref 28 g))))))

; Whether the point X Y is the panel's: right of the board when wide,
; under it when tall.
(def %in-panel?
  (fn (_ g x y) (if (< (%panel-x g x) %px) #f (< -1 (%panel-y g y)))))

; What DRAW! draws, in the panel's place: G's slot 29 is the offset the
; drawing is moved by, the panel's while it draws and none after.
(def %unmoved (pair 0 0))
(def %in-panel!
  (fn (_ g draw!)
    (Vector set! 29 (List ref 2 (Vector ref 28 g)) g)
    ((fn (_ r) (Vector set! 29 %unmoved g) r) (draw!))))

(def %buttons
  (list (list "New" "n") (list "Take back" "u") (list "Menu" (lit menu)) (list "Hint" "i")
        (list "Move now" "m") (list "Suggest" "s") (list "Puzzles" "z") (list "Help" "?")))

; --- colours ------------------------------------------------------------------------

; One palette for the ground, the cards and the buttons, whatever the
; board's look: a card and a button are a hairline edge about a fill.

(def %bg (list 20 22 26))
(def %edge (list 56 61 72))
(def %button (list 42 46 56))
(def %button-hot (list 60 66 80))
(def %button-on (list 58 86 136))
(def %card (list 34 38 46))
(def %ink (list 234 234 228))
(def %dim (list 152 158 168))
(def %faint (list 104 110 120))
(def %blue (list 122 170 255))
(def %amber (list 242 196 108))
(def %green (list 120 198 132))
(def %light-sq (list 234 226 206))
(def %dark-sq (list 122 149 113))
(def %last-tint (list 246 214 92 105))
(def %sel-tint (list 246 214 92 175))
(def %mark (list 24 36 24 80))
(def %check-red (list 232 52 40))
(def %arrow (list 86 156 240 228))
(def %spot-tint (list 86 156 240 120))
; an arrow's colour by its kind: a hint, the move that was better, the
; answer to yours, a threat
(def %arrows
  (list (pair (lit hint) %arrow) (pair (lit better) (list 96 176 112 228))
        (pair (lit answer) (list 226 150 64 228)) (pair (lit threat) (list 214 72 60 228))))

(def %max (fn (_ a b) (if (< a b) b a)))
(def %min (fn (_ a b) (if (< a b) a b)))

; --- outlines ------------------------------------------------------------------------

; Hundredths of a square to 256ths of a pixel, at a square of S pixels.
; A piece takes 88 of the hundred, so that the squares' names in the
; corners stay clear, and stands 7 down.
(def %u (fn (_ v s) (int/ (* v (* s 2253)) 1000)))

(def %pt (fn (_ s ox oy x y) (pair (+ ox (%u x s)) (+ oy (%u (+ y 7) s)))))

; The points of PATH at a square of S, its x about OX and y from OY: the
; first of PATH is the start (X Y), each after it a line to (X Y) or a
; cubic (X1 Y1 X2 Y2 X Y).
(def %trace
  (fn (_ s ox oy path)
    (def at (fn (_ seg i) (%pt s ox oy (List ref i seg) (List ref (+ i 1) seg))))
    (def go
      (fn (self prev segs acc)
        (if (null? segs) (List reverse acc)
          ((fn (_ seg)
             (if (null? (rest (rest seg)))
               ((fn (_ p) (self p (rest segs) (pair p acc))) (at seg 0))
               ((fn (_ pts) (self (List last pts) (rest segs) (List append (List reverse (rest pts)) acc)))
                (Shape cubic prev (at seg 0) (at seg 2) (at seg 4)))))
           (first segs)))))
    ((fn (_ p0) (go p0 (rest path) (list p0))) (at (first path) 0))))

; The half outline PTS, from the middle at the top round to the middle at
; the bottom, and its mirror image back up the other side about OX.
(def %mirrored
  (fn (_ ox pts)
    (List append pts
      (List reverse (List map (fn (_ p) (pair (- (* 2 ox) (first p)) (rest p)))
                      (rest (List take (- (List length pts) 1) pts)))))))

; A circle about C of radius R, in 256ths: four cubics, clockwise as the
; picture is seen, the way the outlines run.
(def %circle
  (fn (_ c r)
    (def x (first c))
    (def y (rest c))
    (def k (int/ (* r 552) 1000))
    (List append
      (Shape cubic (pair x (- y r)) (pair (+ x k) (- y r)) (pair (+ x r) (- y k)) (pair (+ x r) y))
      (rest (Shape cubic (pair (+ x r) y) (pair (+ x r) (+ y k)) (pair (+ x k) (+ y r)) (pair x (+ y r))))
      (rest (Shape cubic (pair x (+ y r)) (pair (- x k) (+ y r)) (pair (- x r) (+ y k)) (pair (- x r) y)))
      (rest (Shape cubic (pair (- x r) y) (pair (- x r) (- y k)) (pair (- x k) (- y r)) (pair x (- y r)))))))

; A rectangle with round corners, in pixels: its outline in 256ths.
(def %rrect
  (fn (_ x y w h r)
    (def l (* x 256))
    (def t (* y 256))
    (def rr (* 256 (%min r (%min (int/ w 2) (int/ h 2)))))
    (def rt (* (+ x w) 256))
    (def b (* (+ y h) 256))
    (def k (int/ (* rr 552) 1000))
    (List append
      (list (pair (+ l rr) t))
      (Shape cubic (pair (- rt rr) t) (pair (+ (- rt rr) k) t) (pair rt (- (+ t rr) k)) (pair rt (+ t rr)))
      (Shape cubic (pair rt (- b rr)) (pair rt (+ (- b rr) k)) (pair (+ (- rt rr) k) b) (pair (- rt rr) b))
      (Shape cubic (pair (+ l rr) b) (pair (- (+ l rr) k) b) (pair l (+ (- b rr) k)) (pair l (- b rr)))
      (Shape cubic (pair l (+ t rr)) (pair l (- (+ t rr) k)) (pair (- (+ l rr) k) t) (pair (+ l rr) t)))))

; --- the scale ------------------------------------------------------------------------
;
; The picture is drawn at a whole scale, G's slot 20: 2 for a screen with
; two pixels a point.  Everything is laid out in the pixels of the
; picture at 1, and these draw it, each length times the scale; what they
; copy from, the pieces, the marks, the bars' fills, the board and the
; text, is made at the scale.

(def %k (fn (_ g) (Vector ref 20 g)))

; What a frame draws over the still picture is kept in G's slot 21, each
; rectangle in pixels, for the next frame to put back from the still;
; #f while the still itself is drawn.
(def %marks 21)
(def %whole 22)  ; the still's key when the canvas was last copied from it whole

(def %mark!
  (fn (_ g x y w h)
    ((fn (_ m) (unless (eq? m #f) (Vector set! %marks (pair (list x y w h) m) g))) (Vector ref %marks g))))

; X and Y moved by the offset drawn at (see %in-panel!), times the scale.
(def %at-x (fn (_ g x) (* (+ x (first (Vector ref 29 g))) (%k g))))
(def %at-y (fn (_ g y) (* (+ y (rest (Vector ref 29 g))) (%k g))))

(def %fill!
  (fn (_ g c x y w h colour)
    ((fn (_ k x y) (%mark! g x y (* w k) (* h k)) (Canvas fill! c x y (* w k) (* h k) colour)) (%k g) (%at-x g x) (%at-y g y))))

(def %copy!
  (fn (_ g c x y src sx sy w h)
    ((fn (_ k x y) (%mark! g x y (* w k) (* h k)) (Canvas copy! c x y src (* sx k) (* sy k) (* w k) (* h k))) (%k g) (%at-x g x) (%at-y g y))))

(def %blend!
  (fn (_ g c x y src sx sy w h)
    ((fn (_ k x y) (%mark! g x y (* w k) (* h k)) (Canvas blend! c x y src (* sx k) (* sy k) (* w k) (* h k))) (%k g) (%at-x g x) (%at-y g y))))

(def %stamp!
  (fn (_ g c x y src sx sy w h colour)
    ((fn (_ k x y) (%mark! g x y (* w k) (* h k)) (Canvas stamp! c x y src (* sx k) (* sy k) (* w k) (* h k) colour)) (%k g) (%at-x g x) (%at-y g y))))

; A shape's coverage, made once and kept in G's slot 23 by KEY: BUILD
; answers a canvas whose alpha is the shape, drawn white.  Filling a
; shape's outline is the dearest draw there is; a kept mask is stamped in
; any colour as a glyph is.
(def %kept-masks 23)
(def %kept-mask
  (fn (_ g key build)
    ((fn (_ hit)
       (if (null? hit)
         ((fn (_ m)
            ; a box as wide as a line being typed is one of many: past a few
            ; dozen the kept ones go
            (Vector set! %kept-masks (pair (pair key m) (if (< 48 (List length (Vector ref %kept-masks g))) () (Vector ref %kept-masks g))) g)
            m)
          (build))
         (rest hit)))
     (List find (fn (_ e) (equal? (first e) key)) (Vector ref %kept-masks g)))))

; MASK stamped on C in COLOUR with its top left at pixels X Y.
(def %stamp-mask!
  (fn (_ g c x y mask colour)
    (%mark! g x y (first mask) (List ref 1 mask))
    (Canvas stamp! c x y mask 0 0 (first mask) (List ref 1 mask) colour)))

; A rounded rectangle; its edge's shading reaches a pixel past it.
(def %box!
  (fn (_ g c x y w h r colour)
    ((fn (_ k)
       (%stamp-mask! g c (- (%at-x g x) 1) (- (%at-y g y) 1)
         (%kept-mask g (list w h r)
           (fn (_) ((fn (_ m) (Shape fill! m (list (%rrect 1 1 (* w k) (* h k) (* r k))) (list 255 255 255)) m)
                    (Canvas make (+ (* w k) 2) (+ (* h k) 2)))))
         colour))
     (%k g))))

; A card or a button: a rounded rectangle of FILL within a hairline edge.
(def %panel!
  (fn (_ g c x y w h r fill)
    (%box! g c x y w h r %edge)
    (%box! g c (+ x 1) (+ y 1) (- w 2) (- h 2) (%max 1 (- r 1)) fill)))

; A bar's fill W by H at scale K, its corners R round, drawn once: a frame
; copies as much of it as the bar shows.
(def %pill
  (fn (_ k w h r)
    ((fn (_ c) (Shape fill! c (list (%rrect 0 0 (* w k) (* h k) (* r k))) (list 236 236 230)) c) (Canvas make (* w k) (* h k)))))

; A rectangle drawn over what is there, by COLOUR's alpha: a tile of the
; colour, made once a size and kept in G's slot 10, blended.
(def %tint!
  (fn (_ g c x y w h colour)
    (def key (list w h colour))
    (def k (%k g))
    (def hit (List find (fn (_ t) (equal? (first t) key)) (Vector ref 10 g)))
    (def tile
      (if (not (null? hit)) (rest hit)
        ((fn (_ t) (Vector set! 10 (pair (pair key t) (Vector ref 10 g)) g) t)
         (Canvas fill! (Canvas make (* w k) (* h k)) 0 0 (* w k) (* h k) colour))))
    (%blend! g c x y tile 0 0 w h)))

; --- the pieces ----------------------------------------------------------------------

; The pieces are drawn as a printed diagram draws them: flat, each side's
; in its own colour, with lines of detail and no shading.
;
; Each piece: (HALF PATHS CIRCLES LINES DOTS).  HALF is a profile from the
; top middle to the bottom middle, mirrored; PATHS whole outlines; CIRCLES
; and DOTS (X Y R); LINES open paths of detail.  Every piece stands on a
; flat base at 90.

(def %pawn
  (list (list (list 0 19) (list 5 19 9 23 9 28) (list 9 32 7 35 4 37) (list 10 40 14 46 14 52) (list 14 57 11 61 8 63)
              (list 16 68 24 78 25 90) (list 0 90))
        () () () ()))

(def %rook
  (list (list (list 0 15) (list 5 15) (list 5 20) (list 11 20) (list 11 15) (list 22 15) (list 22 28) (list 17 33)
              (list 17 64) (list 22 70) (list 22 76) (list 27 78) (list 27 90) (list 0 90))
        () ()
        (list (list (list -22 28) (list 22 28)) (list (list -17 33) (list 17 33)) (list (list -17 64) (list 17 64))
              (list (list -22 76) (list 22 76)))
        ()))

(def %bishop
  (list (list (list 0 11) (list 3 11 4 13 4 15) (list 4 17 3 18 2 19) (list 9 25 16 34 16 43) (list 16 49 13 54 9 57)
              (list 13 58) (list 13 63) (list 9 64) (list 12 71 24 79 26 90) (list 0 90))
        () ()
        (list (list (list 0 31) (list 0 47)) (list (list -5 38) (list 5 38))
              (list (list -9 57) (list 9 57)) (list (list -9 64) (list 9 64)))
        ()))

(def %queen
  (list (list (list 0 21) (list 7 42) (list 15 23) (list 20 44) (list 29 31) (list 22 58)
              (list 24 62 24 64 22 66) (list 26 72 28 80 27 90) (list 0 90))
        () (list (list 0 17 4) (list 15 19 4) (list -15 19 4) (list 29 27 4) (list -29 27 4))
        (list (list (list -22 58) (list 22 58)) (list (list -22 66) (list 22 66)) (list (list -27 82) (list 27 82)))
        ()))

(def %king
  (list (list (list 0 32) (list 4 24 22 22 27 34) (list 31 44 24 54 20 60) (list 20 66) (list 24 70 27 78 27 90) (list 0 90))
        (list (list (list -2 7) (list 2 7) (list 2 12) (list 7 12) (list 7 16) (list 2 16) (list 2 32) (list -2 32) (list -2 16)
                    (list -7 16) (list -7 12) (list -2 12)))
        ()
        (list (list (list 0 34) (list 0 60)) (list (list -20 60) (list 20 60)) (list (list -20 66) (list 20 66))
              (list (list -27 82) (list 27 82)))
        ()))

(def %knight
  (list ()
        (list (list (list 2 11) (list 7 15 9 19 9 22) (list 21 25 29 37 29 52) (list 29 66 27 78 27 90)
                    (list -24 90) (list -24 80 -14 66 -4 56) (list -2 54 -6 52 -11 52) (list -19 52 -27 54 -31 49)
                    (list -35 45 -33 39 -28 37) (list -22 31 -13 23 -5 19) (list -3 15 -1 11 2 11)))
        () (list (list (list 7 26) (list 17 30 22 40 22 54))) (list (list -12 32 3) (list -27 43 2))))

(def %pieces (list () %pawn %knight %bishop %rook %queen %king))

; Body, outline and detail colours: white's, then black's.
(def %white-colours (list (list 250 249 244) (list 26 26 28) (list 26 26 28)))
(def %black-colours (list (list 36 36 40) (list 16 16 18) (list 232 232 226)))

; The outlines of piece KIND at a square of S, moved DX DY 256ths.
(def %outlines
  (fn (_ kind s dx dy)
    (def pc (List ref kind %pieces))
    (def ox (+ dx (* s 128)))
    (List append
      (if (null? (first pc)) () (list (%mirrored ox (%trace s ox dy (first pc)))))
      (List map (fn (_ path) (%trace s ox dy path)) (List ref 1 pc))
      (List map (fn (_ c) (%circle (%pt s ox dy (first c) (List ref 1 c)) (%u (List ref 2 c) s))) (List ref 2 pc)))))

; Piece PC as a picture S square: its outline stroked, its body filled
; over the stroke's inner half, then its detail.
(def %sprite
  (fn (_ pc s)
    (def kind (piece-kind pc))
    (def colours (if (= (piece-colour pc) 0) %white-colours %black-colours))
    (def spec (List ref kind %pieces))
    (def ox (* s 128))
    (def c (Canvas make s s))
    (def body (%outlines kind s 0 0))
    (def outline (%max 300 (int/ (* s 256 45) 1000)))
    (def detail (%max 256 (int/ (* s 256 26) 1000)))
    (Shape strokes! c (List map (fn (_ o) (pair #t o)) body) outline (List ref 1 colours))
    (Shape fill! c body (first colours))
    (unless (null? (List ref 3 spec))
      (Shape strokes! c (List map (fn (_ l) (pair #f (%trace s ox 0 l))) (List ref 3 spec)) detail (List ref 2 colours)))
    (unless (null? (List ref 4 spec))
      (Shape fill! c (List map (fn (_ d) (%circle (%pt s ox 0 (first d) (List ref 1 d)) (%u (List ref 2 d) s))) (List ref 4 spec))
        (List ref 2 colours)))
    c))

; Every piece at S: a Vector by piece code.
(def %sprites
  (fn (_ s)
    (def v (Vector make 16 ()))
    ; a piece leaves much behind it: x collects only when asked
    (List for-each (fn (_ colour) (List for-each (fn (_ k) (Vector set! (+ colour k) (%sprite (+ colour k) s) v) (Heap collect)) (List range 1 7)))
      (list 0 8))
    v))

; The pieces a book prints are Armando Hernandez Marroquin's Merida set,
; its SVG drawings kept as published in lib/chess/pieces/merida (GPLv2+,
; see CREDITS.md there).  A drawing is its ink: its whole shape is filled
; white, then its ink black over it, so a white piece's body and a black
; piece's lines are the paper.  Round it, %clear thousandths of the square
; are left white, standing it clear of the hatching as in the diagrams Jon
; gave.
(def %clear 30)
(def %pieces-dir
  (fn (_) ((fn (_ root) (if (str? root) (Str8 append root "/lib/chess/pieces/merida/") ())) (Bundle root "chess"))))
(def %merida-name
  (fn (_ pc) (Str8 append (if (= (piece-colour pc) 0) "w" "b") (List ref (piece-kind pc) (list "" "P" "N" "B" "R" "Q" "K")) ".svg")))

; Piece PC printed, a picture S square: its drawing's paths filled in
; order, the first (the ink) black and the rest (the paper showing through,
; a fading white in the drawing) white, the drawing 50 units across (5000
; hundredths) set on the square.
(def %printed-sprite
  (fn (_ pc s)
    (def paths (Svg read (Str8 append (%pieces-dir) (%merida-name pc))))
    (def at (fn (_ cs) (List map (fn (_ c) (List map (fn (_ p) (pair (int/ (* (first p) s 256) 5000) (int/ (* (rest p) s 256) 5000))) c)) cs)))
    (def shape (at (Svg solid (rest (first paths)))))
    (def c (Canvas make s s))
    (Shape strokes! c (List map (fn (_ o) (pair #t o)) shape) (int/ (* s 256 2 %clear) 1000) (list 255 255 255))
    (Shape fill! c (at (rest (first paths))) (list 0 0 0))
    (List for-each (fn (_ p) (Shape fill! c (at (rest p)) (list 255 255 255))) (rest paths))
    c))

; The pieces in print at a square, made the first time a book's board is
; drawn, kept in G's slot %printed.
(def %printed 27)
(def %printed-of
  (fn (_ g)
    (when (null? (Vector ref %printed g))
      ((fn (_ v s)
         (List for-each (fn (_ colour) (List for-each (fn (_ k) (Vector set! (+ colour k) (%printed-sprite (+ colour k) s) v) (Heap collect)) (List range 1 7)))
           (list 0 8))
         (Vector set! %printed v g))
       (Vector make 16 ()) (* (%k g) %sq)))
    (Vector ref %printed g)))

; --- text ---------------------------------------------------------------------------

; A size is the capitals' height H in pixels of the picture and a
; weight, bold from 17.  The em is H over the capitals' share of it, at
; the gui's scale, to the nearest pixel.  The faces, Roboto and Roboto
; Bold, are G's slot %faces as (REGULAR . BOLD).

(def %faces 24)

(def %face
  (fn (_ g weight)
    (if (eq? weight (lit mono)) (%mono g)
      ((fn (_ fs) (if (< weight 17) (first fs) (rest fs))) (Vector ref %faces g)))))

; Roboto Mono, the owl's face, the weight mono: opened the first time it
; is set, kept in G's slot %mono-face.
(def %mono-face 26)
(def %mono
  (fn (_ g)
    (when (null? (Vector ref %mono-face g)) (Vector set! %mono-face (Face shipped "RobotoMono-Regular") g))
    (Vector ref %mono-face g)))

(def %em
  (fn (_ g h weight)
    (def cap (List ref 3 (Face metrics (%face g weight) 1)))
    (%max 1 (int/ (+ (* h (%k g) 256) (int/ cap 2)) cap))))

; TEXT as a mask, as Face's (CANVAS PAD BASELINE ADVANCE): set from the
; masks of its characters, each kept the first time it is set at this
; size and weight.  Filling a string's outlines whole took tens of ms a
; string, and most of a move's messages are strings not seen before; a
; character's mask is stamped into place in a fraction of one.  Faces
; have no kerning, so the pen moves by each advance, in 256ths of a
; pixel as Face moves it, and each character lands on the nearest whole
; pixel.  A size's masks share one pad and baseline.
(def %text-mask
  (fn (_ g text h weight)
    (def ms (List map (fn (_ ch) (%glyph-of g ch h weight)) (%chars text)))
    (if (null? (rest ms)) (first ms)
      ((fn (_ pad base adv)
         (def gh (List ref 1 (first (first ms))))
         (def c (Canvas make (+ (* 2 pad) 1 (int/ (+ adv 255) 256)) gh))
         (List fold
           (fn (_ pen m)
             (def mc (first m))
             (Canvas stamp! c (int/ (+ pen 128) 256) 0 mc 0 0 (first mc) gh (list 255 255 255))
             (+ pen (List ref 3 m)))
           0 ms)
         (list c pad base adv))
       (List ref 1 (first ms)) (List ref 2 (first ms)) (List fold (fn (_ a m) (+ a (List ref 3 m))) 0 ms)))))

; A character's own mask, Face's, kept by %glyph-of.
(def %glyph-mask
  (fn (_ g ch h weight)
    (Face mask (%face g weight) ch (%em g h weight))))

; The masks made, kept in buckets by a few of the key's bytes.
(def %bucket
  (fn (_ key)
    (def n (str-byte-len key))
    (def b (fn (_ i) (char->int (str-byte-ref key i))))
    (int% (+ (* n 31) (b (- n 1)) (* 7 (b (int/ n 2))) (* 3 (b (int/ n 3)))) 64)))

(def %texts 0)  ; the slot of the gui holding the buckets, and the count

; The masks kept before the buckets are emptied: every character at
; every size and weight drawn is a few thousand at most.
(def %masks-max 4000)

(def %mask-of
  (fn (_ g text h weight) (%kept g "t" text h weight (fn (_) (%text-mask g text h weight)))))

(def %glyph-of
  (fn (_ g ch h weight) (%kept g "c" ch h weight (fn (_) (%glyph-mask g ch h weight)))))

; The mask kept for KIND (t a string, c a character) and TEXT at a size,
; made by MAKE when there is none.
(def %kept
  (fn (_ g kind text h weight make)
    (def key (Str8 append kind (io-display-to-str h) "/" (io-display-to-str weight) "/" text))
    (def buckets (Vector ref 0 g))
    (def i (%bucket key))
    (def hit (List find (fn (_ e) (str=? (first e) key)) (Vector ref i buckets)))
    (if (not (null? hit)) (rest hit)
      (do (when (< %masks-max (Vector ref 1 g))
            (do (List for-each (fn (_ k) (Vector set! k () buckets)) (List range 0 64)) (Vector set! 1 0 g)))
          (def m (make))
          (Vector set! i (pair (pair key m) (Vector ref i buckets)) buckets)
          (Vector set! 1 (+ 1 (Vector ref 1 g)) g)
          m))))

; An advance in 256ths of a pixel of the frame as pixels of the picture,
; rounded up.
(def %adv-px (fn (_ g a) ((fn (_ d) (int/ (+ a (- d 1)) d)) (* 256 (%k g)))))

; TEXT's characters, each a string of its UTF-8 bytes.
(def %chars
  (fn (_ text)
    (def n (str-byte-len text))
    (def lead? (fn (_ i) ((fn (_ b) (if (< 127 b) (not (< b 192)) #t)) (char->int (str-byte-ref text i)))))
    (if (= n 0) ()
      ((fn (self i start)
         (match ((= i n) (list (Str8 slice start n text)))
                ((lead? i) (pair (Str8 slice start i text) (self (+ i 1) i)))
                (#t (self (+ i 1) start))))
       1 0))))

; TEXT drawn on C with its capitals' top left at X Y, H high, in COLOUR:
; the x after it.
(def %text!
  (fn (_ g c x y text h weight colour)
    (if (str=? text "") x
      ((fn (_ m k)
         (def mc (first m))
         (def left (- (%at-x g x) (List ref 1 m)))
         (def top (- (%at-y g (+ y h)) (List ref 2 m)))
         (%mark! g left top (first mc) (List ref 1 mc))
         (Canvas stamp! c left top mc 0 0 (first mc) (List ref 1 mc) colour)
         (+ x (%adv-px g (List ref 3 m))))
       (%mask-of g text h weight) (%k g)))))

; TEXT's width in pixels of the frame: its mask's advance, kept with it.
(def %text-w
  (fn (_ g text h weight)
    (if (str=? text "") 0 (%adv-px g (List ref 3 (%mask-of g text h weight))))))

; TEXT's first N bytes, back to the start of a character.
(def %cut
  (fn (self text n)
    (if (if (< 0 n) ((fn (_ b) (if (< 127 b) (< b 192) #f)) (char->int (str-byte-ref text n))) #f)
      (self text (- n 1))
      (Str8 slice 0 n text))))

; TEXT cut to fit W pixels, an ellipsis at the end when cut.
(def %clip
  (fn (_ g text h weight w)
    (def whole (%text-w g text h weight))
    (if (not (< w whole)) text
      ((fn (self n)
         ((fn (_ s) (if (if (< 0 n) (< w (%text-w g s h weight)) #f) (self (- n 1)) s))
          (Str8 append (%cut text n) "…")))
       (int/ (* (str-byte-len text) w) whole)))))

; --- the gui ------------------------------------------------------------------------
;
; A Vector: 0 the text buckets, 1 how many masks they hold, 2 the frame,
; 3 the pieces a square large, 4 the pieces small, 5 the board drawn for
; white below, 6 for black below, 7 the bar's share as shown, 8 the
; picture of what changes least (see %chrome) and 9 what it was drawn
; for, 10 the tints' tiles, 11 to 14 a square's marks: the dot of a move,
; the ring of a capture, the edge of the square a piece would drop on,
; and the glow of a king in check, 15 the picture between moves (see
; %still) and 16 what it was drawn for, 17 and 18 the bars' fills whole:
; beside the board, and in the score card, 19 the box last shown and
; where its rows and pills stand (see %box-layout), 20 the scale, 21 what
; the last frame drew over the still picture and 22 the still it was
; copied whole from (see %mark!), 23 the masks kept (see %kept-mask),
; 24 the faces (see %face), 25 the cards' pieces (see %card-piece), 26
; Roboto Mono (see %mono), 27 the pieces in print (see %printed-of), 28
; the layout (see %lay) and 29 the offset drawn at (see %in-panel!).

; A gui drawing at scale K, tall when TALL: its picture K times gui-width
; by gui-height.
(def gui-make
  (fn (_ k tall)
    (def g (Vector make 30 ()))
    (def sq (* k %sq))
    (Vector set! 28 (%lay tall) g)
    (Vector set! 29 %unmoved g)
    (Vector set! 20 k g)
    (Vector set! %faces (pair (Face shipped "Roboto-Regular") (Face shipped "Roboto-Bold")) g)
    (Vector set! 0 (Vector make 64 ()) g)
    (Vector set! 1 0 g)
    (Vector set! 2 (Canvas make (* k (%w g)) (* k (%h g))) g)
    (Vector set! 3 (%sprites sq) g)
    (Vector set! 4 (%sprites (* k 26)) g)
    (Vector set! 7 500 g)
    (Vector set! 8 (Canvas make (* k (%w g)) (* k (%h g))) g)
    (Vector set! 9 (lit none) g)
    (Vector set! 15 (Canvas make (* k (%w g)) (* k (%h g))) g)
    (Vector set! 16 (lit none) g)
    (Vector set! 17 (%pill k %bar-w (* 8 %sq) 5) g)
    (Vector set! 18 (%pill k (%score-w g) 12 6) g)
    (def ctr (pair (* 128 sq) (* 128 sq)))
    (def r (fn (_ n) (int/ (* sq 256 n) 100)))
    (def mark (fn (_ contours) (Shape fill! (Canvas make sq sq) contours (list 255 255 255))))
    (Vector set! 11 (mark (list (%circle ctr (r 15)))) g)
    (Vector set! 12 (mark (list (%circle ctr (r 48)) (List reverse (%circle ctr (r 39))))) g)
    (Vector set! 13 (mark (list (%rrect 0 0 sq sq 0) (List reverse (%rrect (* k 4) (* k 4) (- sq (* k 8)) (- sq (* k 8)) 0)))) g)
    (def glow (Canvas make sq sq))
    (List for-each (fn (_ i) (Shape fill! glow (list (%circle ctr (r (List ref i (list 50 40 30 20)))))
                               (List append %check-red (list (List ref i (list 50 60 80 110))))))
      (List range 0 4))
    (Vector set! 14 glow g)
    (Heap collect)
    g))

(def gui-width (fn (_ g) (%w g)))
(def gui-height (fn (_ g) (%h g)))
(def gui-scale (fn (_ g) (%k g)))
(def gui-canvas (fn (_ g) (Vector ref 2 g)))
(def gui-square (fn (_) %sq))

(def %files (list "a" "b" "c" "d" "e" "f" "g" "h"))

; The square at board row R and column C as seen with VIEW at the bottom.
(def %sq-at (fn (_ view r c) (if (= view 0) (sq-make c (- 7 r)) (sq-make (- 7 c) r))))

; The board's left top pixel of square SQ, as (X . Y).
(def %sq-xy
  (fn (_ view sq)
    (def c (if (= view 0) (sq-file sq) (- 7 (sq-file sq))))
    (def r (if (= view 0) (- 7 (sq-rank sq)) (sq-rank sq)))
    (pair (+ %bx (* c %sq)) (+ %by (* r %sq)))))

(def %light? (fn (_ sq) (= 1 (int% (+ (sq-file sq) (sq-rank sq)) 2))))

; --- the board's materials ------------------------------------------------------------
;
; A board is drawn in the look the view names: (NAME LIGHT DARK FRAME
; FIGURE), the squares' colours, the frame's, and what a square is
; figured with: the grain of wood, the veins of marble, the cleft of
; slate, the hatching of a book's diagram, or () for plain colour.  A
; name not here is green.

(def %materials
  (list (list "wood" (list 226 196 150) (list 150 98 60) (list 96 60 36) (lit grain))
        (list "marble" (list 238 236 230) (list 104 110 118) (list 64 66 72) (lit veins))
        (list "slate" (list 180 190 200) (list 88 100 114) (list 50 56 64) (lit cleft))
        (list "diagram" (list 255 255 255) (list 255 255 255) (list 0 0 0) (lit hatch))
        (list "green" %light-sq %dark-sq () ())
        (list "blue" (list 222 227 230) (list 110 140 170) () ())
        (list "grey" (list 224 224 222) (list 142 142 140) () ())))

(def %material
  (fn (_ name)
    ((fn (_ m) (if (null? m) (List ref 3 %materials) m)) (List find (fn (_ m) (str=? (first m) name)) %materials))))

; The figure is the same every time: its numbers are drawn from a seed,
; each from the one before, small enough for a word of any width.
(def %lcg (fn (_ s) (int% (+ (* s 75) 74) 65537)))

(def %rolls
  (fn (_ seed n)
    ((fn (self s i acc) (if (= i n) (List reverse acc) ((fn (_ t) (self t (+ i 1) (pair t acc))) (%lcg s)))) seed 0 ())))

; The lines figuring the square at X Y, its numbers drawn from SEED, in
; pixels of the picture: six of grain across it, each wandering a
; little, or one vein, a curve's four points.  Slate has none: its
; figure is its finer light.
(def %figure-lines
  (fn (_ kind x y seed)
    (def in (fn (_ v lo) (%max (+ lo 1) (%min (+ lo (- %sq 1)) v))))
    (match
      ((eq? kind (lit grain))
        (List map
          (fn (_ j)
            ((fn (_ r)
               (def base (+ y 5 (int% (first r) (- %sq 10))))
               (List map (fn (_ i) (pair (+ x (int/ (* i %sq) 4)) (in (+ base (- (int% (List ref (+ i 1) r) 5) 2)) y))) (List range 0 5)))
             (%rolls (+ seed (* 97 j)) 6)))
          (List range 0 6)))
      ((eq? kind (lit veins))
        ; the vein's start, two control points and end: down the square,
        ; or across it
        ((fn (_ r)
           (def a (+ 8 (int% (first r) (- %sq 16))))
           (def b (+ 8 (int% (List ref 1 r) (- %sq 16))))
           (def c1 (in (+ a (- (int% (List ref 2 r) 31) 15)) 0))
           (def c2 (in (+ b (- (int% (List ref 3 r) 31) 15)) 0))
           (def third (int/ %sq 3))
           (list (if (= 0 (int% (List ref 4 r) 2))
                   (list (pair (+ x a) y) (pair (+ x c1) (+ y third)) (pair (+ x c2) (+ y (* 2 third))) (pair (+ x b) (+ y %sq)))
                   (list (pair x (+ y a)) (pair (+ x third) (+ y c1)) (pair (+ x (* 2 third)) (+ y c2)) (pair (+ x %sq) (+ y b))))))
         (%rolls seed 5)))
      (#t ()))))

; A figure's line colours, on the light squares then the dark, and its
; lines' width in 256ths of a pixel of the picture.
(def %figure-inks
  (fn (_ kind)
    (match ((eq? kind (lit grain)) (list (list 150 108 66 60) (list 84 50 26 90) 256))
           (#t (list (list 136 140 148 46) (list 214 218 224 40) 280)))))

; The board B lit unevenly, as a material is: a light for every CELL
; pixels, from LO to full, drawn from SEED.
(def %mottle!
  (fn (_ b seed cell lo)
    (def d (first b))
    (def n (+ 2 (int/ d cell)))
    (def m (Canvas make n n))
    ((fn (self i s)
       (when (< i (* n n))
         ((fn (_ t) ((fn (_ v) (Canvas fill! m (int% i n) (int/ i n) 1 1 (list v v v))) (+ lo (int% t (- 256 lo)))) (self (+ i 1) t))
          (%lcg s))))
     0 seed)
    (Canvas light! b 0 0 d d m cell)))

; The squares of a material figured: its lines, the board's uneven
; light, and the seams between the squares.
(def %figure!
  (fn (_ g b view kind)
    (def k (%k g))
    (def pt (fn (_ p) (pair (* (first p) k 256) (* (rest p) k 256))))
    (def inks (%figure-inks kind))
    (def of
      (fn (_ light)
        (List fold
          (fn (_ acc i)
            ((fn (_ sq)
               (if (eq? light (%light? sq))
                 (List append
                   (List map
                     (fn (_ l)
                       (pair #f (if (eq? kind (lit veins))
                                  (Shape cubic (pt (first l)) (pt (List ref 1 l)) (pt (List ref 2 l)) (pt (List ref 3 l)))
                                  (List map pt l))))
                     (%figure-lines kind (* (int% i 8) %sq) (* (int/ i 8) %sq) (+ 1 (* 131 sq))))
                   acc)
                 acc))
             (%sq-at view (int/ i 8) (int% i 8))))
          () (List range 0 64))))
    (unless (eq? kind (lit cleft))
      (do (Shape strokes! b (of #t) (* k (List ref 2 inks)) (first inks))
          (Shape strokes! b (of #f) (* k (List ref 2 inks)) (List ref 1 inks))))
    (%mottle! b 7 (if (eq? kind (lit cleft)) (if (< 1 k) 16 8) (if (< 1 k) 64 32)) 226)
    (Shape strokes! b
      (List append
        (List map (fn (_ i) (pair #f (list (pt (pair (* i %sq) 0)) (pt (pair (* i %sq) (* 8 %sq)))))) (List range 1 8))
        (List map (fn (_ i) (pair #f (list (pt (pair 0 (* i %sq))) (pt (pair (* 8 %sq) (* i %sq)))))) (List range 1 8)))
      (* k 256) (list 0 0 0 64))
    (Heap collect)))

; A book's diagram, as printed: the dark squares hatched with lines
; rising to the right, %hatch-n of them across a square, the ink
; %hatch-ink percent of the space between; the light squares bare, and no
; seams.  Both are read from a printed diagram Jon gave.  It is set on a
; white page: one rule round the board, %rule thick, the ranks' names
; left of it in the space beside the bar and the files' under it, the
; lower player's strip %page-foot further down to make room.
(def %hatch-n 14)
(def %hatch-ink 45)
(def %rule (int/ (* %sq 4) 100))
(def %page-foot 18)
(def %page? (fn (_ look) (eq? (List ref 4 (%material look)) (lit hatch))))

; The page a book's board is set on, in G's picture C: white, the rule
; in FRAME round the board, and when COORDS the names of VIEW's ranks and
; files outside it.
(def %page!
  (fn (_ g c view coords frame)
    (def left (+ %bar-x %bar-w 2))
    (def side (+ (* 8 %sq) (* 2 %rule)))
    (%fill! g c left (- %by %rule 4) (- (+ %bx (* 8 %sq) %rule 4) left) (+ side 4 %page-foot) (list 255 255 255))
    (%fill! g c (- %bx %rule) (- %by %rule) side side frame)
    (when coords
      (List for-each
        (fn (_ i)
          ((fn (_ rank file)
             (%text! g c (int/ (- (+ left (- %bx %rule)) (%text-w g rank 12 15)) 2) (+ %by (* i %sq) (int/ (- %sq 12) 2)) rank 12 15 frame)
             (%text! g c (+ %bx (* i %sq) (int/ (- %sq (%text-w g file 12 15)) 2)) (+ %by (* 8 %sq) %rule 2) file 12 15 frame))
           (io-display-to-str (+ 1 (sq-rank (%sq-at view i 0))))
           (List ref (sq-file (%sq-at view 7 i)) %files)))
        (List range 0 8)))))

(def %hatch!
  (fn (_ g b view)
    (def k (%k g))
    (def pt (fn (_ x y) (pair (* x k 256) (* y k 256))))
    ; the lines x + y = C across the square at X Y, C a pitch apart
    (def lines
      (fn (_ x y)
        (List map
          (fn (_ i)
            ((fn (_ c)
               (pair #f (list (pt (+ x (%max 0 (- c %sq))) (+ y (%min c %sq)))
                              (pt (+ x (%min c %sq)) (+ y (%max 0 (- c %sq)))))))
             (int/ (* (+ (* 2 i) 1) %sq) (* 2 %hatch-n))))
          (List range 0 (* 2 %hatch-n)))))
    (def dark
      (List fold
        (fn (_ acc i)
          (if (%light? (%sq-at view (int/ i 8) (int% i 8))) acc
            (List append (lines (* (int% i 8) %sq) (* (int/ i 8) %sq)) acc)))
        () (List range 0 64)))
    ; the space between two lines, square to them, is the pitch over the
    ; square root of two: 141 hundredths
    (Shape strokes! b dark (int/ (* k %sq 256 %hatch-ink) (* %hatch-n 141)) (list 0 0 0 255))
    (Heap collect)))

; The squares in the look NAME, and their names when COORDS, drawn once
; for each side below and again when the look or COORDS changes.
(def %board
  (fn (_ g view name coords)
    (def slot (if (= view 0) 5 6))
    (def kept (Vector ref slot g))
    (when (if (null? kept) #t (not (equal? (first kept) (pair name coords))))
      (do (def m (%material name))
          (def b (Canvas make (* (%k g) 8 %sq) (* (%k g) 8 %sq)))
          (def each
            (fn (_ do!)
              (List for-each
                (fn (_ i) (do! (%sq-at view (int/ i 8) (int% i 8)) (* (int% i 8) %sq) (* (int/ i 8) %sq) (int/ i 8) (int% i 8)))
                (List range 0 64))))
          (each (fn (_ sq x y r c) (%fill! g b x y %sq %sq (List ref (if (%light? sq) 1 2) m))))
          (match ((null? (List ref 4 m)) ())
                 ((eq? (List ref 4 m) (lit hatch)) (%hatch! g b view))
                 (#t (%figure! g b view (List ref 4 m))))
          (each
            (fn (_ sq x y r c)
              (def ink (List ref (if (%light? sq) 2 1) m))
              (when (if coords (= c 0) #f) (%text! g b (+ x 5) (+ y 5) (io-display-to-str (+ 1 (sq-rank sq))) 11 17 ink))
              (when (if coords (= r 7) #f)
                ((fn (_ f) (%text! g b (- (+ x %sq) 5 (%text-w g f 11 17)) (- (+ y %sq) 16) f 11 17 ink))
                 (List ref (sq-file sq) %files)))))
          (Vector set! slot (pair (pair name coords) b) g)
          (Heap collect)))
    (rest (Vector ref slot g))))

; --- what is where ------------------------------------------------------------------

; Where the panel lays out its button I.
(def %button-xy
  (fn (_ g i) (pair (+ %px (* (int% i 4) (+ (%button-w g) %button-gap))) (+ %buttons-y (* (int/ i 4) (+ %button-h 6))))))

(def %in?
  (fn (_ x y bx by w h) (if (< x bx) #f (if (< y by) #f (if (< x (+ bx w)) (< y (+ by h)) #f)))))

; The buttons that step through the game, at the moves card's title:
; (LABEL KEY).
(def %nav (list (list "|<" (lit home)) (list "<" "[") (list ">" "]") (list ">|" (lit end))))
(def %nav-w 34)
(def %nav-h 22)

(def %nav-xy
  (fn (_ g my i) (pair (+ (- (+ %px (%pw g)) 14 (* 4 %nav-w) 18) (* i (+ %nav-w 6))) (+ my 8))))

; The first of LIST whose rectangle, by RECT of an index, holds X Y, as
; its index, or ().
(def %index-at
  (fn (_ n rect x y)
    (List find (fn (_ i) ((fn (_ r) (%in? x y (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r))) (rect i))) (List range 0 n))))

; The box shown over the picture, (ITEMS): the help as a window has it,
; or the items the view says (see tui-view's choice); () for none.
(def %box-items
  (fn (_ v)
    (match ((null? v) ())
           ((not (null? (%view-of v (lit help)))) (%view-of v (lit help)))
           (#t (%view-of v (lit choice))))))

(def %row-h 21)
(def %pill-h 19)
(def %pill-w (fn (_ g label) (+ 18 (%text-w g label 10 15))))

(def %pills-w
  (fn (_ g pills) (List fold (fn (_ n p) (+ n 6 (%pill-w g (first p)))) 0 pills)))

; Where ITEMS' box stands: (X Y W H).
(def %box-at
  (fn (_ g items)
    (def widest
      (List fold (fn (_ n it) (%max n (+ (%row-w g (List ref 1 it)) (if (null? (List ref 3 it)) 0 (+ 24 (%pills-w g (List ref 3 it)))))))
        0 items))
    (def w (+ widest 64))
    (def h (+ 48 (* %row-h (List length items))))
    (list (int/ (- (%w g) w) 2) (%max 10 (int/ (- (%h g) h) 2)) w h)))

; Where the box of ITEMS stands, (BOX ROWS PILLS): BOX its (X Y W H),
; ROWS each row's band a click takes, PILLS each row's pills' rectangles.
; Measured once a box and kept in G's slot 19, a point of the picture
; being asked for at every move of the pointer.
(def %box-layout
  (fn (_ g items)
    (def kept (Vector ref 19 g))
    (if (if (null? kept) #f (equal? (first kept) items)) (rest kept)
      ((fn (_ layout) (Vector set! 19 (pair items layout) g) layout)
       (do (def b (%box-at g items))
           (def right (- (+ (first b) (List ref 2 b)) 32))
           (def pills
             (fn (_ i ps)
               ((fn (self x ws acc)
                  (if (null? ws) acc
                    (self (- x (first ws) 6) (rest ws) (pair (list (- x (first ws)) (+ (List ref 1 b) 22 (* i %row-h)) (first ws) %pill-h) acc))))
                right (List reverse (List map (fn (_ p) (%pill-w g (first p))) ps)) ())))
           (list b
                 (List map (fn (_ i) (list (+ (first b) 12) (+ (List ref 1 b) 20 (* i %row-h)) (- (List ref 2 b) 24) %row-h))
                   (List range 0 (List length items)))
                 (List map (fn (_ i) (pills i (List ref 3 (List ref i items)))) (List range 0 (List length items)))))))))

(def %rect-in? (fn (_ x y r) (%in? x y (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r))))

; The first of RECTS holding X Y, as its index, or ().
(def %rect-at
  (fn (_ rects x y) ((fn (self i rs) (match ((null? rs) ()) ((%rect-in? x y (first rs)) i) (#t (self (+ i 1) (rest rs))))) 0 rects)))

; What is at X Y in the box of ITEMS: (key KEY) for a row or a pill,
; (box) for the rest of it, and outside it (key escape), which closes it.
(def %box-hit
  (fn (_ g items x y)
    (def layout (%box-layout g items))
    (def i (%rect-at (List ref 1 layout) x y))
    (def it (if (null? i) () (List ref i items)))
    (def j (if (null? i) () (%rect-at (List ref i (List ref 2 layout)) x y)))
    (match
      ((not (%rect-in? x y (first layout))) (list (lit key) (lit escape)))
      ((not (null? j)) (list (lit key) (List ref 1 (List ref j (List ref 3 it)))))
      ((if (null? it) #f (not (null? (List ref 2 it)))) (list (lit key) (List ref 2 it)))
      (#t (list (lit box))))))

; The moves card's rows as drawn, below MY: (TOP FROM SHOWN), the first
; row's text at TOP, FROM the index of the first shown, SHOWN those rows.
(def %moves-at
  (fn (_ v my)
    (def b (+ my 36))
    (def rows (%view-of v (lit rows)))
    (def ply (%view-of v (lit ply)))
    (def room (%max 1 (int/ (- %buttons-y 16 b) 22)))
    (def at (List find-index (fn (_ r) (if (= (rest (List ref 1 r)) ply) #t (= (rest (List ref 2 r)) ply))) rows))
    (def last-row (if (null? at) (- (List length rows) 1) at))
    (def from (%max 0 (%min (- (List length rows) room) (- last-row (- room 2)))))
    (list b from (List take (%min room (- (List length rows) from)) (List drop from rows)))))

(def %move-x (fn (_ k) (+ %px (if (= k 1) 76 186))))

; The move in the moves card at X Y, a point as the panel lays it out:
; (ROW COLUMN PLY TOP), ROW the index shown, COLUMN 1 or 2, PLY the ply
; after it, TOP the first row's text; or ().
(def %move-under
  (fn (_ g v x y)
    (def layout (%moves-at v (List ref 2 (%cards v))))
    (def shown (List ref 2 layout))
    (def i (%index-at (List length shown) (fn (_ i) (list (+ %px 8) (+ (first layout) (* i 22) -6) (- (%pw g) 16) 22)) x y))
    (def k (if (null? i) () (List find (fn (_ k) (%in? x y (- (%move-x k) 8) 0 100 %height)) (list 1 2))))
    (def ply (if (null? k) 0 (rest (List ref k (List ref i shown)))))
    (if (< 0 ply) (list i k ply (first layout)) ())))

(def %move-hit (fn (_ g v x y) ((fn (_ m) (if (null? m) () (List ref 2 m))) (%move-under g v x y))))
; What is at X Y of the picture G drew V on: (square SQ), (key KEY) for
; button, a move in the list ((ply N) its key) or a box's row, (box) for
; the rest of a box, or ().  With a box shown, only it is there.
(def gui-at
  (fn (_ g v x y)
    (def items (%box-items v))
    (def view (if (null? v) 0 (%view-of v (lit view))))
    (def c (if (< x %bx) -1 (int/ (- x %bx) %sq)))
    (def r (if (< y %by) -1 (int/ (- y %by) %sq)))
    ; the panel's parts are asked for at the point as it lays them out
    (def px (%panel-x g x))
    (def py (%panel-y g y))
    (def button (fn (_) (%index-at (List length %buttons) (fn (_ i) ((fn (_ p) (list (first p) (rest p) (%button-w g) %button-h)) (%button-xy g i))) px py)))
    (def nav (fn (_) (if (null? v) () (%index-at 4 (fn (_ i) ((fn (_ p) (list (first p) (rest p) %nav-w %nav-h)) (%nav-xy g (List ref 2 (%cards v)) i))) px py))))
    (def move (fn (_) (if (null? v) () (%move-hit g v px py))))
    (def over (if (null? v) () (%card-hit g v x y)))
    (match
      ((not (null? items)) (%box-hit g items x y))
      ((not (null? over)) (list (lit key) over))
      ; the start card takes the whole picture: a click anywhere starts
      ((not (null? (%view-of v (lit intro)))) ())
      ((if (< -1 c) (if (< c 8) (if (< -1 r) (< r 8) #f) #f) #f) (list (lit square) (%sq-at view r c)))
      ((not (null? (button))) (list (lit key) (List ref 1 (List ref (button) %buttons))))
      ((not (null? (nav))) (list (lit key) (List ref 1 (List ref (nav) %nav))))
      ((not (null? (move))) (list (lit key) (list (lit ply) (move))))
      (#t ()))))

; --- drawing ------------------------------------------------------------------------

; The value under symbol K in view V.  A frame asks about fifty times, so
; the walk is a plain one: a class's method call makes more than a
; thousand objects, and those are what a frame's collection pays for.
(def %view-of
  (fn (self v k)
    (match ((null? v) ())
           ((eq? k (first (first v))) (rest (first v)))
           (#t (self (rest v) k)))))

; Square SQ's middle at scale K, in 256ths of a pixel.
(def %centre (fn (_ k view sq) ((fn (_ p) (pair (* 256 k (+ (first p) (int/ %sq 2))) (* 256 k (+ (rest p) (int/ %sq 2))))) (%sq-xy view sq))))

; An arrow from square A's middle to B's, its head at B, at scale K.
(def %arrow!
  (fn (_ k c view a b colour)
    (def p (%centre k view a))
    (def q (%centre k view b))
    (def dx (- (first q) (first p)))
    (def dy (- (rest q) (rest p)))
    (def len (%max 1 (%isqrt (+ (* (int/ dx 16) (int/ dx 16)) (* (int/ dy 16) (int/ dy 16))))))
    ; unit vector in 1/1024
    (def ux (int/ (* dx 64) len))
    (def uy (int/ (* dy 64) len))
    ; PCT hundredths of a square, in 256ths of a pixel
    (def part (fn (_ pct) (int/ (* k %sq 256 pct) 100)))
    ; the point D along the way from PT
    (def along (fn (_ pt d) (pair (+ (first pt) (int/ (* ux d) 1024)) (+ (rest pt) (int/ (* uy d) 1024)))))
    (def start (along p (part 22)))
    (def tip (along q (- 0 (part 12))))
    (def base (along tip (- 0 (part 36))))
    (def sw (part 13))
    (def hw (part 32))
    ; the point W across from PT, to the right of the way for S 1, the left for -1
    (def side (fn (_ pt w s) (pair (+ (first pt) (* s (int/ (* uy w) 1024))) (- (rest pt) (* s (int/ (* ux w) 1024))))))
    ; one outline: the shaft's right edge, the head, the shaft's left edge
    (Shape fill! c
      (list (list (side start sw -1) (side start sw 1) (side base sw 1) (side base hw 1)
                  tip
                  (side base hw -1) (side base sw -1)))
      colour)))

(def %isqrt
  (fn (_ n)
    ((fn (self x) (if (< x 2) x ((fn (_ y) (if (< y x) (self y) x)) (int/ (+ x (int/ n x)) 2))))
     (%max 1 n))))

; The letter for a piece of each kind, by its kind.
(def %letter-of (list "" "P" "N" "B" "R" "Q" "K"))

; Piece PC on the square whose top left is X Y: its figure, or when V
; asks for letters its letter, bold, in its side's colour and edged in
; the other's.  SHADE, when not (), stamps it in that colour alone.
(def %piece!
  (fn (_ g c v x y pc shade)
    (if (not (%view-of v (lit letters)))
      (if (null? shade)
        (%blend! g c x y (Vector ref pc (if (equal? (%view-of v (lit board)) "diagram") (%printed-of g) (Vector ref 3 g))) 0 0 %sq %sq)
        (%stamp! g c x y (Vector ref pc (Vector ref 3 g)) 0 0 %sq %sq shade))
      (do (def text (List ref (piece-kind pc) %letter-of))
          (def h 40)
          (def lx (+ x (int/ (- %sq (%text-w g text h 20)) 2)))
          (def ly (+ y (int/ (- %sq h) 2)))
          ; the figures' colours: white's body edged in its outline, black's in its detail
          (def body (if (= (piece-colour pc) 0) (first %white-colours) (first %black-colours)))
          (def edge (if (= (piece-colour pc) 0) (List ref 1 %white-colours) (List ref 2 %black-colours)))
          (if (not (null? shade)) (%text! g c lx ly text h 20 shade)
            (do (List for-each (fn (_ d) (%text! g c (+ lx (first d)) (+ ly (rest d)) text h 20 edge))
                  (list (pair -2 0) (pair 2 0) (pair 0 -2) (pair 0 2) (pair -1 -1) (pair 1 1) (pair -1 1) (pair 1 -1)))
                (%text! g c lx ly text h 20 body)))))))

; The board, its marks and its pieces.  UI is the window's: see gui-draw!.
(def %draw-board!
  (fn (_ g c v ui drop)
    (def view (%view-of v (lit view)))
    (def p (%view-of v (lit pos)))
    (def last (%view-of v (lit last)))
    (def sel (%view-of v (lit sel)))
    (def drag (Vector ref 2 ui))
    (def anim (Vector ref 3 ui))
    (def sq! (fn (_ sq colour) ((fn (_ xy) (%tint! g c (first xy) (rest xy) %sq %sq colour)) (%sq-xy view sq))))
    (def mark! (fn (_ sq slot colour) ((fn (_ xy) (%stamp! g c (first xy) (rest xy) (Vector ref slot g) 0 0 %sq %sq colour)) (%sq-xy view sq))))
    (when (if (%view-of v (lit mark-last)) (< 0 last) #f) (do (sq! (move-from last) %last-tint) (sq! (move-to last) %last-tint)))
    (when (< -1 sel) (sq! sel %sel-tint))
    ; the piece a hint names
    ((fn (_ spot) (when (if (null? spot) #f (< -1 spot)) (sq! spot %spot-tint))) (%view-of v (lit spot)))
    (def check (%view-of v (lit check)))
    (when (< -1 check) ((fn (_ xy) (%blend! g c (first xy) (rest xy) (Vector ref 14 g) 0 0 %sq %sq)) (%sq-xy view check)))
    ; where the piece picked up can go: a dot, or a ring round a piece taken
    (when (%view-of v (lit mark-moves))
      (List for-each (fn (_ sq) (mark! sq (if (< 0 (pos-piece p sq)) 12 11) %mark)) (%view-of v (lit targets))))
    ; the square a dragged piece would be let go on
    (when (< -1 drop) (mark! drop 13 (list 255 255 255 150)))
    ; the pieces at rest: one dragged is a shadow where it stood, one sliding
    ; is drawn over the still picture
    (List for-each
      (fn (_ i)
        (def sq (+ (* (int/ i 8) 16) (int% i 8)))
        (def pc (pos-piece p sq))
        (when (< 0 pc)
          ((fn (_ xy)
             (match
               ((= sq drag) (%piece! g c v (first xy) (rest xy) pc (list 0 0 0 55)))
               ((if (null? anim) #f (= sq (first anim))) ())
               (#t (%piece! g c v (first xy) (rest xy) pc ()))))
           (%sq-xy view sq))))
      (List range 0 64))
    ; the hint, or the engine's first suggestion, and the coach's
    (List for-each
      (fn (_ a) (%arrow! (%k g) c view (first a) (List ref 1 a) (rest (Assoc find (List ref 2 a) %arrows))))
      (%view-of v (lit arrows)))))

; What moves over the still picture: a piece sliding on its way, a piece
; dragged at the pointer.
(def %draw-moving!
  (fn (_ g c v ui)
    (def view (%view-of v (lit view)))
    (def p (%view-of v (lit pos)))
    (def drag (Vector ref 2 ui))
    (def anim (Vector ref 3 ui))
    (unless (null? anim)
      ((fn (_ pc)
         (when (< 0 pc)
           ((fn (_ a b t)
              (def e (- 1000 (int/ (* (- 1000 t) (* (- 1000 t) (- 1000 t))) 1000000)))
              (%piece! g c v (+ (first a) (int/ (* (- (first b) (first a)) e) 1000)) (+ (rest a) (int/ (* (- (rest b) (rest a)) e) 1000))
                pc ()))
            (%sq-xy view (List ref 1 anim)) (%sq-xy view (first anim)) (List ref 2 anim))))
       (pos-piece p (first anim))))
    (when (< -1 drag)
      ((fn (_ pc) (when (< 0 pc)
                    (%piece! g c v (- (Vector ref 0 ui) (int/ %sq 2)) (- (Vector ref 1 ui) (int/ (* %sq 3) 5)) pc ())))
       (pos-piece p drag)))))

; The bar: white's share from the bottom as the board is seen, eased
; toward the share it should show.  Answers whether it is still moving.
(def %draw-bar!
  (fn (_ g c v)
    (def want (%view-of v (lit share)))
    (def was (Vector ref 7 g))
    ; a quarter of the way a frame, until a step would round to nothing
    (def now (if (< (%abs (- want was)) 8) want (+ was (int/ (- want was) 4))))
    (Vector set! 7 now g)
    (def h (* 8 %sq))
    (def wh (int/ (* now h) 1000))
    (def pill (Vector ref 17 g))
    (if (= (%view-of v (lit view)) 0)
      (when (< 0 wh) (%blend! g c %bar-x (- (+ %by h) wh) pill 0 (- h wh) %bar-w wh))
      (when (< 0 wh) (%blend! g c %bar-x %by pill 0 0 %bar-w wh)))
    (%tint! g c (- %bar-x 2) (- (+ %by (int/ h 2)) 1) (+ %bar-w 4) 2 (list 230 120 80 200))
    (not (= now want))))

(def %abs (fn (_ n) (if (< n 0) (- 0 n) n)))

; The score card's bar, at the share the bar beside the board shows.
(def %draw-score-bar!
  (fn (_ g c)
    (def share (Vector ref 7 g))
    (when (< 0 share) (%blend! g c %score-x %score-y (Vector ref 18 g) 0 0 (%max 12 (int/ (* (%score-w g) share) 1000)) 12))
    (%tint! g c (+ %score-x (int/ (%score-w g) 2)) (- %score-y 4) 2 20 (list 230 120 80 220))))

; A side's strip at Y: a disc of its colour, its name, what it has taken
; and its lead.  S is (WHO SIDE TO-MOVE? KINDS LEAD).
(def %draw-strip!
  (fn (_ g c y s)
    (def side (List ref 1 s))
    (def to-move (List ref 2 s))
    (def small (Vector ref 4 g))
    (when to-move (%box! g c (- %bx 6) (- y 4) (+ 64 (%text-w g (first s) 13 15)) 30 15 (list 52 74 60)))
    ; the disc and its ring, each a mask with room for the ring's width
    (def k (%k g))
    (def m (* 3 k))
    (def disc (fn (_) (%circle (pair (* 256 (+ m (* 8 k))) (* 256 (+ m (* 8 k)))) (* 256 k 8))))
    (def blank (fn (_) (Canvas make (* 2 (+ m (* 8 k))) (* 2 (+ m (* 8 k))))))
    (def at-x (- (* k (+ %bx 4)) m))
    (def at-y (- (* k (+ y 3)) m))
    (%stamp-mask! g c at-x at-y
      (%kept-mask g (lit disc) (fn (_) ((fn (_ b) (Shape fill! b (list (disc)) (list 255 255 255)) b) (blank))))
      (if (= side 0) (list 240 238 230) (list 20 20 24)))
    (%stamp-mask! g c at-x at-y
      (%kept-mask g (lit ring) (fn (_) ((fn (_ b) (Shape stroke! b (disc) (* 300 k) (list 255 255 255) #t) b) (blank))))
      (list 120 124 132))
    (def x (%text! g c (+ %bx 30) (+ y 4) (first s) 13 15 (if to-move %ink %dim)))
    (def x2 (+ x 22))
    (def kinds (List ref 3 s))
    (List for-each
      (fn (_ i) (%blend! g c (+ x2 (* i 15)) (- y 2) (Vector ref (+ (- 8 side) (List ref i kinds)) small) 0 0 26 26))
      (List range 0 (List length kinds)))
    (when (< 0 (List ref 4 s))
      (%text! g c (+ x2 (* 15 (List length kinds)) 16) (+ y 6) (Str8 append "+" (io-display-to-str (List ref 4 s))) 10 15 %dim))))

; A side's clock at the end of its strip at Y, where the board ends: K
; is (TEXT RUNNING? LOW?), or () for none.  It is drawn each frame over
; the still picture, which it is not part of: it changes every second.
; Running, it is light on dark ground; under ten seconds, red.
(def %low (list 214 84 72))

(def %draw-clock!
  (fn (_ g c y k)
    (unless (null? k)
      ((fn (_ text running low)
         (def w (+ 20 (%text-w g text 13 (lit mono))))
         (def x (- (+ %bx (* 8 %sq)) w))
         (%box! g c x (- y 4) w 30 6 (match ((not running) %button) (low %low) (#t %ink)))
         (%text! g c (+ x 10) (+ y 4) text 13 (lit mono) (match ((if running low #f) %ink) (running %bg) (low %low) (#t %ink))))
       (first k) (List ref 1 k) (List ref 2 k)))))

; --- the panel ----------------------------------------------------------------------
;
; The cards stand where the view says: the suggestions only while they are
; on, the coach's while it is on, the engine's only while its thinking is
; shown.  (SUGGEST ENGINE MOVES COACH), the top of each, -1 for a card not
; shown; the coach's stands under the suggestions.
(def %cards
  (fn (_ v)
    (def top (+ 96 104 12))
    (def s (if (%view-of v (lit suggesting)) top -1))
    (def c-top (if (< -1 s) (+ s 124) top))
    (def co (if (null? (%view-of v (lit coach))) -1 c-top))
    (def e-top (if (< -1 co) (+ co (%coach-height v) 12) c-top))
    (def e (if (if (null? (%view-of v (lit thinking))) (str=? (%view-of v (lit stats)) "") #f) -1 e-top))
    (list s e (if (< -1 e) (+ e 122) e-top) co)))

(def %card-titles (list "SUGGESTED" "ENGINE" "MOVES" "COACH"))
(def %card-heights (list 112 110 0 92))

; The coach's card shows up to %coach-shown lines, and is as high as the
; lines it has, one at least.
(def %coach-shown 7)
(def %coach-height
  (fn (_ v)
    ((fn (_ card) (+ 38 (* 18 (%max 1 (%min %coach-shown (if (null? card) 0 (List length (List ref 1 card))))))))
     (%view-of v (lit coach)))))

; The key of what is under the pointer, when it is a button's or a step
; button's in the panel, or "": none with a box shown.
(def %hover-key
  (fn (_ g v ui)
    ((fn (_ h) (if (if (null? h) #f (if (eq? (first h) (lit key)) (not (pair? (List ref 1 h))) #f)) (List ref 1 h) ""))
     (if (if (null? (%box-items v)) (%in-panel? g (Vector ref 0 ui) (Vector ref 1 ui)) #f) (gui-at g v (Vector ref 0 ui) (Vector ref 1 ui)) ()))))

; The picture of what changes least: the ground, the board and its frame,
; the bar's channel, the cards and their titles, the buttons.  It is drawn
; again only when what it shows changes: the side below, the cards shown,
; the button under the pointer, whether suggestions are on, whether the
; game can be stepped back or forward.
(def %chrome
  (fn (_ g v ui)
    (def view (%view-of v (lit view)))
    (def cards (%cards v))
    (def hover (%hover-key g v ui))
    (def back (< 0 (%view-of v (lit ply))))
    (def ahead (< -1 (%view-of v (lit review))))
    ; what m does now, said on its button: in a puzzle it shows the move,
    ; on your move the engine plays for you, else it stops thinking and moves
    (def m-label ((fn (_ m) (match ((eq? m (lit show)) "Show move") ((eq? m (lit play)) "Play for me") (#t "Move now"))) (%view-of v (lit m-does))))
    (def look (%view-of v (lit board)))
    (def coords (%view-of v (lit coords)))
    (def face (list view look coords))
    (def key (list face cards (%coach-height v) hover (%view-of v (lit suggesting)) back ahead m-label))
    (def c (Vector ref 8 g))
    (def button!
      (fn (_ x y w h label on hot live)
        (%panel! g c x y w h 5 (match (on %button-on) ((if hot live #f) %button-hot) (#t %button)))
        (%text! g c (+ x (int/ (- w (%text-w g label 10 15)) 2)) (+ y (int/ (- h 10) 2)) label 10 15 (match ((not live) %faint) (hot %ink) (#t %dim)))))
    (def buttons!
      (fn (_ clear)
        (List for-each
          (fn (_ i)
            (def bt (List ref i %buttons))
            (def xy (%button-xy g i))
            (when clear (%fill! g c (- (first xy) 1) (- (rest xy) 1) (+ (%button-w g) 2) (+ %button-h 2) %bg))
            (button! (first xy) (rest xy) (%button-w g) %button-h (if (equal? (List ref 1 bt) "m") m-label (first bt))
              (if (equal? (List ref 1 bt) "s") (%view-of v (lit suggesting)) #f) (equal? hover (List ref 1 bt)) #t))
          (List range 0 (List length %buttons)))
        ; the steps through the game
        (List for-each
          (fn (_ i)
            (def nb (List ref i %nav))
            (def xy (%nav-xy g (List ref 2 cards) i))
            (when clear (%fill! g c (- (first xy) 1) (- (rest xy) 1) (+ %nav-w 2) (+ %nav-h 2) %card))
            (button! (first xy) (rest xy) %nav-w %nav-h (first nb) #f (equal? hover (List ref 1 nb)) (if (< i 2) back ahead)))
          (List range 0 4))))
    ; the cards and their titles, as the panel lays them out
    (def cards!
      (fn (_)
        (%panel! g c %px 14 (%pw g) 70 6 %card)
        (%panel! g c %px 96 (%pw g) 104 6 %card)
        (%text! g c (+ %px 16) 110 "SCORE" 10 17 %dim)
        (%box! g c %score-x %score-y (%score-w g) 12 6 (list 20 20 24))
        (List for-each
          (fn (_ i)
            ((fn (_ y)
               (when (< -1 y)
                 (do (%panel! g c %px y (%pw g) (match ((= i 2) (- %buttons-y y 12)) ((= i 3) (%coach-height v)) (#t (List ref i %card-heights))) 6 %card)
                     (%text! g c (+ %px 16) (+ y 14) (List ref i %card-titles) 10 17 %dim))))
             (List ref i cards)))
          (List range 0 4))
        (buttons! #f)))
    (def was (Vector ref 9 g))
    (match
      ((equal? key was) ())
      ; only a button changed: the buttons alone are drawn again
      ((if (pair? was) (if (equal? face (first was)) (equal? cards (List ref 1 was)) #f) #f)
       (do (%in-panel! g (fn (_) (buttons! #t)))
           (Vector set! 9 key g)))
      (#t
       (do (%fill! g c 0 0 (%w g) (%h g) %bg)
          ((fn (_ frame)
             (match
               ((null? frame) (%box! g c (- %bx 6) (- %by 6) (+ 12 (* 8 %sq)) (+ 12 (* 8 %sq)) 8 (list 12 13 16)))
               ((%page? look) (%page! g c view coords frame))
               ; a bevel: a lit edge above and to the left of the frame, and the board set a little into it
               (#t
                 (do (%box! g c (- %bx 9) (- %by 9) (+ 17 (* 8 %sq)) (+ 17 (* 8 %sq)) 6 (List map (fn (_ v) (%min 255 (+ v 56))) frame))
                     (%box! g c (- %bx 8) (- %by 8) (+ 16 (* 8 %sq)) (+ 16 (* 8 %sq)) 6 frame)
                     (%box! g c (- %bx 2) (- %by 2) (+ 4 (* 8 %sq)) (+ 4 (* 8 %sq)) 2 (List map (fn (_ v) (int/ v 2)) frame))))))
           (List ref 3 (%material look)))
          ; a book names its squares outside the board, on the page
          (%copy! g c %bx %by (%board g view look (if (%page? look) #f coords)) 0 0 (* 8 %sq) (* 8 %sq))
          (%box! g c %bar-x %by %bar-w (* 8 %sq) 5 (list 40 40 46))
          (%in-panel! g cards!)
          (Vector set! 9 key g)
          (Heap collect))))
    c))

; NOTE beside a card's title TITLE at Y.
(def %note!
  (fn (_ g c y title note)
    (unless (str=? note "")
      ((fn (_ x) (%text! g c x (+ y 15) (%clip g note 9 14 (- (+ %px (%pw g)) x 16)) 9 14 %faint))
       (+ %px 28 (%text-w g title 10 17))))))

(def %score-colour
  (fn (_ text) (match ((str=? text "") %dim) ((= (char->int (str-byte-ref text 0)) 45) (list 214 140 120)) (#t %ink))))

(def %draw-panel!
  (fn (_ g c v ui)
    (def cards (%cards v))
    ; the game
    (def inner (- (%pw g) 32))
    (%text! g c (+ %px 16) 28 (%clip g (%view-of v (lit title)) 11 16 inner) 11 16 %ink)
    (def msg (%view-of v (lit msg-window)))
    (def over (%view-of v (lit over)))
    (def mover ((fn (_ s) (if (List ref 2 (first s)) (first s) (if (List ref 2 (List ref 1 s)) (List ref 1 s) ()))) (%view-of v (lit strips))))
    (match
      ((not (str=? msg "")) (%text! g c (+ %px 16) 54 (%clip g msg 10 14 inner) 10 14 %amber))
      ((not (null? over)) (%text! g c (+ %px 16) 54 (%clip g over 10 14 inner) 10 14 %amber))
      ((not (null? mover)) (%text! g c (+ %px 16) 54 (Str8 append (first mover) " to move") 10 14 %green))
      (#t ()))
    ; the score
    (%note! g c 96 "SCORE" (%view-of v (lit standing)))
    (def score (%view-of v (lit score)))
    (%text! g c (+ %px 16) 136 (if (str=? score "") "--" score) 26 16 (%score-colour score))
    (%text! g c (+ %px 16) 174 (%clip g (%view-of v (lit detail)) 9 14 inner) 9 14 %faint)
    ; the suggestions
    (def sy (first cards))
    (when (< -1 sy)
      (do (%note! g c sy "SUGGESTED" (%view-of v (lit suggest-status)))
          (def rows (%view-of v (lit suggested)))
          (List for-each
            (fn (_ i)
              (def row (List ref i rows))
              (def y (+ sy 36 (* i 24)))
              (when (= i 0) (%tint! g c (+ %px 8) (- y 6) (- (%pw g) 16) 24 (list 255 255 255 14)))
              (%text! g c (+ %px 16) y (io-display-to-str (+ i 1)) 10 15 %faint)
              (%text! g c (+ %px 36) y (first row) 11 17 (if (= i 0) %blue %ink))
              (%text! g c (+ %px 112) y (List ref 1 row) 10 15 (%score-colour (List ref 1 row)))
              (%text! g c (+ %px 180) (+ y 1) (%clip g (List ref 2 row) 9 14 (- (%pw g) 196)) 9 14 %dim))
            (List range 0 (%min 3 (List length rows))))))
    ; the coach
    (def cy (List ref 3 cards))
    (when (< -1 cy)
      (do (def card (%view-of v (lit coach)))
          (%note! g c cy "COACH" (first card))
          (List for-each
            (fn (_ i) (%text! g c (+ %px 16) (+ cy 36 (* i 18)) (%clip g (List ref i (List ref 1 card)) 9 14 inner) 9 14 (if (= i 0) %ink %dim)))
            (List range 0 (%min %coach-shown (List length (List ref 1 card)))))))
    ; the engine's thinking
    (def ey (List ref 1 cards))
    (when (< -1 ey)
      (do (%note! g c ey "ENGINE" (%view-of v (lit stats)))
          (def thinking (%view-of v (lit thinking)))
          (List for-each
            (fn (_ i) (%text! g c (+ %px 16) (+ ey 36 (* i 18)) (%clip g (Str8 trim (List ref i thinking)) 9 14 inner) 9 14 (if (= i 0) %ink %faint)))
            (List range 0 (%min 4 (List length thinking))))))
    ; the moves
    (def my (List ref 2 cards))
    (def layout (%moves-at v my))
    (def b (first layout))
    (def from (List ref 1 layout))
    (def shown (List ref 2 layout))
    (def ply (%view-of v (lit ply)))
    (def rows (%view-of v (lit rows)))
    (List for-each
      (fn (_ i)
        (def r (List ref i shown))
        (def y (+ b (* i 22)))
        (when (= 0 (int% (+ i from) 2)) (%tint! g c (+ %px 8) (- y 6) (- (%pw g) 16) 22 (list 255 255 255 6)))
        (%text! g c (+ %px 18) y (Str8 append (io-display-to-str (first r)) ".") 10 15 %faint)
        (List for-each
          (fn (_ k)
            (def m (List ref k r))
            (def x (%move-x k))
            (when (if (< 0 (rest m)) (= (rest m) ply) #f) (%tint! g c (- x 8) (- y 5) 100 21 (list 70 98 150)))
            (%text! g c x y (first m) 10 15 %ink))
          (list 1 2)))
      (List range 0 (List length shown)))
    (when (null? rows) (%text! g c (+ %px 18) b "No moves yet." 10 14 %faint))))

; The promotion picker: the board dimmed, the pieces offered on tiles.
(def %draw-promo!
  (fn (_ g c v)
    (def choices (%view-of v (lit promo)))
    (unless (null? choices)
      (do (%tint! g c %bx %by (* 8 %sq) (* 8 %sq) (list 0 0 0 130))
          (def side (pos-side (%view-of v (lit pos))))
          (List for-each
            (fn (_ ch)
              ((fn (_ xy)
                 (%box! g c (+ 3 (first xy)) (+ 3 (rest xy)) (- %sq 6) (- %sq 6) 12 (list 240 236 226))
                 (%blend! g c (first xy) (rest xy) (Vector ref (+ side (rest ch)) (Vector ref 3 g)) 0 0 %sq %sq))
               (%sq-xy (%view-of v (lit view)) (first ch))))
            choices)))))

; A box's row is set as the terminal sets it, in columns of characters:
; a run of two spaces or more that does not follow a full stop begins a
; cell at its character's column, a column the width of a digit.  The
; cells of TEXT: ((COLUMN . TEXT) ...).
(def %cells
  (fn (_ text)
    (def n (str-byte-len text))
    (def b (fn (_ i) (char->int (str-byte-ref text i))))
    (def next (fn (_ i col) (if (if (< 127 (b i)) (< (b i) 192) #f) col (+ col 1))))
    ; byte I, COL the column the next character takes, the cell begun at
    ; byte FROM in column AT, SP the spaces just passed
    ((fn (self i col from at sp acc)
       (def close (fn (_ end) (if (< from end) (pair (pair at (Str8 slice from end text)) acc) acc)))
       (match
         ((not (< i n)) (List reverse (close (- n sp))))
         ((= (b i) 32) (self (+ i 1) (+ col 1) from at (+ sp 1) acc))
         ((if (< 1 sp) (if (< from (- i sp)) (not (= (b (- i (+ sp 1))) 46)) #f) #f)
          (self (+ i 1) (next i col) i col 0 (close (- i sp))))
         (#t (self (+ i 1) (next i col) from at 0 acc))))
     0 0 0 0 0 ())))

; A column's width, in 256ths of a pixel of the picture.
(def %col-w (fn (_ g) (int/ (Face width (%face g 14) "0" (%em g 10 14)) (%k g))))

(def %row-w
  (fn (_ g text)
    ((fn (_ cs) (if (null? cs) 0 ((fn (_ l) (+ (int/ (* (first l) (%col-w g)) 256) (%text-w g (rest l) 10 14))) (List last cs))))
     (%cells text))))

; Row TEXT drawn at X Y in COLOUR, its cells in their columns.
(def %row!
  (fn (_ g c x y text colour)
    (def w (%col-w g))
    (List for-each (fn (_ cell) (%text! g c (+ x (int/ (* (first cell) w) 256)) y (rest cell) 10 14 colour)) (%cells text))))

; Row I of the box of ITEMS, the key HOT lit: its band when it is the
; row's, a pill when it is the pill's.
(def %draw-row!
  (fn (_ g c items i hot)
    (def layout (%box-layout g items))
    (def b (first layout))
    (def it (List ref i items))
    (def pills (List ref 3 it))
    (def row-key (List ref 2 it))
    (when (if (null? row-key) #f (equal? row-key hot))
      ((fn (_ r) (%box! g c (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r) 6 (list 58 64 78))) (List ref i (List ref 1 layout))))
    (%row! g c (+ (first b) 32) (+ (List ref 1 b) 26 (* i %row-h)) (List ref 1 it) (if (if (null? row-key) (null? pills) #f) %dim %ink))
    (List for-each
      (fn (_ j)
        (def p (List ref j pills))
        (def r (List ref j (List ref i (List ref 2 layout))))
        (def on (List ref 2 p))
        (def over (equal? (List ref 1 p) hot))
        (%box! g c (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r) 8 (match (on (list 58 86 136)) (over (list 70 77 94)) (#t (list 54 59 72))))
        (%text! g c (+ (first r) 9) (+ (List ref 1 r) 5) (first p) 10 15 (if (if on #t over) %ink %dim)))
      (List range 0 (List length pills)))))

; The box of ITEMS (see %box-items) in the middle of the picture, over
; the rest dimmed: drawn into the still picture.
(def %draw-box!
  (fn (_ g c items)
    (def b (first (%box-layout g items)))
    (%tint! g c 0 0 (%w g) (%h g) (list 0 0 0 120))
    (%box! g c (first b) (List ref 1 b) (List ref 2 b) (List ref 3 b) 14 (list 40 44 54))
    (List for-each (fn (_ i) (%draw-row! g c items i ())) (List range 0 (List length items)))))

; The row of the box under the pointer at UI drawn again, lit, each frame.
(def %draw-box-hot!
  (fn (_ g c items ui)
    (def x (Vector ref 0 ui))
    (def y (Vector ref 1 ui))
    (def hit (%box-hit g items x y))
    (when (eq? (first hit) (lit key))
      ((fn (_ i) (unless (null? i) (%draw-row! g c items i (List ref 1 hit)))) (%rect-at (List ref 1 (%box-layout g items)) x y)))))

; --- the cards over the board -------------------------------------------------------
;
; A card over the board: the start, a game's end, a puzzle finished.
; Each is (ART TITLE FACTS BUTTONS): ART the owl or the pieces drawn at
; the top, a list of pieces; TITLE and FACTS its lines, FACTS "" for
; none; BUTTONS each (LABEL KEY).  The start is shown when the view has
; an intro, the line under the title, which only a window adds.

(def %intro-buttons (list (list "Play" "play") (list "Puzzles" "z")))
(def %over-buttons (list (list "New game" "n") (list "Take back" "u")))
(def %solved-buttons (list (list "Next puzzle" "z") (list "Leave" "n")))

(def %moves-text
  (fn (_ ply)
    ((fn (_ n) (Str8 append (io-display-to-str n) (if (= n 1) " move" " moves"))) (int/ (+ ply 1) 2))))

(def %card-of
  (fn (_ v)
    (def intro (%view-of v (lit intro)))
    (def solved (%view-of v (lit solved)))
    (def over (%view-of v (lit over)))
    (def result (%view-of v (lit result)))
    (def side (%view-of v (lit view)))
    (match ((not (null? (%view-of v (lit promo)))) ())
           ((not (null? intro)) (list (lit owl) "x-chess" intro %intro-buttons))
           ((not (null? solved)) (list (list (+ side PAWN) (+ side QUEEN)) (first solved) (List ref 1 solved) %solved-buttons))
           ((null? over) ())
           (#t (list (match ((str=? result "1-0") (list KING)) ((str=? result "0-1") (list (+ 8 KING))) (#t (list KING (+ 8 KING))))
                     over (%moves-text (%view-of v (lit ply))) %over-buttons)))))

; Bitwise, x's owl, set in Roboto Mono, x-chess's kings on its belly: its
; rows, each glyph's part: i ink, e an eye, k a king.
(def %owl-rows (list "., .," "{O,O}" "(K k)" " \" \""))
(def %owl-parts (list "ii ii" "ieiei" "ikiki" " i i "))
(def %owl-h 28)
(def %owl-eye (list 81 185 49))

; The owl's column and row, in pixels of the frame.
(def %owl-col (fn (_ g) (%text-w g "M" %owl-h (lit mono))))
(def %owl-line
  (fn (_ g)
    ((fn (_ m) (int/ (* %owl-h (+ (first m) (List ref 1 m) (List ref 2 m))) (List ref 3 m))) (Face metrics (%face g (lit mono)) 1))))

; A piece of the cards', S pixels of the frame: made once each, kept in
; G's slot %card-pieces.
(def %card-pieces 25)
(def %card-piece
  (fn (_ g pc s)
    (def key (pair pc s))
    ((fn (_ hit)
       (if (not (null? hit)) (rest hit)
         ((fn (_ sp) (Vector set! %card-pieces (pair (pair key sp) (Vector ref %card-pieces g)) g) sp)
          (%sprite pc (* s (%k g))))))
     (List find (fn (_ e) (equal? (first e) key)) (Vector ref %card-pieces g)))))

(def %owl!
  (fn (_ g c x y)
    (def col (%owl-col g))
    (def line (%owl-line g))
    (List for-each
      (fn (_ r)
        (def row (List ref r %owl-rows))
        (def parts (List ref r %owl-parts))
        (def top (+ y (* r line)))
        (List for-each
          (fn (_ i)
            (def part (Str8 slice i (+ i 1) parts))
            (def at (+ x (* i col)))
            (match ((str=? part "i") (%text! g c at top (Str8 slice i (+ i 1) row) %owl-h (lit mono) %ink))
                   ((str=? part "e") (%text! g c at top "O" %owl-h (lit mono) %owl-eye))
                   ((str=? part "k")
                     ((fn (_ pc s) (%blend! g c (+ at (int/ (- col s) 2)) (- (+ top %owl-h 3) s) (%card-piece g pc s) 0 0 s s))
                      (if (str=? (Str8 slice i (+ i 1) row) "K") KING (+ 8 KING)) (+ %owl-h 10)))
                   (#t ())))
          (List range 0 5)))
      (List range 0 4))))

(def %art-h (fn (_ g art) (if (eq? art (lit owl)) (* 4 (%owl-line g)) 52)))
(def %title-h (fn (_ art) (if (eq? art (lit owl)) 24 16)))

; Where CARD stands: (X Y W H), in the middle of the board.
(def %card-at
  (fn (_ g card)
    (def art (first card))
    (def facts (List ref 2 card))
    (def w (%max 360 (+ 64 (%max (%text-w g (List ref 1 card) (%title-h art) 17) (%text-w g facts 12 15)))))
    (def h (+ 26 (%art-h g art) 18 (%title-h art) (if (str=? facts "") 0 24) 26 %button-h 24))
    (list (+ %bx (int/ (- (* 8 %sq) w) 2)) (+ %by (int/ (- (* 8 %sq) h) 2)) w h)))

(def %card-button
  (fn (_ o n i)
    (def bw 124)
    (def gap 12)
    (def left (+ (first o) (int/ (- (List ref 2 o) (- (* n (+ bw gap)) gap)) 2)))
    (list (+ left (* i (+ bw gap))) (- (+ (List ref 1 o) (List ref 3 o)) 24 %button-h) bw %button-h)))

; The key of the card's button at X Y, or ().
(def %card-hit
  (fn (_ g v x y)
    (def card (if (null? v) () (%card-of v)))
    (if (null? card) ()
      ((fn (_ o bs)
         ((fn (_ i) (if (null? i) () (List ref 1 (List ref i bs))))
          (%index-at (List length bs) (fn (_ i) (%card-button o (List length bs) i)) x y)))
       (%card-at g card) (List ref 3 card)))))

(def %draw-card!
  (fn (_ g c v hot)
    (def card (%card-of v))
    (def art (first card))
    (def o (%card-at g card))
    (def x (first o))
    (def y (List ref 1 o))
    (def w (List ref 2 o))
    (def mid (+ x (int/ w 2)))
    (def centred! (fn (_ top text h weight colour) (%text! g c (- mid (int/ (%text-w g text h weight) 2)) top text h weight colour)))
    ; the start dims the board behind it
    (when (eq? art (lit owl)) (%tint! g c %bx %by (* 8 %sq) (* 8 %sq) (list 0 0 0 120)))
    (%panel! g c x y w (List ref 3 o) 8 %card)
    (if (eq? art (lit owl))
      (%owl! g c (- mid (int/ (* 5 (%owl-col g)) 2)) (+ y 26))
      ((fn (_ n s gap)
         (List for-each
           (fn (_ i) (%blend! g c (+ (- mid (int/ (- (* n (+ s gap)) gap) 2)) (* i (+ s gap))) (+ y 26) (%card-piece g (List ref i art) s) 0 0 s s))
           (List range 0 n)))
       (List length art) 52 6))
    (def ty (+ y 26 (%art-h g art) 18))
    (centred! ty (List ref 1 card) (%title-h art) 17 %ink)
    (unless (str=? (List ref 2 card) "") (centred! (+ ty (%title-h art) 12) (List ref 2 card) 12 15 %dim))
    (List for-each (fn (_ i) (%draw-card-button! g c card o i hot)) (List range 0 (List length (List ref 3 card))))))

(def %draw-card-button!
  (fn (_ g c card o i hot)
    (def bs (List ref 3 card))
    (def bt (List ref i bs))
    (def r (%card-button o (List length bs) i))
    (def live (equal? hot (List ref 1 bt)))
    (%panel! g c (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r) 5 (match ((= i 0) (if live (List map (fn (_ v) (%min 255 (+ v 14))) %button-on) %button-on)) (live %button-hot) (#t %button)))
    (%text! g c (+ (first r) (int/ (- (List ref 2 r) (%text-w g (first bt) 11 15)) 2)) (+ (List ref 1 r) 10) (first bt) 11 15 (if (if live #t (= i 0)) %ink %dim))))

; Whether a card is shown, and whether it is in the still picture: it is
; when no piece slides, which a frame draws over the board and so under
; the card.
(def %card-shown? (fn (_ v) (not (null? (%card-of v)))))
(def %card-still? (fn (_ v ui) (if (%card-shown? v) (if (null? (%box-items v)) (null? (Vector ref 3 ui)) #f) #f)))

; The card's button under the pointer at UI lit over the card in the
; still picture.
(def %draw-card-hot!
  (fn (_ g c v ui)
    ((fn (_ hot)
       (unless (null? hot)
         ((fn (_ card o)
            (List for-each (fn (_ i) (when (equal? hot (List ref 1 (List ref i (List ref 3 card)))) (%draw-card-button! g c card o i hot)))
              (List range 0 (List length (List ref 3 card)))))
          (%card-of v) (%card-at g (%card-of v)))))
     (%card-hit g v (Vector ref 0 ui) (Vector ref 1 ui)))))

; A move or a command being typed, at the board's foot.
(def %draw-input!
  (fn (_ g c v)
    (def cmd (%view-of v (lit command)))
    (def input (%view-of v (lit input)))
    (def text (match ((not (null? cmd)) (Str8 append ":" cmd "|"))
                     ((not (str=? input "")) (Str8 append "Move: " input "|   Enter plays it, Esc clears"))
                     (#t "")))
    (unless (str=? text "")
      ((fn (_ w)
         (%box! g c (+ %bx (int/ (- (* 8 %sq) w) 2)) (- (+ %by (* 8 %sq)) 60) w 40 12 (list 28 31 38 240))
         (%text! g c (+ %bx (int/ (- (* 8 %sq) w) 2) 20) (- (+ %by (* 8 %sq)) 46) text 12 16 %ink))
       (+ 40 (%text-w g text 12 16))))))

; The square under the pointer a dragged piece would be let go on, or -1.
(def %drop
  (fn (_ g v ui)
    (def hit (if (< -1 (Vector ref 2 ui)) (gui-at g v (Vector ref 0 ui) (Vector ref 1 ui)) ()))
    (if (if (null? hit) #f (if (eq? (first hit) (lit square)) (List includes? (List ref 1 hit) (%view-of v (lit targets))) #f))
      (List ref 1 hit)
      -1)))

; The picture as it stands between moves: the chrome, the strips, the
; board with its marks and the pieces at rest, the panel.  It is drawn
; again only when what it shows changes; a frame copies it and draws
; what moves over it.  The key is the position's hash, the squares of a
; piece dragged, its drop and a piece sliding, and the rest of the view
; but the share the bar eases to.
(def %still
  (fn (_ g v ui)
    (def p (%view-of v (lit pos)))
    (def anim (Vector ref 3 ui))
    (def drop (%drop g v ui))
    (def chrome (%chrome g v ui))
    (def key (list (Vector ref 9 g) (pos-hash-lo p) (pos-hash-hi p) (Vector ref 2 ui) drop (if (null? anim) -1 (first anim))
                   (List filter (fn (_ e) (not (List includes? (first e) (list (lit pos) (lit share) (lit clocks))))) v)))
    (def c (Vector ref 15 g))
    (unless (equal? key (Vector ref 16 g))
      (do (%copy! g c 0 0 chrome 0 0 (%w g) (%h g))
          (def strips (%view-of v (lit strips)))
          (%draw-strip! g c 16 (first strips))
          (%draw-strip! g c (+ %by (* 8 %sq) 14 (if (%page? (%view-of v (lit board))) %page-foot 0)) (List ref 1 strips))
          (%draw-board! g c v ui drop)
          (%in-panel! g (fn (_) (%draw-panel! g c v ui)))
          ((fn (_ items) (unless (null? items) (%draw-box! g c items))) (%box-items v))
          (when (%card-still? v ui) (%draw-card! g c v ()))
          (Vector set! 16 key g)))
    c))

; The move in the list under the pointer at UI lit, when no box is shown.
(def %draw-move-hover!
  (fn (_ g c v ui)
    ((fn (_ m) (unless (null? m) (%tint! g c (- (%move-x (List ref 1 m)) 8) (+ (List ref 3 m) (* (first m) 22) -5) 100 21 (list 255 255 255 28))))
     (if (%in-panel? g (Vector ref 0 ui) (Vector ref 1 ui)) (%move-under g v (%panel-x g (Vector ref 0 ui)) (%panel-y g (Vector ref 1 ui))) ()))))

; --- tips ---------------------------------------------------------------------------
;
; A line on what is under the pointer once it has rested there half a
; second (the window keeps the time): a button, a pill of a box, a card's
; title, the score's bars or a clock.  What a key does is said with the
; key, so a tip teaches it.

(def %tips
  (list (list "n" "A new game") (list "u" "Take back your last move")
        (list (lit menu) "Every command, a box for each part")
        (list "i" "A hint: the idea, then the piece, then the move")
        (list "s" "The engine's best moves for you, on or off")
        (list "z" "Puzzles: choose a theme and a rating")
        (list "?" "Help: moving, the panel, the coach, puzzles, the keys")
        (list "[" "Back a move") (list "]" "Forward a move")
        (list (lit home) "The game's start") (list (lit end) "The last move, and back to play")
        (list "<" "The page before") (list ">" "The next page")
        (list "-" "The music softer") (list "+" "The music louder")))

(def %card-tips
  (list "The engine's best moves for you, best first, with what follows"
        "What the engine is thinking: how deep, how fast, its lines"
        "The game's moves: click one to look back at it"
        "What your last move did, and any threat against you"))

; KEY as a tip names it, or () for a key that is not one to press.
(def %key-name
  (fn (_ k)
    (match ((str? k) k) ((eq? k (lit menu)) "Esc") ((eq? k (lit escape)) "Esc")
           ((eq? k (lit home)) "Home") ((eq? k (lit end)) "End") (#t ()))))

(def %with-key
  (fn (_ text k) ((fn (_ n) (if (null? n) text (Str8 append text "  (key " n ")"))) (%key-name k))))

; The tip for the button or step button of KEY, or ().
(def %key-tip
  (fn (_ v k)
    (def m (%view-of v (lit m-does)))
    (def t (if (equal? k "m")
             (list "m" (match ((eq? m (lit show)) "Show the puzzle's move") ((eq? m (lit play)) "The engine plays your move for you")
                              (#t "The engine stops thinking and moves")))
             (List find (fn (_ t) (equal? (first t) k)) %tips)))
    (if (null? t) () (%with-key (List ref 1 t) k))))

; The tip for a pill of the box of ITEMS at X Y, or ().
(def %pill-tip
  (fn (_ g items x y)
    (def layout (%box-layout g items))
    (def i (%rect-at (List ref 1 layout) x y))
    (def j (if (null? i) () (%rect-at (List ref i (List ref 2 layout)) x y)))
    (if (null? j) ()
      ((fn (_ it p)
         ((fn (_ own)
            (match ((not (null? own)) own)
                   ((equal? (first p) (List ref 1 p)) (%with-key (List ref 1 it) (List ref 1 p)))
                   (#t (%with-key (Str8 append (List ref 1 it) ": " (first p)) (List ref 1 p)))))
          (if (List any? (fn (_ k) (equal? (List ref 1 p) k)) (list "<" ">" "-" "+")) (%key-tip () (List ref 1 p)) ())))
       (List ref i items) (List ref j (List ref 3 (List ref i items)))))))

; The tip for a clock at X Y, or ().
(def %clock-tip
  (fn (_ g v x y)
    (def cs (%view-of v (lit clocks)))
    (def strips (%view-of v (lit strips)))
    (def at
      (fn (_ k cy)
        (if (null? k) #f
          ((fn (_ w) (%in? x y (- (+ %bx (* 8 %sq)) w) (- cy 4) w 30)) (+ 20 (%text-w g (first k) 13 (lit mono)))))))
    (def said (fn (_ s) ((fn (_ who) (Str8 append who "'s time left: it runs on " who "'s move")) (if (= (List ref 1 s) 0) "White" "Black"))))
    (match ((null? cs) ())
           ((at (first cs) 16) (said (first strips)))
           ((at (List ref 1 cs) (+ %by (* 8 %sq) 14)) (said (List ref 1 strips)))
           (#t ()))))

; The tip for what is at X Y of the picture G drew V on, or ().
(def gui-tip
  (fn (_ g v x y)
    (def items (%box-items v))
    ; the cards' titles and the score's bar as the panel lays them out
    (def px (%panel-x g x))
    (def py (%panel-y g y))
    (def title (fn (_ ty text) (%in? px py (+ %px 12) (+ ty 8) (+ 8 (%text-w g text 10 17)) 24)))
    (def cards (if (null? v) () (%cards v)))
    (def card (fn (_) (List find (fn (_ i) (if (< -1 (List ref i cards)) (title (List ref i cards) (List ref i %card-titles)) #f)) (list 0 1 2 3))))
    (def hit (fn (_) (gui-at g v x y)))
    (match
      ((null? v) ())
      ((not (null? items)) (%pill-tip g items x y))
      ((not (null? (%view-of v (lit intro)))) ())
      ((not (null? (%card-of v))) ())
      ((title 96 "SCORE") "Who stands better, by the engine, in pawns: + is good for White")
      ((if (%in? px py %score-x (- %score-y 4) (%score-w g) 20) #t (%in? x y (- %bar-x 4) %by (+ %bar-w 8) (* 8 %sq)))
        "White's share of the game, by the engine's score: half is level")
      ((not (null? (card))) (List ref (card) %card-tips))
      ((not (null? (%clock-tip g v x y))) (%clock-tip g v x y))
      (#t ((fn (_ h) (if (if (null? h) #f (if (eq? (first h) (lit key)) (not (pair? (List ref 1 h))) #f)) (%key-tip v (List ref 1 h)) ()))
           (hit))))))

; TIP by the pointer at X Y, kept within the picture.
(def %draw-tip!
  (fn (_ g c x y tip)
    (def w (+ 24 (%text-w g tip 10 14)))
    (def h 28)
    (def tx (%max 6 (%min (- (%w g) w 6) (+ x 12))))
    (def ty (if (< (- (%h g) 6) (+ y 22 h)) (- y h 10) (+ y 22)))
    (%box! g c (- tx 1) (- ty 1) (+ w 2) (+ h 2) 7 (list 96 104 120))
    (%box! g c tx ty w h 6 (list 30 33 40))
    (%text! g c (+ tx 12) (+ ty 9) tip 10 14 %ink)))

; Draw view V (tui-view's) on G's canvas.  UI is the window's Vector: 0 1
; the pointer's X Y, 2 the square of a piece being dragged or -1, 3 a move
; sliding, (TO FROM PROGRESS) with progress in thousandths, or (); and
; when it has them, 6 whether the tip under the pointer is shown (5 and
; 7 are the window's, for timing it).  Answers whether the picture is still moving, so that another frame is
; wanted.
(def gui-draw!
  (fn (_ g v ui)
    (def c (Vector ref 2 g))
    (def items (%box-items v))
    (def drawn (Vector ref %marks g))
    (Vector set! %marks #f g)
    (def s (%still g v ui))
    ; the still as it was, only what the last frame drew over it put back
    (if (if (eq? drawn #f) #f (same? (Vector ref 16 g) (Vector ref %whole g)))
      (List for-each (fn (_ r) (Canvas copy! c (first r) (List ref 1 r) s (first r) (List ref 1 r) (List ref 2 r) (List ref 3 r))) drawn)
      (do (%copy! g c 0 0 s 0 0 (%w g) (%h g))
          (Vector set! %whole (Vector ref 16 g) g)))
    (Vector set! %marks () g)
    ((fn (_ cs) (unless (null? cs) (do (%draw-clock! g c 16 (first cs)) (%draw-clock! g c (+ %by (* 8 %sq) 14) (List ref 1 cs)))))
     (%view-of v (lit clocks)))
    (def moving (%draw-bar! g c v))
    (%in-panel! g (fn (_) (%draw-score-bar! g c)))
    (if (null? items)
      (do (%draw-moving! g c v ui)
          (%in-panel! g (fn (_) (%draw-move-hover! g c v ui)))
          (%draw-promo! g c v)
          (if (%card-still? v ui) (%draw-card-hot! g c v ui)
            (when (%card-shown? v) (%draw-card! g c v (%card-hit g v (Vector ref 0 ui) (Vector ref 1 ui)))))
          (%draw-input! g c v))
      ; a box shown is in the still picture, its row under the pointer lit
      (do (%tint! g c %bar-x %by %bar-w (* 8 %sq) (list 0 0 0 120))
          (%in-panel! g (fn (_) (%tint! g c %score-x (- %score-y 4) (%score-w g) 20 (list 0 0 0 120))))
          (%draw-box-hot! g c items ui)))
    (when (if (< 6 (Vector length ui)) (if (Vector ref 6 ui) (= -1 (Vector ref 2 ui)) #f) #f)
      ((fn (_ tip) (unless (null? tip) (%draw-tip! g c (Vector ref 0 ui) (Vector ref 1 ui) tip)))
       (gui-tip g v (Vector ref 0 ui) (Vector ref 1 ui))))
    moving))

(provide chess/gui gui-make gui-draw! gui-at gui-tip gui-canvas gui-width gui-height gui-square gui-scale)
