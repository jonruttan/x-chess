# The game heard

chess/tui's cues, the names of what a move or the game's end sounds
like, and how loud the settings say; chess/sound's voices rendered.
Playing them needs a window and is not run here.

## cues

### moves, a check and the game's end are cued, and taken once

```chess
(def st (tui-make (list (pair (lit side) (lit both)))))
(List for-each (fn (_ sq) (tui-key! st (list (lit square) sq))) (list 21 37 100 84 22 54))
(def moves (tui-cues-take! st))
(tui-key! st (list (lit square) 115))
(tui-key! st (list (lit square) 55))
(write (list moves (tui-cues-take! st) (tui-cues-take! st)))
```
---
    (('move 'move 'move) ('check 'win) ())

### a move refused is cued

```chess
(def st (tui-make (list (pair (lit side) (lit both)))))
(tui-key! st (list (lit square) 20))
(tui-key! st (list (lit square) 68))
(write (tui-cues-take! st))
```
---
    ('illegal)

## loudness

### full unless asked; h in the settings steps it, its pills set it

```chess
(def st (tui-make ()))
(def a (tui-sound st))
(tui-key! st ",")
(tui-key! st "h")
(def b (tui-sound st))
(tui-key! st "h")
(def c (tui-sound st))
(tui-key! st (list (lit sound) (lit full)))
(write (list a b c (tui-sound st) (tui-sound (tui-make (list (pair (lit sound) (lit soft)))))))
```
---
    ('full 'off 'soft 'full 'soft)

### --sound takes off, soft or full

```chess
(write (list (chess-options (list "--sound" "soft") ())
             (chess-options (list "--sound" "loud") ())
             (chess-options (list "--sound") ())))
```
---
    ((('sound . 'soft)) (('error . "--sound takes off, soft or full")) (('error . "--sound takes off, soft or full")))

## the sounds

### each rendered, soft as long as full; off makes none

```chess
(import x/audio/mixer)
(Mixer jit!)
(def names (list (lit move) (lit capture) (lit castle) (lit check) (lit illegal) (lit win) (lit loss) (lit draw) (lit solved)))
(write (list (null? (List find (fn (_ n) (not (< 0 (rest (sound-render n (lit full)))))) names))
             (= (rest (sound-render (lit move) (lit full))) (rest (sound-render (lit move) (lit soft))))
             (sound-make () (lit off))))
```
---
    (#t #t ())

### how loud is kept between runs, a stored loudness that will not do the default

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "h" "h" (lit escape)))
(display (File read-all path))
(write (list (tui-sound (tui-make (list (pair (lit settings) path))))
             (tui-sound (tui-make (list (pair (lit settings) path) (pair (lit sound) (lit off)))))))
(File write-all path "(sound loud)")
(write (tui-sound (tui-make (list (pair (lit settings) path)))))
(File unlink path)
```
---
```output
(sound soft)
('soft 'off)'full
```

### a sound turned off stays off at the next start

The settings file reads `off` as `#f`; the sound takes it as off.

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "h" (lit escape)))
(display (File read-all path))
(write (tui-sound (tui-make (list (pair (lit settings) path)))))
(File unlink path)
```
---
```output
(sound off)
'off
```
