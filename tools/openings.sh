#!/bin/sh
# openings.sh DIR TSV
#
# Cuts the opening table x-chess ships from lichess's chess-openings
# (https://github.com/lichess-org/chess-openings, CC0): DIR holds its
# a.tsv to e.tsv, each line ECO, name and PGN.  Each line's moves are
# played from the start, and TSV (lib/chess/openings.tsv) gets a line
# each of ECO, name and the key of the position they reach, so that a
# game is named by its position, however its moves came to it.
#
# X names the x to run (x on PATH unless set); x-chess must be installed
# for it, or the x tree given the bundle another way.  A run takes a few
# minutes and about 3 GB of memory at its peak.

dir=$1
tsv=$2
if [ -z "$dir" ] || [ ! -d "$dir" ] || [ -z "$tsv" ]; then
	echo "usage: openings.sh DIR TSV" >&2
	exit 2
fi

here=$(cd "$(dirname "$0")" && pwd)
OPENINGS_IN="$dir/a.tsv $dir/b.tsv $dir/c.tsv $dir/d.tsv $dir/e.tsv" OPENINGS_OUT="$tsv" \
	"${X:-x}" -q -l chess -f "$here/openings.x"
