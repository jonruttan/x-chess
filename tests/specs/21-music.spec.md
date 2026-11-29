# The game's music

chess/music's reader of Standard MIDI Files, the notes of the three
pieces x-chess ships, and how loud the settings say. Playing them needs
a window and is not run here.

## the scores

### each piece read: its notes, how long it lasts, and its first notes

```chess
(import x/sys/file)
(def root (Str8 append (Bundle root "chess") "/lib/chess/music/"))
(def one
  (fn (_ file)
    (def notes (music-notes (Str8 append root file)))
    (def last (List last notes))
    (list (List length notes) (+ (first last) (List ref 1 last)) (List take 3 notes))))
(List for-each (fn (_ f) (write (one f)) (newline))
  (list "bach-goldberg-aria.mid" "satie-gymnopedie-1.mid" "chopin-nocturne-op9-2.mid"))
```
---
```output
(418 96000 ((0 3000 55 90) (0 1000 79 90) (1000 2000 59 90)))
(282 141000 ((0 3000 43 90) (1000 2000 59 90) (1000 2000 62 90)))
(1242 202272 ((0 454 70 90) (454 1818 79 90) (454 455 39 90)))
```

### a file that is not a MIDI file, or is not there, is refused

```chess
(def root (Str8 append (Bundle root "chess") "/lib/chess/music/"))
(write (list (guard (e (lit refused)) (music-notes (Str8 append root "CREDITS.md"))) (guard (e (lit refused)) (music-notes (Str8 append root "none.mid")))))
```
---
```output
('refused 'refused)
```

### the opening rendered, a block at a time

```chess
(import x/sys/file)
(import x/audio/mixer)
(Mixer jit!)
(def notes (music-notes (Str8 append (Bundle root "chess") "/lib/chess/music/satie-gymnopedie-1.mid")))
(def n (Vector of 0))
(music-blocks notes 1000 (fn (_ r) (Vector set! 0 (+ 1 (Vector ref 0 n)) n)))
(write (Vector ref 0 n))
```
---
```output
43
```

## loudness

### soft unless asked; k in the settings steps it, its pills set it

```chess
(def st (tui-make ()))
(def a (tui-music st))
(tui-key! st ",")
(tui-key! st "k")
(def b (tui-music st))
(tui-key! st "k")
(def c (tui-music st))
(tui-key! st (list (lit music) (lit off)))
(write (list a b c (tui-music st) (tui-music (tui-make (list (pair (lit music) (lit full))))) (tui-sound st)))
```
---
```output
('soft 'full 'off 'off 'full 'full)
```

### --music takes off, soft or full

```chess
(write (list (chess-options (list "--music" "full") ())
             (chess-options (list "--music" "loud") ())
             (chess-options (list "--music") ())))
```
---
```output
((('music . 'full)) (('error . "--music takes off, soft or full")) (('error . "--music takes off, soft or full")))
```

### how loud is kept between runs, a stored loudness that will not do the default

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "k" (lit escape)))
(display (File read-all path))
(write (list (tui-music (tui-make (list (pair (lit settings) path))))
             (tui-music (tui-make (list (pair (lit settings) path) (pair (lit music) (lit off)))))))
(File write-all path "(music loud)")
(write (tui-music (tui-make (list (pair (lit settings) path)))))
(File unlink path)
```
---
```output
(music full)
('full 'off)'soft
```
