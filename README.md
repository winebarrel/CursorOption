# CursorOption [![CI](https://github.com/winebarrel/CursorOption/actions/workflows/ci.yml/badge.svg)](https://github.com/winebarrel/CursorOption/actions/workflows/ci.yml) [![AI Generated](https://img.shields.io/badge/AI%20Generated-Claude-orange?logo=anthropic)](https://claude.ai/claude-code)

CursorOption is a macOS toy that puts glowing orbs behind your mouse cursor.
The orbs retrace the exact path the cursor took, the way options trail the
player's ship in side-scrolling shooters, and they fire shots, lasers, and
missiles.

![](https://github.com/user-attachments/assets/1b7d6440-92ea-491d-842a-96d56114e3bb)

Everything is drawn on a transparent, click-through overlay, so it never gets in
the way of the apps underneath.

## Usage

Launch the app. It runs as a menu bar item with no Dock icon.

The menu bar icon has these items:

- **Fire**: **Auto Fire** shoots continuously. **Fire on Click** shoots one
  volley (and a missile, if on) each time you click the left mouse button.
- **Weapon**: **Normal Shot**, **Double** (a normal shot plus one diagonally
  up and to the right), or **Laser**. **Missile** can be switched on alongside
  any of them: missiles dive down and to the right, then crawl along the bottom
  edge of the screen.
- **Windows**: **Destroy Windows** (off by default) lets shots strike other
  apps' windows and knock them apart block by block, like a block-breaking
  game: each hit blacks out a block, and later shots fly through the holes
  into whatever is behind. The damage is only drawn on the
  overlay; the windows themselves are never touched, and their content is
  never read. A window that is moved, resized, or left alone for a minute is
  put back together, and **Repair Windows** clears everything.
- **Options**: how many orbs follow the cursor, from 1 to 4.
- **Pause** hides the orbs and stops all work until you choose it again.
- **Launch at Login** toggles starting CursorOption when you log in.
- **About** shows the standard about panel.
- **Quit** exits.

Your choices are remembered between launches.

Fire on Click only observes clicks; it does not consume them, and it needs no
Accessibility permission.
