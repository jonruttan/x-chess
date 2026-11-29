; # x-chess -- a chess engine on x-lang
;
; ## chess/sound.x -- the game heard in a window
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; The sounds of the board, made by x/audio/mixer from the voices below: a
; piece set down, a capture, a castle, a check, a move refused, and the
; end of a game or a puzzle.  Each is rendered once, at the loudness
; asked for, and queued whole on a stream when chess/tui cues it: the
; pieces on one stream, the endings on another, so an ending sounds over
; the move that made it.
;
; There is no sound when the mixer's compiled loops cannot be built:
; without them rendering is far too slow.

(module chess/sound)

(import x/audio/mixer)
(import x/core/doors int* int/)

(def %rate 44100)

; A piece of wood set on wood: a tone at HZ falling away in MS, under a
; short burst of noise through a band at CUT hertz, from AT, at GAIN
; percent.
(def %knock
  (fn (_ hz ms cut at gain)
    (list (list (list (lit wave) (lit triangle)) (list (lit hz) hz) (list (lit env) (list 0 0) (list 1 70) (list ms 0))
                (list (lit at) at) (list (lit gain) gain))
          (list (list (lit wave) (lit noise)) (list (lit env) (list 0 0) (list 1 70) (list 24 0))
                (list (lit cutoff) (list 0 cut)) (list (lit res) 30) (list (lit pass) (lit band))
                (list (lit at) at) (list (lit gain) gain)))))

; A soft bell: NOTE from AT, dying away in MS, at GAIN percent.
(def %bell
  (fn (_ note at ms gain)
    (list (list (list (lit wave) (lit sine)) (list (lit note) note) (list (lit env) (list 0 0) (list 6 50) (list ms 0))
                (list (lit at) at) (list (lit gain) gain)))))

; The endings wait for the move's knock to be heard first.
(def %after 140)

(def sound-voices
  (fn (_ name)
    (match
      ((eq? name (lit move)) (%knock 330 70 1700 0 80))
      ((eq? name (lit capture)) (List append (%knock 250 95 1300 0 95) (%knock 380 50 2100 45 55)))
      ((eq? name (lit castle)) (List append (%knock 330 70 1700 0 75) (%knock 300 70 1600 120 80)))
      ((eq? name (lit check)) (List append (%knock 330 70 1700 0 80) (%bell "B5" 30 320 30)))
      ((eq? name (lit illegal))
        (list (list (list (lit wave) (lit triangle)) (list (lit hz) 140) (list (lit env) (list 0 0) (list 4 45) (list 110 0)))))
      ((eq? name (lit win)) (List fold (fn (_ acc n) (List append acc (%bell (first n) (+ %after (rest n)) 900 40))) ()
                              (list (pair "C5" 0) (pair "E5" 120) (pair "G5" 240))))
      ((eq? name (lit loss)) (List fold (fn (_ acc n) (List append acc (%bell (first n) (+ %after (rest n)) 900 35))) ()
                               (list (pair "A4" 0) (pair "F4" 170) (pair "D4" 340))))
      ((eq? name (lit draw)) (List append (%bell "E5" %after 900 35) (%bell "E5" (+ %after 200) 900 30)))
      ((eq? name (lit solved)) (List append (%bell "G5" %after 500 35) (%bell "D6" (+ %after 110) 700 35)))
      (#t ()))))

(def %names (list (lit move) (lit capture) (lit castle) (lit check) (lit illegal) (lit win) (lit loss) (lit draw) (lit solved)))

; How loud each loudness is, in percent.
(def %level (fn (_ loud) (if (eq? loud (lit soft)) 40 100)))

; The voices of NAME at PCT percent of their gain.
(def %scaled
  (fn (_ name pct)
    (List map
      (fn (_ v)
        ((fn (_ g) (List append (List reject (fn (_ p) (eq? (first p) (lit gain))) v)
                     (list (list (lit gain) (int/ (int* pct (if (null? g) 100 (List ref 1 g))) 100)))))
         (List find (fn (_ p) (eq? (first p) (lit gain))) v)))
      (sound-voices name))))

; NAME's sound rendered at loudness LOUD, soft or full: (REGION . BYTES).
(def sound-render (fn (_ name loud) (Mixer render %rate (%scaled name (%level loud)) ())))

; The stream a sound of NAME is heard on: 0 the pieces, 1 the endings.
(def %stream-of
  (fn (_ name) (if (List includes? name (list (lit win) (lit loss) (lit draw) (lit solved))) 1 0)))

; The sounds for FRONT, Sdl or Web, at loudness LOUD: (FRONT STREAMS
; SOUNDS), SOUNDS an alist of each name's rendered frames; () when LOUD
; is off or there is no sound.
(def sound-make
  (fn (_ front loud)
    (if (eq? loud (lit off)) ()
      (guard (e ())
        (if (not (Mixer jit!)) ()
          (list front
                (List map (fn (_ i) (front audio-open %rate 2)) (List range 0 2))
                (List map (fn (_ n) (pair n (sound-render n loud))) %names)))))))

; NAME heard: a piece's sound drops what the pieces' stream had left.
(def sound-play!
  (fn (_ s name)
    (unless (null? s)
      ((fn (_ front i r)
         ((fn (_ stream)
            (when (= i 0) (front audio-clear! stream))
            (unless (null? r) (front audio-put! stream (first (rest r)) (rest (rest r)))))
          (List ref i (List ref 1 s))))
       (first s) (%stream-of name) (List find (fn (_ x) (eq? (first x) name)) (List ref 2 s))))))

(def sound-close!
  (fn (_ s) (unless (null? s) (List for-each (fn (_ st) ((first s) audio-close st)) (List ref 1 s)))))

(provide chess/sound sound-voices sound-render sound-make sound-play! sound-close!)
