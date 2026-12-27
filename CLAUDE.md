# Neonworks Divergence Clock control

This folder controls a Neonworks Divergence Clock (8 nixie tubes) over Bluetooth LE from this Mac.
The protocol was recovered from the NEONWORKS V1.2 Android app (a wrapped WeChat mini-program).

## How to send commands

Always go through `./clock`, never `python neonclock.py` directly for anything that touches Bluetooth:
macOS kills Bluetooth access from this app's shell, so `./clock` runs the tool inside `Clock Bridge.app`,
which holds the Bluetooth permission. The clock's address is saved in `clock.json`.

| Command | Sends | Meaning (from the app's labels) | Seen working |
|---|---|---|---|
| `./clock time` | `TIMT` | Show the time | acknowledged |
| `./clock date` | `TIMY` | Vendor app's "Date Display" | acknowledged, but the owner saw the display freeze until `TIMT`; no date shown |
| `./clock standard` | `TIMG1` | Standard time layout (HH.MM.SS) | acknowledged |
| `./clock dm` | `TIMG2` | "DM" layout: time as a 1.xxxxxx style number counting up (owner saw it) | works |
| `./clock sync` | `TIMS` + YYMMDD + weekday(1-7, Mon=1) + HHMMSS | Set clock to the Mac's time | acknowledged |
| `./clock settime 2010-07-28T12:56:00` | `TIMS...` | Set any date and time | not tried |
| `./clock refresh` | `TIMR1` | Random divergence lines, 1 s each | not tried |
| `./clock scroll` | `TIMR2` | Sequential rollover display ("rolling digits") | acknowledged (sent from the Mac app) |
| `./clock on` / `off` | `TIMO1` / `TIMO0` | The app's "Divergence Start" switch; exact effect unknown | not tried |
| `./clock color R G B` | `TIML` + RRBBGG, each 00-31 (wire order is red, blue, green) | Base LED colour | works; middle field = blue confirmed by the owner, red/green order taken from the app's "RBG" hint |
| `./clock reset` | `TIMRe` | "Divergence Reset": reboots the clock | not tried |
| `./clock raw CMD...` | as given | Any command string | |
| `./clock restore` | commands in `backup.json` | Return to the saved state | acknowledged |
| `./clock scan`, `./clock info` | nothing | Read-only: find devices, dump services | works |

The clock answers an accepted command with `RIM:OK`. It also repeats `ERR:DS18B20Init fail`
(a missing temperature sensor) about once a second; that is normal and hidden from output.

## Facts worth knowing

- Service `FFF0`; write to `FFF2`; replies arrive as notifications on `FFF1`.
- Bytes on the wire are the ASCII text followed by the same number of zero bytes (the app does this).
- The clock cannot report its settings. A backup is therefore the observed state plus the commands
  that recreate it (`backup.json`, with `backup-photo.jpg` as evidence). Before changing anything
  the backup does not cover (LED colour, the "Divergence Start" switch), ask the owner what it looks like.
- `TIMK` is what the app sends when its advanced field is empty; its meaning is unknown, do not send it blind.
- No command for showing an arbitrary number was found in the app.
- `./setup-cli.sh` creates `.venv` and rebuilds `Clock Bridge.app`.
  macOS may ask for Bluetooth permission again; the owner answers that prompt.

## The Mac app

`Divergence Clock.app` is a native SwiftUI app that talks to the clock directly (no Python).
Source is in `app-src/`; rebuild with `./build-app.sh` (Command Line Tools are enough, no Xcode).

- It offers Time, Rolling digits, sync / set time, base light, restore, and a raw command field
  under Advanced. The owner does not want the divergence layout or random-number modes in the app.
- Its restore point is a copy of `backup.json` taken at build time (`Contents/Resources/restore.json`),
  or `app-src/default-restore.json` when there is no `backup.json` (as in release builds).
- The base light card is a colour wheel plus intensity slider; changes are sent live.
- The owner asked about hiding the seconds; no known command does it and the idea was dropped.
- The Date button was removed in 1.0.2 because `TIMY` freezes this clock's display instead of showing a date.
- While the app is open it holds the Bluetooth connection, so `./clock` may not find the clock. Quit the app first.
- `@State` is a macro in the macOS 27 SDK and its plugin ships only with Xcode; the code uses the
  `Stored` alias (in `Theme.swift`) for the same property wrapper instead.

## Repository

Published at github.com/marcinwyszynski/divergence-clock-mac. `clock.json`, `backup.json`,
`backup-photo.jpg` and `info-dump.json` are personal to one clock and are gitignored.
Releases are built by GitHub Actions (`.github/workflows/release.yml`) when a `v*` tag is pushed;
never upload a hand-built zip. v1.0.0 predates the workflow and was built by hand.
Changes go through a branch and pull request, not straight to `main`.
