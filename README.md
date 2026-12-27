# Divergence Clock for Mac

A small macOS app (and a command-line tool) for controlling a **Neonworks Divergence Clock** — the
eight-tube nixie clock — over Bluetooth LE. The clock ships with an Android-only setup app; this
does the same job from a Mac.

![The app](docs/screenshot.jpg)

This is an unofficial project and is not affiliated with Neonworks. The protocol was worked out by
reading the vendor's Android app so that the clock could be used from another platform. No vendor
code is included.

## What it does

- **Display:** time or rolling digits
- **Clock time:** sync to the Mac's time, or set any date and time
- **Base light:** colour wheel, intensity slider and presets, sent to the clock as you change them
- **Back to how it was:** one button that re-syncs the time, returns to the standard time display
  and turns the base light off
- **Advanced:** send any raw command, reboot the clock, and a log of everything sent and received

The clock cannot report its own state, so the app highlights the last mode *it* sent rather than
what the clock is showing.

## Install

1. Download `DivergenceClock-<version>.zip` from the [Releases](../../releases) page and unzip it.
2. Move **Divergence Clock** to Applications and open it.
3. The app is not notarized by Apple, so macOS blocks the first launch. Open
   **System Settings → Privacy & Security**, scroll down, and choose **Open Anyway**.
4. Allow Bluetooth when macOS asks. The app then finds the clock by itself; the clock needs to be
   powered on and within Bluetooth range.

Requires macOS 14 or later. The release is a universal build; it has only been run on Apple Silicon.

## Build it yourself

Xcode is not required, only the Command Line Tools (`xcode-select --install`).

```bash
./build-app.sh
```

That produces `Divergence Clock.app` in this folder. `OUT=dist UNIVERSAL=1 ./build-app.sh` builds
the Apple Silicon + Intel version used for releases.

## Releases

Releases are built by GitHub Actions, not by hand. Pushing a tag such as `v1.2.3` runs
[`.github/workflows/release.yml`](.github/workflows/release.yml), which builds the universal app
from that commit, stamps it with the tag's version, and publishes it with its SHA-256.

```bash
git tag v1.2.3
```

```bash
git push origin v1.2.3
```

## Command-line tool

`neonclock.py` does the same things from a terminal, which is handy for scripts.

```bash
./setup-cli.sh          # once: Python environment + a helper app that holds the Bluetooth permission
./clock scan            # find the clock (it advertises as NEONWORKS)
./clock use <address>   # remember it
./clock sync            # set the clock to this Mac's time
./clock color 0 26 0    # base light: red green blue, each 0-31
./clock --help
```

macOS only lets a process use Bluetooth if the app responsible for it declares why, so `./clock`
runs the Python tool inside a tiny helper app, `Clock Bridge.app`, that makes that declaration.
Quit the Mac app before using the command line: only one of them can hold the connection.

## Protocol

The clock is a Bluetooth LE serial bridge.

| | |
|---|---|
| Advertised name | `NEONWORKS` |
| Service | `FFF0` |
| Commands (write) | `FFF2` |
| Replies (notify) | `FFF1` |

A command is ASCII text. The vendor app sends the text followed by the same number of zero bytes,
and these tools do the same. The clock answers an accepted command with `RIM:OK`.

| Command | Meaning | Status on the author's clock |
|---|---|---|
| `TIMT` | Show the time | works |
| `TIMY` | "Date Display" in the vendor app | accepted, but freezes the display until `TIMT` is sent; no date is shown, so the Mac app does not offer it |
| `TIMG1` | Standard time layout, `HH.MM.SS` | works |
| `TIMG2` | "Divergence" layout: the time shown as a `1.xxxxxx` style number that counts up | works |
| `TIMS` + `YYMMDD` + weekday + `HHMMSS` | Set date and time. Weekday is 1 (Monday) to 7 (Sunday) | works |
| `TIMR2` | Rolling digits | accepted |
| `TIMR1` | Random divergence numbers, one second each | not tried |
| `TIML` + `RRBBGG` | Base light. Three two-digit values, each `00`–`31`, in the order red, **blue**, green | works; the middle value is confirmed to be blue, red/green order is taken from the vendor app's hint text |
| `TIMO1` / `TIMO0` | The vendor app's "Divergence Start" switch | not tried |
| `TIMRe` | Reboot | not tried |
| `TIMK` | Sent by the vendor app when its advanced field is left empty; meaning unknown | not tried |

The clock also sends `ERR:DS18B20Init fail` about once a second on the reply channel when it has
no temperature sensor fitted. The tools ignore it.

There is no known command for hiding the seconds or blanking individual tubes, and none that
shows the date on this hardware.

## Licence

MIT. See [LICENSE](LICENSE).
