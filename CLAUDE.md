# Neonworks Divergence Clock for Mac

A native SwiftUI app that controls a Neonworks Divergence Clock (8 nixie tubes) over Bluetooth LE.
The protocol was recovered from the NEONWORKS V1.2 Android app (a wrapped WeChat mini-program).
The app is the only way this repo talks to the clock: the Python command-line tool was removed in
1.1.0 at the owner's request. To send a one-off command, use the raw field under Advanced in the app.

## Protocol

| Sends | Meaning (from the vendor app's labels) | Seen working |
|---|---|---|
| `TIMT` | Show the time | works |
| `TIMY` | Vendor app's "Date Display" | acknowledged, but the owner saw the display freeze until `TIMT`; no date shown |
| `TIMG1` | Standard time layout (HH.MM.SS) | works |
| `TIMG2` | "DM" layout: time as a 1.xxxxxx style number counting up (owner saw it) | works |
| `TIMS` + YYMMDD + weekday(1-7, Mon=1) + HHMMSS | Set date and time | works |
| `TIMR1` | Random divergence lines, 1 s each | not tried |
| `TIMR2` | Sequential rollover display ("rolling digits") | acknowledged |
| `TIMO1` / `TIMO0` | The app's "Divergence Start" switch; exact effect unknown | not tried |
| `TIML` + RRBBGG, each 00-31 (wire order is red, blue, green) | Base LED colour | works; middle field = blue confirmed by the owner, red/green order taken from the app's "RBG" hint |
| `TIMRe` | "Divergence Reset": reboots the clock | not tried |

- Service `FFF0`; write to `FFF2`; replies arrive as notifications on `FFF1`. Advertised name `NEONWORKS`.
- Bytes on the wire are the ASCII text followed by the same number of zero bytes (the vendor app does this).
- The clock answers an accepted command with `RIM:OK`. It also repeats `ERR:DS18B20Init fail`
  (a missing temperature sensor) about once a second; that is normal and the app hides it.
- The clock cannot report its settings. Anything the app shows about the clock's state is what the app last sent.
- `TIMK` is what the vendor app sends when its advanced field is empty; its meaning is unknown, do not send it blind.
- No command for showing an arbitrary number, hiding the seconds or showing the date was found.
- The clock's USB-C port is power-only (checked with a data cable); there is no firmware access over USB or Bluetooth.

## The app

Source is in `app-src/`; build with `./build-app.sh` (Command Line Tools are enough, no Xcode).

- Layout: a picture of the clock, then two columns. Left: Time, and the clock-time card (sync / set).
  Right: Rolling digits, and the base-light card (colour wheel, intensity, presets, on / off).
  Advanced (raw command, reboot) and Log are in the footer.
- The owner does not want the divergence layout, random-number modes, a Date button (`TIMY` freezes
  this clock) or a Restore button in the app. Hiding the seconds was asked about and dropped.
- Look: the clock itself must match the real one (clear glass tubes, steel collars, dark base with
  an acrylic plate and brass NEONWORKS label), with no weathering. Everything around it is retro and
  grungy with a warm glow: worn painted steel, bakelite buttons, amber lamps, stencil lettering.
- `Tubes.swift` draws the clock in a `Canvas` from the pictures in `app-src/art`, which sit on pure
  black and are added to the scene (screen / plus-lighter blending). The lit numerals, the wire mesh
  in front of them and the base light are composited live.
- The base light preview imitates the real LEDs: 32 steps per channel, brightness that rises fast at
  low values, and three emitters side by side so mixed colours fringe. It was tuned by eye from one
  photo of the clock lit blue, so treat other colours as an approximation.
- The pictures were generated (Gemini 3 Pro Image through treg) and cut to size by
  `art-src/process.py`. `art-src/` holds the full-size sources and is not in git.
- The icon (`app-src/art/icon.png`) must keep the system's continuous-corner shape (a superellipse,
  824 px on a 1024 px canvas, with the template shadow). macOS 26 and later frame any other shape,
  including a plain rounded rectangle, in a grey plate. `NSWorkspace.shared.icon(forFile:)` shows
  how the system will render a built app's icon.
- While the app is open it holds the Bluetooth connection.
- `@State` is a macro in the macOS 27 SDK and its plugin ships only with Xcode; the code uses the
  `Stored` alias (in `Theme.swift`) for the same property wrapper instead.
- To look at a build without touching the installed app, render the window to a PNG from inside the
  app (`NSView.cacheDisplay`); the shell has no screen-recording permission.

## Repository

Published at github.com/marcinwyszynski/divergence-clock-mac.
Releases are built by GitHub Actions (`.github/workflows/release.yml`) when a `v*` tag is pushed;
never upload a hand-built zip. v1.0.0 predates the workflow and was built by hand.
Changes go through a branch and pull request, not straight to `main`.
`clock.json`, `backup.json`, `backup-photo.jpg` and `info-dump.json` may still exist locally from
the retired command-line tool; they are personal to one clock and are gitignored.
