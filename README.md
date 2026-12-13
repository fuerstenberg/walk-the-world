<p align="center">
  <img src="docs/media/icon.png" width="128" alt="Walk the World app icon: a running shoe on a globe">
</p>

<h1 align="center">Walk the World</h1>

<p align="center">
  Walk through Google Street View at the pace of your own steps.<br>
  A native macOS app for Bluetooth walking pads.
</p>

<p align="center">
  <a href="docs/media/demo.mp4"><img src="docs/media/demo.gif" width="720" alt="Walk the World in action: starting the belt and walking through Brooklyn, London, Times Square and Positano"></a>
  <br>
  <a href="docs/media/demo.mp4"><b>▶ Watch the full video</b></a> (1 minute, no sound)
</p>

Put your walking pad under the desk, pick a place on Earth and start walking. The app reads the belt speed over
Bluetooth and moves Street View forward as you walk. You can also start, stop and change the speed of the belt from the
app, even while you work in another window.

> [!NOTE]
> The app's interface is in German for now. [Translating it](#make-it-your-own-with-claude) is a good first change for a fork.

## Features

- **Real pace:** Street View advances with the distance you actually walk, optionally up to 5× faster.
- **Go anywhere:** search for a place, jump to a random one, or continue where you stopped.
- **Choose your way:** pick a direction at intersections with the arrow keys or global shortcuts.
- **Belt control:** start, stop and change the speed from the app.
- **Live stats:** speed, distance, time, steps and energy. Steps are estimated from your height.
- **Profiles:** separate history and last location for everyone in the household.
- **History:** every walk with its route on a map.
- **Simulator:** try everything without a walking pad.

## Screenshots

| | |
| --- | --- |
| ![Walking towards the Eiffel Tower in Paris](docs/media/walk-paris.jpg) | ![Walking past Big Ben in London](docs/media/walk-london.jpg) |
| ![Walking through Positano in Italy](docs/media/walk-positano.jpg) | ![Walking through Brooklyn in New York](docs/media/walk-brooklyn.jpg) |
| ![Choosing a starting point](docs/media/start.png) | ![Choosing a profile](docs/media/profiles.png) |

![Walk history with a route through London on the map](docs/media/history.png)

The video and screenshots show the simulated belt and made-up profiles. Street View runs at 5× speed, and loading pauses
are cut from the video.

## Supported walking pads

| Walking pad | Status |
| --- | --- |
| **Sportstech sWalk Fold** | Tested. Reading data and controlling the belt both work (1 to 6 km/h). |
| Other FTMS treadmills | May work, but untested. The app connects to any device that advertises the FTMS service. |
| Pads with a proprietary protocol only | Not supported |

### Bluetooth technology

The app uses **Bluetooth Low Energy** and the standard **Fitness Machine Service (FTMS)**, through Apple's
CoreBluetooth. It needs no vendor app or cloud account for the belt.

| UUID | Name | Used for |
| --- | --- | --- |
| `0x1826` | Fitness Machine Service | Finding the belt |
| `0x2ACD` | Treadmill Data | Speed, distance, time and, if the belt sends it, energy |
| `0x2AD4` | Supported Speed Range | Lowest and highest allowed speed |
| `0x2AD9` | Fitness Machine Control Point | Start, stop and target speed |

To check another pad, run the included scanner. It only listens:

```bash
Tools/BLEScan/scan.sh
```

With `--connect` it also connects and records raw data, without sending any control commands:

```bash
Tools/BLEScan/scan.sh --connect
```

The [scan of the sWalk Fold](docs/superpowers/specs/ble-scan-result.md) (in German) shows what a result looks like.

> [!CAUTION]
> This app controls a real motor. It never starts the belt when connecting, only when you tell it to. Keep the safety key
> or remote within reach, stand next to the belt when you test changes, and quit other apps that control it.

## Getting started

You need a Mac with macOS 14 or later, [Xcode](https://developer.apple.com/xcode/) and
[XcodeGen](https://github.com/yonaskolb/XcodeGen).

```bash
brew install xcodegen
```

```bash
git clone https://github.com/fuerstenberg/walk-the-world.git
```

```bash
cd walk-the-world
```

Build and start the app:

```bash
./run.sh
```

No walking pad? Use the simulated belt, which keeps its data separate:

```bash
./run.sh --simulate
```

No Google key yet either? Google then shows inverted images with a notice:

```bash
./run.sh --simulate --no-key
```

### Google Maps key

Street View needs your own Google Maps API key.

1. [Create a project](https://console.cloud.google.com/projectcreate) in the Google Cloud Console and link a billing
   account. Google requires one even for free usage.
2. Enable the [Maps JavaScript API](https://console.cloud.google.com/apis/library/maps-backend.googleapis.com).
3. [Create an API key](https://console.cloud.google.com/google/maps-apis/credentials). Restrict it to the Maps JavaScript
   API and to the website `https://walk-the-world.localhost/*`.
4. Set a low daily limit under [Quotas](https://console.cloud.google.com/google/maps-apis/quotas) and a
   [budget alert](https://console.cloud.google.com/billing/budgets), so you don't get a surprise bill.
5. In the app, press <kbd>⌘</kbd> <kbd>,</kbd>, open **Google**, paste the key and click **Sichern** (Save).

The key is stored unencrypted in the app's preferences on your Mac and is never part of this repository. The app creates
one Street View panorama per launch and reuses it, to keep billable usage low. Check your own usage in the console after
your first long walk.

## Keyboard shortcuts

| Shortcut | Action |
| --- | --- |
| <kbd>←</kbd> <kbd>↑</kbd> <kbd>→</kbd> | Choose a direction at an intersection (app window in front) |
| <kbd>⌃</kbd><kbd>⌥</kbd> + <kbd>←</kbd> <kbd>↑</kbd> <kbd>→</kbd> | The same from any app |
| <kbd>⌃</kbd><kbd>⌥</kbd> + <kbd>Space</kbd> | Start or stop the belt |
| <kbd>⌃</kbd><kbd>⌥</kbd> + <kbd>+</kbd> / <kbd>−</kbd> | Change the speed by 0.5 km/h |
| <kbd>⌃</kbd><kbd>⌘</kbd> + <kbd>F</kbd> | Full screen |

You can change the global shortcuts in the settings under **Tastenkürzel** (Shortcuts).

## Make it your own with Claude

This app was built with [Claude Code](https://claude.com/claude-code), and you can adapt it the same way, even if you
don't write Swift.

1. [Fork this repository](https://github.com/fuerstenberg/walk-the-world/fork) and clone your fork.
2. [Install Claude Code](https://code.claude.com/docs/en/setup) and start it in the project folder:

   ```bash
   claude
   ```

3. Describe what you want. For example:

   > Translate the whole interface to English, including number and date formats.

   > My walking pad is a \<model\>. Run the Bluetooth scanner without sending control commands, tell me whether the app
   > can support it, and add support.

   > Show speed and distance in miles.

4. Ask Claude to run the tests, then try the change with `./run.sh --simulate` before you step on the belt.

### Where things are

| Path | Contents |
| --- | --- |
| [`App/UI`](App/UI) | Screens, stats bar and settings (SwiftUI) |
| [`App/AppModel.swift`](App/AppModel.swift) | Connects belt, Street View and storage |
| [`App/Bluetooth`](App/Bluetooth) | Bluetooth connection |
| [`App/StreetView`](App/StreetView) | Street View page and its Swift bridge |
| [`Packages/WalkCore`](Packages/WalkCore) | FTMS protocol, simulator, navigation and tracking |
| [`docs/superpowers`](docs/superpowers) | Original design and plan (in German) |

To support a belt with a different protocol, implement the `Treadmill` protocol in
[`Treadmill.swift`](Packages/WalkCore/Sources/WalkCore/Treadmill/Treadmill.swift).

### Tests

```bash
swift test --package-path Packages/WalkCore
```

```bash
xcodegen generate && xcodebuild test -scheme WalkTheWorld -destination 'platform=macOS'
```

## License

[PolyForm Noncommercial 1.0.0](LICENSE.md). You may use, change, fork and share this project for noncommercial purposes,
as long as you pass on the license and its copyright notice. Commercial use, including selling it, is not allowed.

Because of that restriction, the project is *source-available* rather than open source as defined by the
[Open Source Initiative](https://opensource.org/osd).

The license does not cover Google Street View and Apple Maps content, including what is visible in the images and the
video here. That content belongs to Google, Apple and their data providers. This project is not affiliated with Google,
Apple, Sportstech or Anthropic.
