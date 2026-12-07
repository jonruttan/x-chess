; # x-chess -- a chess engine on x-lang
;
; ## chess/base.x -- what the entry and the specs reach
;
; @author [Jon Ruttan](jonruttan@gmail.com)
; @copyright 2026 Jon Ruttan
; @license MIT No Attribution (MIT-0)

(import chess/board PAWN KNIGHT BISHOP ROOK QUEEN KING WHITE BLACK FLAG-EP FLAG-CASTLE FLAG-DOUBLE
  pos-piece pos-side pos-castle pos-ep pos-half pos-full pos-king pos-copy pos-middle pos-end pos-phase pos-hash-lo pos-hash-hi
  piece-kind piece-colour piece-letter
  sq-file sq-rank sq-make sq-name sq-parse
  move-make move-from move-to move-promo move-flags move-uci move-parse-uci
  fen-start pos-from-fen pos-fen pos-key parse-int chess-roll
  attacked? in-check? gen-moves make! make-checked! unmake! legal-moves perft)
(import chess/search MATE evaluate search-best search-excluding best-move mate-score? mate-in)
(import chess/mate mate-find mate-forced)
(import chess/book polyglot-key polyglot-hex book-moves book-pick book-current book-use!)
(import chess/tables chess-env chess-cache-dir chess-config-dir chess-dir-make! tables-dir tables-allow-build! tables-load! tables-build! tables-loaded? tables-longest tables-men table-probe)
(import chess/san move-san moves-san move-parse)
(import chess/game game-new game-pos game-start game-fen game-moves game-play! game-undo! game-repeats game-result game-movetext
  game-pgn)
(import chess/player player-builtin player-start player-name player-builtin? player-think
  player-new-game! player-quit!)
(import chess/match match-run)
(import chess/tui tui-make tui-game tui-quit? tui-engine tui-depth tui-ms tui-slide-ms tui-analysing? tui-message!
  tui-engine-to-move? tui-report! tui-thinking-clear! tui-engine-played! tui-hint! tui-key! tui-loop-key? tui-draw!
  tui-puzzles! tui-puzzle-lines! tui-work! tui-scored! tui-unscored tui-suggest-wanted tui-suggestion! tui-suggested! tui-coach-wanted tui-coach-found!
  tui-view tui-sel tui-cues-take! tui-sound tui-music tui-music-volume tui-tick! tui-fell? tui-think-ms tui-think-times tui-pace)
(import chess/puzzle puzzle-make puzzle-fen puzzle-solution puzzle-title puzzle-ask puzzle-idea puzzle-rating puzzle-id
  puzzle-length puzzle-set puzzle-from-csv puzzle-judge puzzle-list-source puzzle-file-source
  puzzle-themes puzzle-mate-in puzzle-has? puzzle-filter puzzle-range puzzle-library puzzle-in? puzzle-lines puzzle-counts puzzle-count
  puzzle-file-lines puzzle-line-id puzzle-parsed puzzle-shuffled puzzle-one)
(import chess/record record-path record-load record-add! record-solved? record-played? record-best record-unsolved record-score)
(import chess/settings settings-path settings-load settings-store!)
(import chess/coach coach-inaccuracy coach-mistake coach-blunder coach-kind-name coach-piece-text coach-line-gain
  coach-gain-text coach-does coach-verdict coach-verdict-text coach-judge coach-passed coach-threat coach-idea
  coach-terms coach-meaning coach-line-terms coach-judge-terms coach-threat-terms)
(import chess/openings openings-key openings-path openings-notes-path openings-load openings-notes-load openings-family
  openings-of openings-note)
(import chess/clock clock-control clock-control-text clock-make clock-base clock-increment clock-running clock-left
  clock-start! clock-stop! clock-moved! clock-undo! clock-fallen? clock-text clock-low? clock-budget clock-togo)
(import chess/daily daily-url daily-path daily-fetch daily-from-text daily-get)
(import chess/app app-run)
(import chess/gui gui-make gui-draw! gui-at gui-tip gui-canvas gui-width gui-height gui-square gui-scale)
(import chess/sound sound-voices sound-render sound-make sound-play! sound-close!)
(import chess/music music-notes music-make music-pump! music-close! music-blocks)
(import chess/window window-run)
(import chess/show show-board)
(import chess/engine engine-start engine-quit! engine-name engine-send! engine-line engine-ready!
  engine-option! engine-new-game! engine-think engine-info-report)
(import chess/uci chess-version uci-run uci-think-ms)
(import chess/play play-run)
(import chess/cli chess-main chess-options)

(provide chess/base
  PAWN KNIGHT BISHOP ROOK QUEEN KING WHITE BLACK FLAG-EP FLAG-CASTLE FLAG-DOUBLE
  pos-piece pos-side pos-castle pos-ep pos-half pos-full pos-king pos-copy pos-middle pos-end pos-phase pos-hash-lo pos-hash-hi
  piece-kind piece-colour piece-letter
  sq-file sq-rank sq-make sq-name sq-parse
  move-make move-from move-to move-promo move-flags move-uci move-parse-uci
  fen-start pos-from-fen pos-fen pos-key parse-int chess-roll
  attacked? in-check? gen-moves make! make-checked! unmake! legal-moves perft
  MATE evaluate search-best search-excluding best-move mate-score? mate-in mate-find mate-forced
  polyglot-key polyglot-hex book-moves book-pick book-current book-use!
  chess-env chess-cache-dir chess-config-dir chess-dir-make! tables-dir tables-allow-build! tables-load! tables-build! tables-loaded? tables-longest tables-men table-probe
  move-san moves-san move-parse
  game-new game-pos game-start game-fen game-moves game-play! game-undo! game-repeats game-result game-movetext
  game-pgn player-builtin player-start player-name player-builtin? player-think player-new-game! player-quit!
  match-run tui-make tui-game tui-quit? tui-engine tui-depth tui-ms tui-slide-ms tui-analysing? tui-message!
  tui-engine-to-move? tui-report! tui-thinking-clear! tui-engine-played! tui-hint! tui-key! tui-loop-key? tui-draw!
  tui-puzzles! tui-puzzle-lines! tui-work! tui-scored! tui-unscored tui-suggest-wanted tui-suggestion! tui-suggested! tui-coach-wanted tui-coach-found!
  tui-view tui-sel tui-cues-take! tui-sound tui-music tui-music-volume tui-tick! tui-fell? tui-think-ms tui-think-times tui-pace sound-voices sound-render sound-make sound-play! sound-close! music-notes music-make music-pump! music-close! music-blocks gui-make gui-draw! gui-at gui-tip gui-canvas gui-width gui-height gui-square gui-scale window-run
  puzzle-make puzzle-fen puzzle-solution puzzle-title puzzle-ask puzzle-idea puzzle-rating puzzle-id
  puzzle-length puzzle-set puzzle-from-csv puzzle-judge puzzle-list-source puzzle-file-source
  puzzle-themes puzzle-mate-in puzzle-has? puzzle-filter puzzle-range puzzle-library puzzle-in? puzzle-lines puzzle-counts puzzle-count
  puzzle-file-lines puzzle-line-id puzzle-parsed puzzle-shuffled puzzle-one
  record-path record-load record-add! record-solved? record-played? record-best record-unsolved record-score
  settings-path settings-load settings-store!
  coach-inaccuracy coach-mistake coach-blunder coach-kind-name coach-piece-text coach-line-gain
  coach-gain-text coach-does coach-verdict coach-verdict-text coach-judge coach-passed coach-threat coach-idea
  coach-terms coach-meaning coach-line-terms coach-judge-terms coach-threat-terms
  openings-key openings-path openings-notes-path openings-load openings-notes-load openings-family openings-of openings-note
  clock-control clock-control-text clock-make clock-base clock-increment clock-running clock-left
  clock-start! clock-stop! clock-moved! clock-undo! clock-fallen? clock-text clock-low? clock-budget clock-togo
  daily-url daily-path daily-fetch daily-from-text daily-get
  app-run
  show-board chess-version uci-run uci-think-ms play-run chess-main chess-options
  engine-start engine-quit! engine-name engine-send! engine-line engine-ready!
  engine-option! engine-new-game! engine-think engine-info-report)
