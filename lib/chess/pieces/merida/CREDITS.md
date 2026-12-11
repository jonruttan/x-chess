# The printed pieces

The window's diagram board draws its pieces from these SVG files: the
Merida set by Armando Hernandez Marroquin, as the Lichess project
publishes it in
[lichess-org/lila](https://github.com/lichess-org/lila/tree/master/public/piece/merida)
(`public/piece/merida`, taken at commit fbb479c2b552, 2026-11-30).

The drawings are under the GNU General Public License, version 2 or
later, not x-chess's MIT-0; [COPYING](COPYING) is the licence's text.

The files are unchanged.  x-chess reads their paths and fills them with
the graphics library's SVG reader (x-lib-gfx's `gfx/svg`).
