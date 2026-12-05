# Snakes & Ladders for reMarkable (AppLoad)

A colourful Snakes & Ladders board game for the reMarkable Paper Pro Move (and other devices running [AppLoad](https://github.com/asivery/rm-appload)). Two to four players share the tablet, and each colour can be a human or a CPU player.

## Features

- Classic 10x10 board with colourful squares, 9 ladders and 10 snakes
- 2 to 4 players; each seat is set to Human, CPU or Off on the menu screen
- Tap the dice (or the big button) to roll
- When you land on a ladder or a snake, the pawn stops there first, then you tap to climb or slide
- No animations, so it behaves well on e-ink

## Rules

- Everyone starts off the board. Your first roll moves you onto that square number.
- Land on the bottom of a ladder to climb to its top. Land on a snake's head to slide down to its tail.
- Rolling a 6 gives you another roll.
- You must roll the exact number to land on square 100. If your roll is too high, you stay where you are.
- The first player to reach 100 wins.

## Requirements

- [xovi](https://github.com/asivery/xovi) with [AppLoad](https://github.com/asivery/rm-appload) installed on the tablet

## Install

1. Download `snakesladders-v1.0.0.zip` from the [Releases](../../releases) page and unzip it. You get a `snakesladders` folder.
2. Copy that folder to the tablet at `/home/root/xovi/exthome/appload/`. For example, with the tablet connected by USB and SSH enabled (replace the address if yours differs):

   ```
   scp -r snakesladders root@10.11.99.1:/home/root/xovi/exthome/appload/
   ```

3. On the tablet, open AppLoad and tap **Reload**. Snakes & Ladders appears in the list.

To update, delete the old `snakesladders` folder on the tablet, copy the new one, and tap **Reload**.

## Build from source

The app is a single QML file, `src/main.qml`. AppLoad loads it from a compiled Qt resource file, `snakesladders/resources.rcc`. After editing the QML, rebuild that file with Qt 6's `rcc` (for example, install `qt6-base-dev-tools` on Debian/Ubuntu):

```
sh src/build.sh
```

Then copy the `snakesladders` folder to the tablet as described above.

## Repository layout

```
snakesladders/      The app folder to copy to the tablet
  manifest.json       AppLoad manifest
  icon.png            Launcher icon
  resources.rcc       Compiled resources (contains main.qml)
src/
  main.qml            App source
  application.qrc     Resource list used by build.sh
  build.sh            Rebuilds snakesladders/resources.rcc
```

## License

MIT. See [LICENSE](LICENSE).
