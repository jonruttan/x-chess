# The game's music

chess/music's reader of Standard MIDI Files, the notes of the three
pieces x-chess ships, and the settings that turn it on and say how loud. Playing them needs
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

## on, off and how loud

### off unless asked; k in the settings turns it on and off

```chess
(def st (tui-make ()))
(def a (tui-music st))
(tui-key! st ",")
(tui-key! st "k")
(def b (tui-music st))
(tui-key! st "k")
(write (list a b (tui-music st) (tui-music (tui-make (list (pair (lit music) #t))))))
```
---
```output
(#f #t #f #t)
```

### 30 unless asked; - and + (or =) step it by ten, held to 0 and 100

```chess
(def st (tui-make ()))
(def a (tui-music-volume st))
(tui-key! st ",")
(tui-key! st "+")
(def b (tui-music-volume st))
(spec-keys! st (list "-" "-" "-" "-" "-"))
(def c (tui-music-volume st))
(spec-keys! st (list "=" "=" "=" "=" "=" "=" "=" "=" "=" "=" "="))
(write (list a b c (tui-music-volume st) (tui-music-volume (tui-make (list (pair (lit music-volume) 55))))))
```
---
```output
(30 40 0 100 55)
```

### the settings row: k's toggle, the volume with its two pills

```chess
(def st (tui-make ()))
(tui-key! st ",")
(def rows (fn (_) (List map (fn (_ i) (list (List ref 1 i) (List ref 3 i)))
                    (List filter (fn (_ i) (List includes? (List ref 1 i) (list "Music" "Music volume 30%" "Music volume 20%")))
                      (rest (Assoc find (lit choice) (tui-view st)))))))
(write (rows))
(spec-keys! st (list "k" "-"))
(write (rows))
```
---
```output
(("Music" (("off" "k" #f))) ("Music volume 30%" (("-" "-" #f) ("+" "+" #f))))(("Music" (("on" "k" #t))) ("Music volume 20%" (("-" "-" #f) ("+" "+" #f))))
```

### --music takes on or off, --music-volume a percent

```chess
(write (list (chess-options (list "--music" "on") ())
             (chess-options (list "--music" "soft") ())
             (chess-options (list "--music-volume" "70") ())
             (chess-options (list "--music-volume" "101") ())))
```
---
```output
((('music . #t)) (('error . "--music takes on or off")) (('music-volume . 70)) (('error . "--music-volume takes a percent, 0 to 100")))
```

### on and the volume kept between runs, an old or bad value the default

```chess
(def path (spec-scratch "/tmp/x-chess-settings-"))
(def st (tui-make (list (pair (lit settings) path))))
(spec-keys! st (list "," "k" "+" (lit escape)))
(display (File read-all path))
(def on (tui-make (list (pair (lit settings) path))))
(def kept (list (tui-music on) (tui-music-volume on)))
(spec-keys! on (list "," "k" (lit escape)))
(write (List append kept (list (tui-music (tui-make (list (pair (lit settings) path)))))))
(File write-all path "(music soft) (music-volume 300)")
(def old (tui-make (list (pair (lit settings) path))))
(write (list (tui-music old) (tui-music-volume old)))
(File unlink path)
```
---
```output
(music on)
(music-volume 40)
(#t 40 #f)(#f 30)
```
