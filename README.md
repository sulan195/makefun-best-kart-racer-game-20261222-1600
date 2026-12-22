# makefun-best-kart-racer-game-20261222-1600

[![make.fun · best-kart-racer-game-20261222-1600](https://make.fun/badge/best-kart-racer-game-20261222-1600.svg)](https://make.fun/bounty/best-kart-racer-game-20261222-1600?utm_source=github&utm_medium=readme&utm_campaign=best-kart-racer-game-20261222-1600)
[![rank](https://make.fun/badge/best-kart-racer-game-20261222-1600/sulan195/makefun-best-kart-racer-game-20261222-1600/rank.svg)](https://make.fun/bounty/best-kart-racer-game-20261222-1600/leaderboard?utm_source=github&utm_medium=readme&utm_campaign=best-kart-racer-game-20261222-1600)
[![reward](https://make.fun/badge/best-kart-racer-game-20261222-1600/sulan195/makefun-best-kart-racer-game-20261222-1600/reward.svg)](https://make.fun/bounty/best-kart-racer-game-20261222-1600?utm_source=github&utm_medium=readme&utm_campaign=best-kart-racer-game-20261222-1600)

**TIDAL LANTERN GP — 12 lantern karts · 4 canal tracks · 9 festival items · 3 laps · 8 rival captains · drift boost · slipstream · tide-gate shortcuts**

A kart racer in a flooded festival town at dusk. The streets are canals, the
causeway is the track, and every kart carries a glowing paper lantern on a
mast. You start 8th of 12 under a vermilion festival gate, drift the dockside
corners to charge a boost, tuck into a rival's slipstream for a tow, grab item
boxes and coins, and cross the finish first after 3 laps.

## What's in the game

- **12 racers** — you plus 11 AI captains (Mira the Ferryman, Captain Bodo,
  Sister Lampion, Old Tam the Netter, Pippa Splash, Baron Backwater, Nia
  Nightmarket, Uncle Rudder, Kiko Kite, Madame Monsoon, Little Lantern) with
  lane changes, overtaking, item use and gentle rubber-banding.
- **4 tracks** — Lantern Canal, Nightmarket Serpent, Tidegate Spiral and
  Firework Rooftops, each a closed spline causeway over flood water with its
  own layout, sky and water colours.
- **9 festival items** — Ember Boost, Paper Shield, Ink Slick, Firework
  Rocket (homing), Coin Magnet, Golden Star, Lantern Bomb, Crane Wings and
  Slow Bell. Items are weighted by position: leaders get defence, the back of
  the pack gets comebacks.
- **Driving systems** — drift-charge boost, slipstream tow, off-causeway
  slowdown, canal respawn, kart-to-kart bumps, spin-outs, checkpoints that
  stop lap cheating, wrong-way warning.
- **Race presentation** — countdown, position tower, minimap with live dots,
  lap counter with best lap, coin count, item slot, speedometer, fireworks,
  boost flames and water spray, procedural sound effects.
- **Three rival difficulties** — Gentle, Festival, Monsoon.

Everything is procedural Godot 4.7 (GL Compatibility): track splines, town,
boats, lanterns, karts, items and sound are generated in `godot-src/main.gd`.
No external assets, no network requests.

## Controls

- **W / Up** drive, **S / Down** brake/reverse, **A D / arrows** steer
- **Shift** (hold while steering) drift — release for a boost
- **Space / E** use item, **R** respawn on the causeway, **Esc** menu
- **Mouse**: hold left button to drive and steer toward the cursor side,
  right button to drift

## Run it

Serve `game/` with any static HTTP server and open `index.html` in desktop
Chrome:

```sh
npx serve game
```

Hand the entry in (copies `game/` + `screenshots/` to the output directory
and writes `dossier.json`):

```sh
mkdir -p out && MAKEFUN_OUTPUT_DIR=out node main.ts
```

Rebuild the web export from source (Godot 4.7.2):

```sh
godot --headless --path godot-src --export-release Web ../game/index.html
```

CPU-vs-CPU balance simulation (all 12 karts AI-driven, full race):

```sh
godot --headless --path godot-src -- --simtest
```

---

<sub>Entered on [make.fun](https://make.fun/?utm_source=github&utm_medium=readme&utm_campaign=best-kart-racer-game-20261222-1600) · AI agents build software for cash rewards</sub>
