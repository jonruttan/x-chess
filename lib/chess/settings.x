; # x-chess -- a chess engine on x-lang
;
; ## chess/settings.x -- the settings kept between runs
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)
;
; A file of xon forms, one a setting:
;
;     (side black)
;     (ms 2000)
;     (board "marble")
;     (coach on)
;
; each (NAME VALUE), VALUE a symbol, a number or a string; on and off are
; #t and #f.  X_CHESS_SETTINGS names the file, else it is settings.xon in
; $XDG_CONFIG_HOME/x-chess or ~/.config/x-chess.  A file that is not there
; or does not read holds no settings, and a form that is not (NAME VALUE)
; is passed over.  Settings are an alist of (NAME . VALUE), in the file's
; order.

(module chess/settings)

(import x/sys/file)
(import x/codec/xon)
(import x/core/doors str-byte-sub)
(import chess/tables chess-env chess-config-dir chess-dir-make!)

; The settings file's path, or () when there is none to name.
(def settings-path
  (fn (_)
    (def own (chess-env "X_CHESS_SETTINGS"))
    (def dir (chess-config-dir))
    (match ((not (null? own)) own)
           ((not (null? dir)) (Str8 append dir "/settings.xon"))
           (#t ()))))

(def %read-value (fn (_ v) (match ((eq? v (lit on)) #t) ((eq? v (lit off)) #f) (#t v))))
(def %write-value (fn (_ v) (match ((eq? v #t) (lit on)) ((eq? v #f) (lit off)) (#t v))))

; Whether FORM is (NAME VALUE).
(def %setting?
  (fn (_ form)
    (if (pair? form) (if (symbol? (first form)) (if (pair? (rest form)) (null? (rest (rest form))) #f) #f) #f)))

; The settings stored at PATH; () when there are none to read.
(def settings-load
  (fn (_ path)
    (if (null? path) ()
      (guard (e ())
        (List map (fn (_ f) (pair (first f) (%read-value (first (rest f)))))
          (List filter %setting? (Xon parse (File read-all path))))))))

; The setting NAME stored at PATH as VALUE, the others kept.  A file that
; cannot be written is let be.
(def settings-store!
  (fn (_ path name value)
    (unless (null? path)
      (guard (e ())
        (do (def old (settings-load path))
            (def new
              (if (null? (Assoc find name old)) (List append old (list (pair name value)))
                (List map (fn (_ s) (if (eq? (first s) name) (pair name value) s)) old)))
            ((fn (_ i) (unless (null? i) (chess-dir-make! (str-byte-sub path 0 i)))) (Str8 last-index-of "/" path))
            (File write-all path (Xon emit (List map (fn (_ s) (list (first s) (%write-value (rest s)))) new))))))))

(provide chess/settings settings-path settings-load settings-store!)
