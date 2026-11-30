; # x-chess -- a chess engine on x-lang
;
; ## chess/music.x -- the window's music
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; Three pieces from the Mutopia Project's scores (lib/chess/music, see
; CREDITS.md there), read from their Standard MIDI Files and played one
; after another by x/audio/mixer as a soft piano in a room, a few
; seconds of quiet between.
;
; A score is read as its notes, each (START DUR KEY VEL): START and DUR
; in milliseconds, KEY the MIDI key (60 is middle C), VEL 1 to 127.  A
; note let go while the sustain pedal is down sounds until the pedal
; comes up.  The tempo follows the file's tempo changes.

(module chess/music)

(import x/sys/file)
(import x/sys/gc)
(import x/audio/mixer)
(import x/core/doors str-byte-ref str-make char->int int& int>> int<< int/ int% io-display-to-str)

; x collects only when asked.  A loop here that makes objects on each step
; collects for itself once it has run a quarter of a second, the window's
; own pace (chess/window %collect!).  %tidier makes a loop's check, called
; on each step: it keeps the clock at the loop's start, or at its last
; collect.  The clock is the CPU time in microseconds Sys clock reads, its
; door bound once here, since Sys clock fetches it on every call.
(def %quarter 250000)
(def %now (prim-ref (lit sys) (lit clock)))
(def %tidier
  (fn (_)
    (def last (%now))
    (fn (_) (when (< %quarter (- (%now) last)) (do (Heap collect) (set! last (%now)))))))

; --- reading a score ----------------------------------------------------------------

(def %byte (fn (_ s i) (int& (char->int (str-byte-ref s i)) 255)))
(def %u16 (fn (_ s i) (+ (int<< (%byte s i) 8) (%byte s (+ i 1)))))
(def %u32 (fn (_ s i) (+ (int<< (%u16 s i) 16) (%u16 s (+ i 2)))))

; A variable-length number at I: (VALUE . NEXT).
(def %vlq
  (fn (self s i acc)
    ((fn (_ b) (if (< b 128) (pair (+ (int<< acc 7) b) (+ i 1)) (self s (+ i 1) (+ (int<< acc 7) (- b 128)))))
     (%byte s i))))

; The events of the track from I to END, oldest first, each (TICK KIND .
; DATA): (TICK tempo USPQ), (TICK on CHANNEL KEY VEL), (TICK off
; CHANNEL KEY), (TICK pedal CHANNEL DOWN?).
(def %track
  (fn (_ s i end)
    (def tidy! (%tidier))
    (def go
      (fn (self i tick status acc)
        (tidy!)
        (if (not (< i end)) (List reverse acc)
          ((fn (_ d)
             (def t (+ tick (first d)))
             (def j (rest d))
             (def b (%byte s j))
             (match
               ((= b 255)
                 ((fn (_ type l)
                    (def at (rest l))
                    (self (+ at (first l)) t status
                      (if (if (= type 81) (= (first l) 3) #f)
                        (pair (list t (lit tempo) (+ (int<< (%byte s at) 16) (int<< (%byte s (+ at 1)) 8) (%byte s (+ at 2)))) acc)
                        acc)))
                  (%byte s (+ j 1)) (%vlq s (+ j 2) 0)))
               ((if (= b 240) #t (= b 247))
                 ((fn (_ l) (self (+ (rest l) (first l)) t status acc)) (%vlq s (+ j 1) 0)))
               (#t
                 ((fn (_ st at)
                    (def kind (int>> st 4))
                    (def ch (int& st 15))
                    (def a (%byte s at))
                    (def two (not (if (= kind 12) #t (= kind 13))))
                    (def c (if two (%byte s (+ at 1)) 0))
                    (self (+ at (if two 2 1)) t st
                      (match ((if (= kind 9) (< 0 c) #f) (pair (list t (lit on) ch a c) acc))
                             ((if (= kind 8) #t (= kind 9)) (pair (list t (lit off) ch a) acc))
                             ((if (= kind 11) (= a 64) #f) (pair (list t (lit pedal) ch (< 63 c)) acc))
                             (#t acc))))
                  (if (< b 128) status b) (if (< b 128) j (+ j 1))))))
           (%vlq s i 0)))))
    (go i 0 0 ())))

; N bytes read from FD, NULs and all, or () when the file ends first.
(def %take
  (fn (_ fd n)
    (def buf (str-make (if (< n 1) 1 n)))
    (if (if (< n 1) #t (= (File read fd buf n) n)) buf ())))

; Events A and B, each by tick, merged by tick: A's first of those at one tick.
(def %merge
  (fn (self a b)
    (match ((null? a) b)
           ((null? b) a)
           ((< (first (first b)) (first (first a))) (pair (first b) (self a (rest b))))
           (#t (pair (first a) (self (rest a) b))))))

; The events of every track of the file at PATH, read a chunk at a time,
; by tick: (PPQ . EVENTS).
(def %events
  (fn (_ path)
    (def fd (File open path (lit rdonly)))
    (when (< fd 0) (Err raise (lit value) (Str8 append "music: cannot open " path) ()))
    (def head (%take fd 14))
    ; a file starts "MThd", 1297377380 read as a 32-bit number, its header 6 bytes
    (unless (if (null? head) #f (if (= (%u32 head 0) 1297377380) (= (%u32 head 4) 6) #f))
      (do (File close fd) (Err raise (lit value) "music: not a MIDI file" ())))
    (def ppq (%u16 head 12))
    (when (< 32767 ppq) (do (File close fd) (Err raise (lit value) "music: SMPTE time is not read" ())))
    (def tracks
      (fn (self n acc)
        (def h (if (= n 0) () (%take fd 8)))
        (def body (if (null? h) () (%take fd (%u32 h 4))))
        (if (null? body) acc
          (self (- n 1) (%merge acc (%track body 0 (%u32 h 4)))))))
    (def evs (tracks (%u16 head 10) ()))
    (File close fd)
    (pair ppq evs)))

; TICK in milliseconds, by the tempo changes TEMPOS, each (TICK . USPQ),
; oldest first, at PPQ ticks a quarter.
(def %ms-at
  (fn (_ tempos ppq tick)
    (def go
      (fn (self ts t0 uspq ms)
        (if (if (null? ts) #t (< tick (first (first ts))))
          (+ ms (int/ (* (- tick t0) uspq) (* ppq 1000)))
          (self (rest ts) (first (first ts)) (rest (first ts))
                (+ ms (int/ (* (- (first (first ts)) t0) uspq) (* ppq 1000)))))))
    (go tempos 0 500000 0)))

; A note sounding, or let go under the pedal, is (CH KEY START VEL); these
; few are walked by hand, a List call costing a hundred objects or more.
(def %third (fn (_ x) (first (rest (rest x)))))
(def %fourth (fn (_ x) (first (rest (rest (rest x))))))
(def %fifth (fn (_ x) (first (rest (rest (rest (rest x)))))))

; The note of LST on CH and KEY and LST without it: (NOTE . REST), NOTE ()
; when there is none.
(def %pull
  (fn (self ch key lst)
    (if (null? lst) (pair () ())
      ((fn (_ n)
         (if (if (= (first n) ch) (= (first (rest n)) key) #f)
           (pair n (rest lst))
           ((fn (_ r) (pair (first r) (pair n (rest r)))) (self ch key (rest lst)))))
       (first lst)))))

(def %has? (fn (self x lst) (if (null? lst) #f (if (= (first lst) x) #t (self x (rest lst))))))
(def %drop (fn (self x lst) (match ((null? lst) ()) ((= (first lst) x) (self x (rest lst))) (#t (pair (first lst) (self x (rest lst)))))))

; NOTE ended at END onto ACC, as (START DUR KEY VEL); one of no length is left out.
(def %close
  (fn (_ n end acc)
    (if (< (%third n) end) (pair (list (%third n) (- end (%third n)) (first (rest n)) (%fourth n)) acc) acc)))

; The notes of LST on CH ended at END onto ACC, and those on other
; channels: (ACC . KEPT).
(def %release
  (fn (self ch lst end acc kept)
    (match ((null? lst) (pair acc kept))
           ((= (first (first lst)) ch) (self ch (rest lst) end (%close (first lst) end acc) kept))
           (#t (self ch (rest lst) end acc (pair (first lst) kept))))))

; The tempo changes of EVS, oldest first, each (TICK . USPQ).
(def %tempos
  (fn (self evs)
    (match ((null? evs) ())
           ((eq? (first (rest (first evs))) (lit tempo)) (pair (pair (first (first evs)) (%third (first evs))) (self (rest evs))))
           (#t (self (rest evs))))))

; The notes of the MIDI file at PATH, by start.
(def music-notes
  (fn (_ path)
    (def e (%events path))
    (def ppq (first e))
    (def tempos (%tempos (rest e)))
    (def ms (fn (_ t) (%ms-at tempos ppq t)))
    ; held: the notes sounding; down: the channels whose pedal is down;
    ; let: the notes let go while it is
    (def tidy! (%tidier))
    (def go
      (fn (self evs held down let acc)
        (tidy!)
        (if (null? evs)
          ((fn (self lst acc) (if (null? lst) acc (self (rest lst) (pair (list (%third (first lst)) 400 (first (rest (first lst))) (%fourth (first lst))) acc))))
           let acc)
          ((fn (_ x t kind)
             (match
               ((eq? kind (lit on))
                 ; a key struck again ends its last sounding under the pedal
                 ((fn (_ ch key)
                    ((fn (_ p)
                       (self (rest evs) (pair (list ch key t (%fifth x)) held) down (rest p)
                             (if (null? (first p)) acc (%close (first p) t acc))))
                     (%pull ch key let)))
                  (%third x) (%fourth x)))
               ((eq? kind (lit off))
                 ((fn (_ ch p)
                    (match ((null? (first p)) (self (rest evs) held down let acc))
                           ((%has? ch down) (self (rest evs) (rest p) down (pair (first p) let) acc))
                           (#t (self (rest evs) (rest p) down let (%close (first p) t acc)))))
                  (%third x) (%pull (%third x) (%fourth x) held)))
               ((eq? kind (lit pedal))
                 ((fn (_ ch)
                    (if (%fourth x) (self (rest evs) held (if (%has? ch down) down (pair ch down)) let acc)
                      ((fn (_ r) (self (rest evs) held (%drop ch down) (rest r) (first r)))
                       (%release ch let t acc ()))))
                  (%third x)))
               (#t (self (rest evs) held down let acc))))
           (first evs) (ms (first (first evs))) (first (rest (first evs)))))))
    (List sort (fn (_ a b) (< (first a) (first b))) (go (rest e) () () () ()))))

; --- playing ------------------------------------------------------------------------

(def %rate 44100)
(def %block 1024)
(def %ahead (* 4 (int/ (* %rate 3) 10)))
(def %gap 4000)

(def %names (list "C" "C#" "D" "D#" "E" "F" "F#" "G" "G#" "A" "A#" "B"))
(def %note-name (fn (_ key) (Str8 append (List ref (int% key 12) %names) (io-display-to-str (- (int/ key 12) 1)))))

; A soft piano's voices for KEY held DUR ms at VEL: a sine and a little
; triangle, struck, dying away while held and let go over a short
; release.
(def %voices
  (fn (_ dur key vel)
    (def peak (+ 18 (int/ (* vel 52) 127)))
    (def hold (%min dur 2400))
    (def env (list (list 0 0) (list 5 peak) (list (+ 6 (int/ hold 3)) (int/ (* peak 55) 100)) (list (+ 7 hold) (int/ (* peak 30) 100)) (list (+ 7 hold 320) 0)))
    (list (list (list (lit wave) (lit sine)) (list (lit note) (%note-name key)) (pair (lit env) env) (list (lit gain) 75))
          (list (list (lit wave) (lit triangle)) (list (lit note) (%note-name key)) (pair (lit env) env) (list (lit gain) 22)))))

(def %min (fn (_ a b) (if (< a b) a b)))

; The files played, in turn.
(def %pieces (list "bach-goldberg-aria.mid" "satie-gymnopedie-1.mid" "chopin-nocturne-op9-2.mid"))

(def %dir
  (fn (_) ((fn (_ root) (if (str? root) (Str8 append root "/lib/chess/music/") ())) (Bundle root "chess"))))

; The notes of the Ith piece, () when it cannot be read.
(def %piece-notes
  (fn (_ i)
    ((fn (_ d) (if (null? d) () (guard (e ()) (music-notes (Str8 append d (List ref i %pieces))))))
     (%dir))))

; The music for FRONT, Sdl or Web: a Vector of 0 the front, 1 the stream,
; 2 the mixer, 3 the piece playing, 4 its notes still to start, 5 the
; frame it began at, 6 the notes of every piece, read here once rather
; than as each begins; () when there is no sound.
(def music-make
  (fn (_ front)
    (guard (e ())
      (if (not (Mixer jit!)) ()
        ((fn (_ v)
           (def m (Mixer make %rate %block))
           (Mixer effect! m (lit room) (list (lit reverb) 110 78 26))
           (Vector set! 0 front v)
           (Vector set! 1 (front audio-open %rate 2) v)
           (Vector set! 2 m v)
           (Vector set! 3 -1 v)
           (Vector set! 4 () v)
           (Vector set! 5 0 v)
           (Vector set! 6 (List map %piece-notes (List range 0 (List length %pieces))) v)
           (Mixer source! m (fn (_ m now) (%due! v m now)) 0)
           v)
         (Vector make 7 ()))))))

; The notes due at frame NOW started, the next piece begun when this one
; is done: the frame the next note is due.
(def %due!
  (fn (_ v m now)
    (when (null? (Vector ref 4 v))
      ((fn (_ i)
         (Vector set! 3 i v)
         (Vector set! 4 (List ref i (Vector ref 6 v)) v)
         (Vector set! 5 (+ now (int/ (* %gap %rate) 1000)) v))
       (int% (+ 1 (Vector ref 3 v)) (List length %pieces))))
    (def frame (fn (_ n) (+ (Vector ref 5 v) (int/ (* (first n) %rate) 1000))))
    (def tidy! (%tidier))
    (def go
      (fn (self ns)
        (tidy!)
        (if (if (null? ns) #f (not (< now (frame (first ns)))))
          (do (Mixer play! m ((fn (_ n) (%voices (List ref 1 n) (List ref 2 n) (List ref 3 n))) (first ns)) 0 100)
              (self (rest ns)))
          ns)))
    (def left (go (Vector ref 4 v)))
    (Vector set! 4 left v)
    (if (null? left)
      ; the piece is done: the next begins after its last note has rung
      (+ now (int/ (* 3000 %rate) 1000))
      (frame (first left)))))

; The music kept ahead of the speaker, at LOUD, soft or full: blocks
; rendered and queued until it is a few tenths of a second ahead.
(def music-pump!
  (fn (_ v loud)
    (unless (null? v)
      (do (Mixer gain! (Vector ref 2 v) (if (eq? loud (lit soft)) 30 70))
          (%fill! v (%tidier))))))

(def %fill!
  (fn (self v tidy!)
    (tidy!)
    (when (< ((Vector ref 0 v) audio-queued (Vector ref 1 v)) %ahead)
      (do ((Vector ref 0 v) audio-put! (Vector ref 1 v) (Mixer block! (Vector ref 2 v)) (* 4 %block))
          (self v tidy!)))))

; The first MS of NOTES rendered as the window plays them, F called with
; each block's frames, 4 x %block bytes of a region: the blocks rendered.
(def music-blocks
  (fn (_ notes ms f)
    (def m (Mixer make %rate %block))
    (Mixer effect! m (lit room) (list (lit reverb) 110 78 26))
    (Mixer gain! m 70)
    (def left (Vector of notes))
    (Mixer source! m
      (fn (_ m now)
        (def go
          (fn (self ns)
            (if (if (null? ns) #f (not (< now (int/ (* (first (first ns)) %rate) 1000))))
              (do (Mixer play! m ((fn (_ n) (%voices (List ref 1 n) (List ref 2 n) (List ref 3 n))) (first ns)) 0 100)
                  (self (rest ns)))
              ns)))
        ((fn (_ l) (Vector set! 0 l left) (if (null? l) () (int/ (* (first (first l)) %rate) 1000))) (go (Vector ref 0 left))))
      0)
    (def n (int/ (int/ (* ms %rate) 1000) %block))
    (def tidy! (%tidier))
    ((fn (self i) (when (< i n) (do (tidy!) (f (Mixer block! m)) (self (+ i 1))))) 0)
    n))

(def music-close!
  (fn (_ v) (unless (null? v) ((Vector ref 0 v) audio-close (Vector ref 1 v)))))

(provide chess/music music-notes music-make music-pump! music-close! music-blocks)
