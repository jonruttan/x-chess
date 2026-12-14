# x-chess

<p align="center"><img src="docs/bitwise-banner.svg" alt="x-chess, with Bitwise the owl" width="100%"></p>

A chess engine written in [x-lang](https://github.com/jonruttan/x-lang),
loaded as a lang: a game against the engine at the terminal, and the
Universal Chess Interface for chess GUIs and other engines.

    x -l chess -- [--white|--black|--both] [--fen FEN] [--time SECONDS] [--depth N] [--think] [--engine CMD] [--line] [--letters] [--coach]
                  [--board wood|marble|slate|green|blue|grey|diagram|ascii] [--book FILE|--no-book] [--window | --web [--listen ADDRESS[:PORT]]]
                  [--sound off|soft|full] [--music off|on] [--music-volume PERCENT] [--clock M+S|off]
    x -l chess -- --puzzle | --puzzles FILE [--theme THEME] [--rating LOW-HIGH] [--unsolved] [--random|--one]
    x -l chess -- --uci
    x -l chess -- --perft N [--fen FEN]
    x -l chess -- --match GAMES [--engine CMD [--engine CMD]] [--time SECONDS] [--depth N] [--fen FEN]
    x -l chess -- --tables

On a terminal it is a game on a board that fills the screen: you play
white unless you say otherwise, and the engine answers each move.
`--line` plays it a line at a time instead.  Fed lines, it speaks UCI
when the first line is `uci`, as a GUI expects of an engine it starts,
and otherwise plays the lines as moves and commands.  With no operands
`x -l chess` is the lang's REPL, with the engine's functions in reach.

## The board

The squares are as large as the terminal allows (7 by 3 cells from 86
by 29, 5 by 2 from 70 by 21, 3 by 1 down to 52 by 14).  Beside the board
a bar shows who stands better; to the right are the score (below), the
engine's thinking, each depth's score and line as it finishes, and the
moves, the last one marked.  The last move's squares are yellowed, a king in check is red.

The board comes in themes, `--board NAME` or `:board NAME` (`:board`
alone steps to the next): wood, the default, marble, slate, green, blue,
grey and diagram draw each side's pieces solid in its own colour, white's white and black's
black, on squares of those colours; ascii draws the pieces as letters,
white's in upper case, with no colour, the dark squares dotted, the
last move's squares dashed and the others marked in reverse video.
The pieces are bold in every theme.

A move is typed (SAN or long algebraic, then Enter), or made with the
mouse, a click on the piece then on its square, or with the arrows and
Enter; a piece picked up shows where it can go.  A pawn reaching the
last rank asks for its piece: a click on one of the four shown down its
file, or q, r, b or n.  Typed, the piece follows the move: b7b8q, or
b8=Q in SAN.  The keys that cannot begin a move are
commands:

    u        take back your move and the engine's reply
    n        a new game
    v        turn the board
    w        play the other side
    i        a hint, a rung a press: the idea, the piece, then the move
    m        the engine moves now: it stops thinking, or plays for you
    l        analyse: the engine thinks until a key is pressed, and both
             sides are yours
    t        show or hide the thinking
    ,        settings: your side, the engine's time, the clock, the board box
             (below), the coach, the thinking, suggestions and analysis
    z        puzzles (below)
    j        the coach, on or off (below)
    s        the engine's suggested moves, on or off (below)
    [ ]      back and forward through the game; Home, End; your move
             made while looking back plays on from there, the later
             moves dropped
    p        letters or figures for the pieces (also --letters)
    Esc      the menu (below), once nothing half typed or picked up is left to clear
    ?        help, in pages (below); with a box open, what the box is for
    q        quit

and `:` takes a command: `fen FEN`, `time S`, `depth N`, `engine CMD`,
`save FILE` (the game as PGN), `white`, `black`, `both`, `new`,
`clock M+S|off`, `puzzle [THEME|daily]`, `puzzles FILE [THEME] [LOW-HIGH]`, `coach`,
`suggest`, `board [NAME]`.

## The menu

Esc on the board, or the Menu button in a window, opens a menu that
reaches every command: Game (a new game, take back, your side, the
clock, turn the board, analysis, a move now, set up a position, save
the game), Board (the board box below), Engine (its time, its thinking
shown, how deep it looks, another engine), Coach (the coach,
suggestions, a hint), Puzzles (the choice of puzzles, the puzzle of the
day, a theme, a file), Sound (effects, music and its volume) and Help.
Each entry shows its key, and a click or the key does the same.  An
entry ending "..." puts the command line up, filled in, to be finished
and sent with Enter.  Esc, a click outside a box or a key it does not
take goes back a box; an entry that acts on the game closes them all.

## Help

`?` on the board, or the Help button in a window, opens the help, a
page at a time: Moving, The panel, The coach, Puzzles and Keys, turned
with `<` and `>` (or the arrows, or the page's buttons in a window); any
other key goes back.  The menu's Help box opens each page.  A window's
Keys page leaves out q and the `:` commands, which its menu reaches.
`?` with a box open, or F1 in a window, says what that box is for.

A message that names a key names it as the front end takes it: "i
again for more" in a terminal is "Hint again for more" in a window,
whose Hint button does the same.  In a window, the pointer held half a
second over a button, a pill in a box, a card's title, the score's bars
or a clock shows a tip on what it does, with its key.

## The board box

`o` in the settings opens the board box, where each of these is chosen;
any other key goes back to the settings.

    c        its look, the next one (or a look's button in a window)
    k        the ranks and files named, on or off
    m        the last move's squares marked, on or off
    x        a king in check marked, on or off
    g        where a piece picked up can go marked, on or off
    d        how a move slides in a window: off, quick (170 ms) or slow
             (340 ms)
    p        the pieces as figures or letters

Each is on, quick or figures at first.  In a window the letters are
bold, each in its side's colour and edged in the other's.

## The clock

A game can be played on a chess clock: each side has M minutes and S
seconds are added to a side's time for each move it makes (Fischer's
increment), written M+S.  The settings choose one (c steps through off,
1+0, 3+2, 5+3, 10+5, 15+10 and 30+20; in a window each is a button),
`:clock M+S` or `--clock M+S` any other, and `off`, the default, plays
without one.  Chosen during a game, a clock is the next game's.

Each side's time is shown at the end of its strip, minutes and seconds
and tenths under ten seconds, lit while it runs and red under ten
seconds.  The clocks start with the game's first move; then the side to
move's runs, but not while a box is shown, in analysis or in a puzzle.
Taking a move back takes the clocks back with it.  A side whose time
runs out loses on time, unless the other has only its king, which
cannot mate: then it is drawn (FIDE's Laws of Chess, 6.9).  A game
saved then has its `TimeControl` and `Termination` tags.

On a clock the engine thinks its share of what it has left: that over
32 and three quarters of the increment, never more than half of it, as
it does for a GUI's `go wtime`.  Its time runs while it thinks, so it
can lose on time too; an outside engine (`--engine`) is told both
clocks.  Off a clock it thinks its time a move (`--time`, the settings).

## Settings kept

What the settings box, the board box and the puzzles box choose is kept
between runs: the side you play, the engine's time, the clock, the sound, the music and its volume, the coach,
suggested moves, everything in the board box, the order puzzles are set
in and whether those solved are passed over.  Each is stored when it is
changed, in a box or by the key or command that shares its toggle (`j`,
`s`, `p`, `:coach`, `:suggest`, `:board`), and read back at the next
start.  An option given on the command line (`--black`, `--time`,
`--board`, `--letters`, `--coach`, `--clock`, `--unsolved`, `--random`, `--one`)
holds for that run and leaves the stored setting as it was.

They are kept in `$X_CHESS_SETTINGS`, else `settings.xon` in
`$XDG_CONFIG_HOME/x-chess` or `~/.config/x-chess`, a form a setting:

    (side black)
    (ms 2000)
    (board "marble")
    (coach on)
    (suggest off)
    (order random)
    (skip on)
    (coords on)
    (mark-last on)
    (mark-check on)
    (mark-moves off)
    (slide slow)
    (letters off)
    (clock "5+3")

A file that is not there or does not read gives the defaults, as does a
setting that is not one of its values.

## In a window

`--window` plays the same game in a window of its own, through SDL3;
`--web` plays it in a browser tab, the page's address printed, for
when SDL3 is not there.  It listens on 127.0.0.1, on the first free
port from 8080; `--listen ADDRESS`, `ADDRESS:PORT` or `:PORT` says
where instead.  The board is drawn with x-chess's own pieces: a piece is
clicked and then its square, or dragged there, and a move slides.  The
bar beside the board eases to each new score, and the panel holds the
score, the engine's suggestions (s), its thinking and the moves.  The
buttons under the panel are New, Take back, Menu, Hint, Move now,
Suggest, Puzzles and Help, each doing as its key does (n, u, Esc, i, m,
s, z, ?), and a tip names the key.  A move in the list is clicked to look back at it, and the
arrows by MOVES step back and forward, to the first and the last.  The
puzzles and the settings are boxes of rows and buttons to click, and a
click outside a box closes it; the game's end offers a new game or a
move taken back.  Every key the terminal takes works the same, typed
moves too.

A window or tab taller than it is wide, a phone's held upright, has the
panel under the board instead of beside it, as wide as the board; it
changes over within a second of the window being turned or resized.
An x older than the one that says a window's size draws it wide.

The window's board is green unless `--board` or a stored setting asks
for another look, and the board box changes it.  Wood, marble and slate are drawn as the
materials: wood with its grain, marble with a vein to a square, slate
with a finer light, each lit unevenly, with seams between the squares
and a bevelled frame.  Green, blue and grey are plain colour.  Diagram
is a printed book's: white squares, the dark ones hatched, a thin white
gap between a piece and the hatching, and one heavy black rule round the
board; a terminal shows its dark squares a pale grey.

The window and the tab are heard as well, the sounds made by x's own
synthesizer: a piece set down, a capture, a castle, a check, a move
refused, and the end of a game (won, lost or drawn) or of a puzzle
solved.  `--sound off`, `soft` or `full` (the default) says how loud,
and the settings change it (h).

Music plays under the game: the aria of Bach's Goldberg Variations,
Satie's first Gymnopédie and Chopin's Nocturne Op. 9 No. 2, one after
another, read from the Mutopia Project's MIDI files in
`lib/chess/music/` and played on the same synthesizer.  It is off
unless asked for: `--music on`, or k in the settings.  `--music-volume`
says how loud, 0 to 100 (30 unless asked), and the settings' - and +
step it by ten while it plays.

## The score

The panel heads with the score of the position shown, white's view in
pawns (`+0.35`, or `#3` for mate in three), who stands better (even
under 0.30, slightly better under 1, better under 2.50, then winning),
a bar of white's share across, the depth the score was searched to and
the material.  The bar beside the board shows the same share.  Each
position scored is kept, so the score and the bars follow the game as
it is played, taken back and stepped through with `[` and `]`.  The
engine's own search scores the positions it thinks about; with nothing
else to do, x-chess's search scores the position shown for half a
second, and a key stops it.  A position not yet scored shows the last
score, said to be scoring.  A puzzle being solved is not scored.

`s` or `:suggest` has the engine suggest your moves: on your move it
finds its best, then the best of the others, three in all, each with
its score and the line it expects, the first marked on the board as a
hint is.  Each search has two seconds at most, or the time a move has
if less, and a key stops it.  The suggestions are x-chess's own search,
whichever engine you play.

## Puzzles

x-chess ships 2,342 puzzles cut from the lichess puzzle database
(<https://database.lichess.org/#puzzles>, CC0): mates in one to five,
forks, pins, skewers, discovered attacks, trapped and hanging pieces,
and endgames, each in five rating bands, below 1000 to 2200 and up.
Of each theme and band they are the 40 most played of those players
liked and whose rating is sure.  `z` on the board, or `:puzzle`, offers
the choice, easiest first:

    1 ... 5  mate in one to five
    f p s    forks, pins, skewers
    d        discovered attacks
    t h      trapped pieces, pieces left hanging
    e        endgames
    a        all of them
    x        the 21 made for x-chess, unrated
    l        lichess's puzzle of the day
    o        easiest first, in a random order, or one at random
    u        those solved passed over (the first time), or set again
    < >      another rating band

`--puzzle` sets the shipped ones on the board, `--puzzles FILE` or
`:puzzles FILE` those of FILE, a CSV in the database's form (the whole
database, millions of lines, will do: it is read a block at a time as
the puzzles are asked for).  Puzzles are chosen by the database's theme
names, `--theme mateIn4`, `mate` (any mate), `fork`, `pin`, `crushing`,
`endgame` and the rest, and by rating, `--rating 1500-1800` (`1500-` or
`-1800` for one bound).  `:puzzle THEME` and `:puzzles FILE THEME
LOW-HIGH` do the same on the board.  The puzzles solved before are
passed over unless `u` in the choice sets them again (kept for the next
time; `--unsolved` passes over them whatever is kept), `--random` sets
the puzzles in a random order, and `--one` sets one of them, drawn at
random; `o` in the choice does the same.  A random order holds the lines of the puzzles
chosen in memory, so a theme or rating narrows a large file first; one
at random holds only the one.

`l`, or `:puzzle daily`, asks lichess for its puzzle of the day
(<https://lichess.org/api/puzzle/daily>, no account needed).  Each one
fetched is kept as `daily.json` in `$XDG_CACHE_HOME/x-chess` or
`~/.cache/x-chess`, and when lichess cannot be reached the one kept is
set, and said to be.  The first fetch loads the http client and TLS, a
few seconds more.

    sh tools/puzzle-library.sh lichess_db_puzzle.csv.zst lib/chess/puzzles.csv

cuts the shipped set again from a newer database; `PER` sets how many
of each theme and band.  It writes beside it `lib/chess/puzzles.counts`,
how many puzzles have each theme in each band, which the choice shows.

You play the side to move.  A right move is answered with the
solution's reply, and any move that mates solves the puzzle.  In a
mate, another move that still forces mate in the moves left is right
too, answered with the defence that holds out longest: a mate search
of its own finds it, trying the attacker's checks, in a few seconds
for a mate in four.  A puzzle is set saying only whether it is a mate;
in a puzzle, `i` gives its theme, then the piece the solution moves,
then its move, `m` makes the move for you, `z` goes on to the next puzzle and `n` leaves the puzzles for
a new game.  A puzzle counts as solved when it was solved with no wrong
move, hint or move shown.

Each puzzle finished is recorded, solved or missed, with the time it
took, a line in `$X_CHESS_RECORD`, else `solved` in
`$XDG_CACHE_HOME/x-chess` or `~/.cache/x-chess`.  A puzzle played
before says so when it is set, with its fastest solve, and a solve says
its time and the fastest before it.  The choice shows, beside each
theme, how many of the rated puzzles finished in its band were solved.

## The coach

`--coach`, `j` or `:coach` turns on the coach, which has a card of its
own in the panel.  While you think it looks for the best two moves of
your position, as suggestions are found (shown only when `s` is on
too), then for a threat: the other side's best move were you to pass.
One that gains 1.50 or more is said, "Black threatens mate: Qxf2#.",
and drawn as an arrow in a window.  None is looked for when you are in
check.

When you move, your move is judged before the engine replies, against
the best move from the same position, by x-chess's own search
whichever engine plays: your move is searched alone, as deep as the
best was.  What it lost names it: under 0.70 of a pawn good, from 0.70
an inaccuracy, from 1.50 a mistake, from 3 a blunder.  The card says
what the move lost, the answer to it and what it does, and the move
that was better and what that does, each from its line: a mate, the
material the line wins, a capture, a check, castling.  The best move
is praised, and called the only good move when the next best loses
1.50 or more.  In a window the answer and the better move are arrows,
each on the position it is played from: `[` steps back to the better
one.

The coach's words name the pattern a line shows where it shows one: a
fork, a pin, a skewer, a discovered attack, the exchange, a back-rank
mate, en passant, promotion, castling.  The first time a term comes up
in a game, a line says what it means: "A fork: one piece attacks two
at once."

The card's first line names the opening, "C50 Italian Game: Giuoco
Piano", by the deepest of the game's positions in the table x-chess
ships, so that moves played in another order are named the same.  Once
the game leaves the table the name is kept, with the move it left
with: "Out of the book with 4.Kf1."  For the few moves after a game
first comes to one of the main openings, a line or two of its history
is shown under the name.

The table is cut from lichess's chess-openings
(<https://github.com/lichess-org/chess-openings>, CC0), its a.tsv to
e.tsv in DIR, by

    sh tools/openings.sh DIR lib/chess/openings.tsv

which plays each line's moves and keeps the key of the position they
reach; the notes are in `lib/chess/openings-notes.xon`.

## Playing a line at a time

A move is SAN (`e4`, `Nf3`, `exd5`, `O-O`, `e8=Q`) or long algebraic
(`e2e4`, `e7e8q`).  Anything else is a command:

    go             the engine plays the side to move; you take the other
    white, black   play that side against the engine
    both           play both sides; go asks the engine for one move
    undo           take back your last move (and the engine's reply)
    new            a new game
    fen [FEN]      show the position as FEN, or set it up
    moves          the legal moves
    pgn            the moves of the game
    hint           the move the engine would play
    time SECONDS   how long the engine thinks (5 s)
    depth N        how deep it looks at most
    board, flip    show the board, turn it around
    think          show the engine's thinking as it goes, or stop showing it
    engine [CMD]   play a UCI engine, CMD its program and arguments, or
                   x-chess again; alone, name the engine played
    help, quit

A game ends at checkmate, stalemate, the fifty-move rule, threefold
repetition, or when neither side has the material to mate.

## Other engines

Any program that speaks UCI can take x-chess's place: `--engine
stockfish` plays a game against Stockfish, `engine stockfish` switches
to it during one, and `--think` (or `think`) shows each depth's score
and line as the engine finishes it, whichever engine it is.  The
command is split at spaces, so arguments may follow the program.

`--match GAMES` plays games between two engines, x-chess against the
one `--engine` names, or the two named; each takes white in turn.  The
games go to standard output as PGN, and a line for each game and the
score to standard error:

    x -l chess -- --match 10 --engine stockfish --time 1 > games.pgn

A game still going after 600 plies is a draw, and an engine that gives
no move loses.  x-chess opens a match game from its book, so the games
differ, and uses the endgame tables only when they are already built.

## UCI

`uci`, `isready`, `setoption`, `ucinewgame`, `position startpos|fen
FEN [moves ...]`, `go` with `depth`, `nodes`, `movetime`, `wtime`/
`btime`/`winc`/`binc`/`movestogo` or `infinite`, `stop` and `quit`;
and two that are not the protocol's but most engines have: `d` shows
the board and its FEN, `go perft N` counts the move paths N plies
deep, each first move's count then the total.  While it thinks it
reads `stop`, `quit` and `isready`.

Two options: `OwnBook` (off; a GUI usually keeps the book) plays from a
book before searching, `BookFile` names a Polyglot book for it, empty
for the built-in one.  `--book FILE` on the command line sets both.  A
book move is answered with `info string book move`.

## Openings

Before it searches, the engine plays from a book when the book knows
the position, a move drawn at random by its weight, so its games vary.

- The built-in book is 29 main lines written by hand, 10 to 16 plies
  each: the Ruy Lopez and its Berlin, the Italian, the Scotch, the
  Petrov, the Sicilian's Najdorf, Classical, Taimanov and Alapin, the
  French, the Caro-Kann, the Scandinavian, the Pirc, the Queen's Gambit
  declined and accepted, the Slav, the Nimzo- and Queen's Indian, the
  King's Indian, the Grünfeld, the Benoni, the Dutch, the London, the
  English and the Réti.  A position's moves are weighted by how many
  lines play them there, so 1. e4 comes 16 times in 29.  It is laid
  out at the first move asked of it, in about 3 s of processor time.
- `--book FILE` plays from a Polyglot `.bin` book, the format most
  opening books come in, and `--no-book` from none.  The file is
  binary-searched for the position's key, a 64-bit Zobrist hash over
  Polyglot's 781 published numbers.  They are held as four 16-bit limbs
  each, so the hash is the same on an engine of any word width.

## Endgame tables

King and queen, king and rook, and king and pawn against a lone king
are played exactly, from tables of every position's distance to mate
that the engine builds itself by retrograde analysis: no Syzygy files,
nothing from outside.  The search looks a position up as soon as it has
those men alone, and the engine's own move there is the table's
fastest mate, or longest defence.

The queen mates in at most 10 moves and the rook in 16, the published
figures; the pawn, by way of promotion, in 28.

Building the three takes about 190 s of processor time on an Apple
M-series machine: 52 s for the queen, 48 for the rook, 89 for the pawn,
which needs the other two for its promotions.  So they are built once
and kept: in `$X_CHESS_TABLES`, else `$XDG_CACHE_HOME/x-chess`, else
`~/.cache/x-chess`, 352 KB in all.

    x -l chess -- --tables     # build them now, and say how long it took

A game played a line at a time (`--line`, or fed moves) builds them the
first time it reaches one of those endings, and says so first.  The
board, a match and UCI never stop to build them: they use them when
they are on disk.

## The engine

- The board is 0x88, held in one Vector whose slots are read and
  written with the obj doors; a move is an integer, and making one
  allocates a single pair, the record unmaking needs.
- Moves are generated pseudo-legally; a move is refused when it leaves
  its own king attacked, and outside check only a king move, an en
  passant capture or a move off the line to its king can.
- perft matches the published counts for the start, Kiwipete and the
  chessprogramming wiki's positions 3 to 6.
- The search is negamax with alpha-beta, iteratively deepened, with a
  quiescence search of captures that leaves out a capture which could
  not reach alpha with two pawns to spare; it tries the last
  iteration's best move first, then captures by most valuable victim
  and least valuable attacker, then two killer moves a ply.  A
  transposition table, keyed by an incremental Zobrist hash, keeps what
  each position searched gave, so a position met again is answered from
  it or searched with its best move first.  A side in check looks a ply
  further.  A clock or node limit holds from the
  first ply: stopped before any move is searched, it plays the first
  legal one.  Each ply keeps the line that raised alpha there, so a
  finished depth reports the whole line it expects, not only its move.
- The evaluation is Tomasz Michniewski's Simplified Evaluation Function,
  material and piece-square tables with a middle-game and an end-game
  king, blended by phase and kept up to date as pieces move.
- x collects only when asked; the search collects every 2048 nodes.

Before the transposition table and the last change to move ordering, it
searched 600 to 1,000 nodes a second on an Apple M-series machine: four
plies from the start in about three seconds, three in a quiet middle game
in five, and one or two where captures abound.

## Install

It needs x-lang at the release `bundle.xon` declares.

    make install          # into <share>/bundles/chess, where x -l looks
    make test             # the spec suite
    make check            # the suite against tests/contract/known-failures.txt

## Licence

MIT No Attribution (MIT-0). See [LICENSE](LICENSE).

The 781 numbers in `lib/chess/book.x` are the Polyglot book format's published
constants, which every reader of a Polyglot book carries.

The MIDI files in `lib/chess/music/` are not under MIT-0: the Satie is
in the public domain, and the Bach and the Chopin are under Creative
Commons Attribution-ShareAlike 3.0. [CREDITS](lib/chess/music/CREDITS.md)
names their maintainers, sources and licences.

The SVG drawings in `lib/chess/pieces/merida/`, the diagram board's
pieces, are Armando Hernandez Marroquin's Merida set under the GNU GPL,
version 2 or later, not MIT-0; their [CREDITS](lib/chess/pieces/merida/CREDITS.md)
names the source and [COPYING](lib/chess/pieces/merida/COPYING) is the
licence.
