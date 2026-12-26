# Corner Clock

Move your mouse to the bottom right corner and the time appears in the middle of the screen. Move away and it's gone.

**Website:** https://obliviex.github.io/corner-clock/

**Mac app:** [Corner-Clock.dmg](https://github.com/Obliviex/corner-clock/releases/latest/download/Corner-Clock.dmg) (Apple Silicon, macOS 13 or later)

```bash
./build.sh        # makes build/Corner Clock.app and build/Corner-Clock.dmg
```

- `CornerClock.swift`: the corner, the clock and the menu
- `Themes.swift`: how the time can look, and the window to pick from
- `Update.swift`: finding, checking and installing updates, by itself unless that is turned off in the menu
- `icon.swift`: draws the icon
- `site/`: the website, published by GitHub when `main` changes

To release a version, raise `CFBundleShortVersionString` and `CFBundleVersion` in `Info.plist`, run `./build.sh`, and
attach `Corner-Clock.dmg` to a GitHub release tagged like `v1.0.1`. Lines starting with `- ` in the notes show up in
the app, except those under "Good to know".
