; svg.x -- the paths of an SVG drawing, as outlines to fill.
;
; An SVG file's <path> elements, each its fill and its outline (the d
; attribute: moves, lines, cubic and quadratic Béziers and circular arcs,
; absolute or relative).  Curves are cut into straight pieces, so an
; outline comes out as contours, each a list of points (X . Y) in
; hundredths of the drawing's units.  A drawing's paths are filled by the
; even-odd rule; Shape fills by the non-zero one, so each contour is turned
; to run against the one it sits inside, which makes the two rules agree.
;
; Read for the pieces x-chess prints (lib/chess/pieces), so only what they
; use: no transforms, no elliptical or turned arcs, no exponents.

(module chess/svg)

(import x/sys/file)
(import x/sys/gc)
(import x/core/doors str-byte-ref str-byte-len int/ int%)

(def %min (fn (_ a b) (if (< a b) a b)))
(def %max (fn (_ a b) (if (< a b) b a)))
(def %abs (fn (_ a) (if (< a 0) (- 0 a) a)))
(def %digit? (fn (_ b) (if (< 47 b) (< b 58) #f)))
(def %space? (fn (_ b) (match ((= b 32) #t) ((= b 44) #t) ((= b 10) #t) ((= b 13) #t) ((= b 9) #t) (#t #f))))

; The square root of N rounded down.
(def %isqrt
  (fn (_ n)
    (if (< n 2) n
      ((fn (self x) ((fn (_ y) (if (< y x) (self y) x)) (int/ (+ x (int/ n x)) 2))) n))))

; I past the separators in D from I.
(def %skip
  (fn (self d i) (if (if (< i (str-byte-len d)) (%space? (str-byte-ref d i)) #f) (self d (+ i 1)) i)))

; (VALUE . NEXT): the number at I in D in hundredths, the third decimal
; rounding the second.
(def %number
  (fn (_ d i)
    (def n (str-byte-len d))
    (def at (%skip d i))
    (def sign (if (< at n) (str-byte-ref d at) 0))
    (def from (if (if (= sign 45) #t (= sign 43)) (+ at 1) at))
    (def whole (fn (self i v) (if (if (< i n) (%digit? (str-byte-ref d i)) #f) (self (+ i 1) (+ (* v 10) (- (str-byte-ref d i) 48))) (pair v i))))
    (def frac
      (fn (self i k v)
        (if (if (< i n) (%digit? (str-byte-ref d i)) #f)
          (self (+ i 1) (+ k 1) (if (< k 3) (+ (* v 10) (- (str-byte-ref d i) 48)) v))
          (pair (* v (List ref (%min k 3) (list 1 100 10 1))) i))))
    (def w (whole from 0))
    (def f (if (if (< (rest w) n) (= (str-byte-ref d (rest w)) 46) #f) (frac (+ (rest w) 1) 0 0) (pair 0 (rest w))))
    (def v (+ (* 100 (first w)) (int/ (+ (first f) 5) 10)))
    (pair (if (= sign 45) (- 0 v) v) (rest f))))

; (FLAG . NEXT): an arc's flag at I, one digit, 0 or 1.
(def %flag
  (fn (_ d i) ((fn (_ at) (pair (= (str-byte-ref d at) 49) (+ at 1))) (%skip d i))))

; Steps a cubic or an arc is cut into.
(def %steps 12)

; The points after (X0 . Y0) of the cubic to (X3 . Y3) by its controls.
(def %cubic
  (fn (_ x0 y0 x1 y1 x2 y2 x3 y3)
    (def n %steps)
    (def at
      (fn (_ a b c e i)
        (def j (- n i))
        (int/ (+ (* j j j a) (* 3 j j i b) (* 3 j i i c) (* i i i e)) (* n n n))))
    (List map (fn (_ i) (pair (at x0 x1 x2 x3 i) (at y0 y1 y2 y3 i))) (List range 1 (+ n 1)))))

; The points after (X0 . Y0) of the arc of radius R to (X1 . Y1), the
; LARGE one of the two or not, turning the way SWEEP says: halved again
; and again, each half's middle out from its chord's by the arc's height
; over it, so no rounding of a centre far off pulls a middle past an end.
(def %arc
  (fn (_ x0 y0 r large sweep x1 y1)
    (def half
      (fn (self ax ay bx by k big)
        (def px (if sweep (- by ay) (- ay by)))
        (def py (if sweep (- ax bx) (- bx ax)))
        (def len (%isqrt (+ (* px px) (* py py))))
        (if (if big #f (if (= k 0) #t (< len 150))) (list (pair bx by))
          ((fn (_ rr)
             (def h (%isqrt (- (* rr rr) (int/ (* len len) 4))))
             (def rise (if big (+ rr h) (- rr h)))
             ((fn (_ mx my) (List append (self ax ay mx my (- k 1) #f) (self mx my bx by (- k 1) #f)))
              (+ (int/ (+ ax bx) 2) (int/ (* rise px) len)) (+ (int/ (+ ay by) 2) (int/ (* rise py) len))))
           (%max r (int/ (+ len 1) 2))))))
    (if (if (= x0 x1) (= y0 y1) #f) (list (pair x1 y1)) (half x0 y0 x1 y1 5 large))))

; The contours of the outline D.
(def %contours
  (fn (_ d)
    (def n (str-byte-len d))
    (def num (fn (_ i) (%number d i)))
    ; state: (I CMD X Y SX SY CX CY CONTOUR CONTOURS), CX CY the control
    ; point a smooth curve reflects
    (def close (fn (_ c cs) (if (< (List length c) 3) cs (pair (List reverse c) cs))))
    (def go
      (fn (self i cmd x y sx sy cx cy c cs)
        (def at (%skip d i))
        (if (< at n)
          ((fn (_ b)
             (if (if (< 64 b) (if (not (= b 101)) (not (= b 69)) #f) #f)
               (if (if (= b 90) #t (= b 122))
                 (self (+ at 1) b sx sy sx sy sx sy () (close c cs))
                 (self (+ at 1) b x y sx sy cx cy c cs))
               (do
                 (def rel (< 96 cmd))
                 (def k (if rel (- cmd 32) cmd))
                 (def ox (if rel x 0))
                 (def oy (if rel y 0))
                 (match
                   ((= k 77)
                    ((fn (_ a)
                       ((fn (_ b2)
                          (def nx (+ ox (first a)))
                          (def ny (+ oy (first b2)))
                          (self (rest b2) (if rel 108 76) nx ny nx ny nx ny (list (pair nx ny)) (close c cs)))
                        (num (rest a))))
                     (num at)))
                   ((= k 76)
                    ((fn (_ a)
                       ((fn (_ b2)
                          (def nx (+ ox (first a)))
                          (def ny (+ oy (first b2)))
                          (self (rest b2) cmd nx ny sx sy nx ny (pair (pair nx ny) c) cs))
                        (num (rest a))))
                     (num at)))
                   ((= k 72)
                    ((fn (_ a) ((fn (_ nx) (self (rest a) cmd nx y sx sy nx y (pair (pair nx y) c) cs)) (+ ox (first a)))) (num at)))
                   ((= k 86)
                    ((fn (_ a) ((fn (_ ny) (self (rest a) cmd x ny sx sy x ny (pair (pair x ny) c) cs)) (+ oy (first a)))) (num at)))
                   ((if (= k 67) #t (= k 83))
                    (do
                      (def smooth (= k 83))
                      (def p1 (if smooth () (num at)))
                      (def p2 (if smooth () (num (rest p1))))
                      (def x1 (if smooth (- (* 2 x) cx) (+ ox (first p1))))
                      (def y1 (if smooth (- (* 2 y) cy) (+ oy (first p2))))
                      (def p3 (num (if smooth at (rest p2))))
                      (def p4 (num (rest p3)))
                      (def p5 (num (rest p4)))
                      (def p6 (num (rest p5)))
                      (def x2 (+ ox (first p3)))
                      (def y2 (+ oy (first p4)))
                      (def x3 (+ ox (first p5)))
                      (def y3 (+ oy (first p6)))
                      (self (rest p6) cmd x3 y3 sx sy x2 y2
                        (List append (List reverse (%cubic x y x1 y1 x2 y2 x3 y3)) c) cs)))
                   ((if (= k 81) #t (= k 84))
                    (do
                      (def smooth (= k 84))
                      (def p1 (if smooth () (num at)))
                      (def p2 (if smooth () (num (rest p1))))
                      (def qx (if smooth (- (* 2 x) cx) (+ ox (first p1))))
                      (def qy (if smooth (- (* 2 y) cy) (+ oy (first p2))))
                      (def p3 (num (if smooth at (rest p2))))
                      (def p4 (num (rest p3)))
                      (def x3 (+ ox (first p3)))
                      (def y3 (+ oy (first p4)))
                      (self (rest p4) cmd x3 y3 sx sy qx qy
                        (List append
                          (List reverse
                            (%cubic x y (+ x (int/ (* 2 (- qx x)) 3)) (+ y (int/ (* 2 (- qy y)) 3))
                                    (+ x3 (int/ (* 2 (- qx x3)) 3)) (+ y3 (int/ (* 2 (- qy y3)) 3)) x3 y3))
                          c)
                        cs)))
                   ((= k 65)
                    (do
                      (def pr (num at))
                      (def pr2 (num (rest pr)))
                      (def rot (num (rest pr2)))
                      (def fl (%flag d (rest rot)))
                      (def fs (%flag d (rest fl)))
                      (def px (num (rest fs)))
                      (def py (num (rest px)))
                      (def x3 (+ ox (first px)))
                      (def y3 (+ oy (first py)))
                      (self (rest py) cmd x3 y3 sx sy x3 y3
                        (List append (List reverse (%arc x y (first pr) (first fl) (first fs) x3 y3)) c) cs)))
                   (#t (Err raise (lit value) "svg: a path command this does not read" ()))))))
           (str-byte-ref d at))
          (List reverse (close c cs)))))
    (go 0 77 0 0 0 0 0 0 () ())))

; Twice the area of contour C, signed by the way it runs; in tenths of
; the drawing's units, so that the sum stays inside a word.
(def %area
  (fn (_ c)
    (def t (fn (_ v) (int/ v 10)))
    (List fold
      (fn (_ acc e) (+ acc (- (* (t (first (first e))) (t (rest (rest e)))) (* (t (first (rest e))) (t (rest (first e)))))))
      0
      (List map (fn (_ i) (pair (List ref i c) (List ref (int% (+ i 1) (List length c)) c))) (List range 0 (List length c))))))

; Whether the point (X . Y) is inside contour C, by the crossings of a
; ray to its right.
(def %inside?
  (fn (_ p c)
    (def x (first p))
    (def y (rest p))
    (def n (List length c))
    (List fold
      (fn (_ in i)
        ((fn (_ a b)
           (if (if (< y (rest a)) (not (< y (rest b))) (< y (rest b)))
             (if (< x (+ (first a) (int/ (* (- y (rest a)) (- (first b) (first a))) (- (rest b) (rest a))))) (not in) in)
             in))
         (List ref i c) (List ref (int% (+ i 1) n) c)))
      #f (List range 0 n))))

; The contours CS turned so that the non-zero rule fills what the even-odd
; one does: a contour inside an even number of the others runs one way,
; inside an odd number the other.
(def %even-odd
  (fn (_ cs)
    (List map
      (fn (_ c)
        (def depth (List fold (fn (_ k o) (if (if (eq? o c) #f (%inside? (first c) o)) (+ k 1) k)) 0 cs))
        (if (eq? (= 0 (int% depth 2)) (< 0 (%area c))) c (List reverse c)))
      cs)))

; The contours CS all run one way: filled, they are the drawing's whole
; shape, its holes filled in.
(def svg-solid (fn (_ cs) (List map (fn (_ c) (if (< 0 (%area c)) c (List reverse c))) cs)))

; The value of the attribute NAME in the tag TAG, or ().
(def %attr
  (fn (_ name tag)
    ((fn (_ at)
       (if (null? at) ()
         ((fn (_ rest-of) ((fn (_ end) (if (null? end) () (Str8 sub 0 end rest-of))) (Str8 index-of "\"" rest-of)))
          (Str8 sub (+ at (Str8 length name) 3) (Str8 length tag) tag))))
     (Str8 index-of (Str8 append " " name "=\"") tag))))

; The paths of the SVG file at PATH: a list of (FILL . CONTOURS), FILL the
; path's fill as written, its contours turned to fill by the non-zero
; rule, in hundredths of the drawing's units.
(def svg-paths
  (fn (_ path)
    (def text (File read-all path))
    (def go
      (fn (self s acc)
        ((fn (_ at)
           (if (null? at) (List reverse acc)
             ((fn (_ from)
                ((fn (_ end)
                   ((fn (_ tag)
                      (def d (%attr "d" tag))
                      (Heap collect)
                      (self (Str8 sub (Str8 length tag) (Str8 length from) from)
                        (if (null? d) acc (pair (pair (%attr "fill" tag) (%even-odd (%contours d))) acc))))
                    (Str8 sub 0 (if (null? end) (Str8 length from) end) from)))
                 (Str8 index-of ">" from)))
              (Str8 sub at (Str8 length s) s))))
         (Str8 index-of "<path" s))))
    (go text ())))
