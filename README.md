<img src="docs/images/icon.png" width="128" alt="TypePop app icon: a white T and a text cursor on an orange-to-magenta background">

# TypePop

**Every letter you type pops right next to your cursor. On your whole Mac.**

English · [한국어](README.ko.md)

TypePop is a tiny menu bar app that makes typing feel like a game. Each letter you type jumps out of the text cursor, hangs for a beat, and bursts into confetti, sparks, or pixels. It's like the "power mode" plugins for code editors, but it works in any app: your terminal, Safari, Notes, Slack.

It's free and open source, and **it never stores or sends what you type**.

<img width="760" src="docs/images/en/demo.gif" alt="Typing 'The quick brown fox jumps over the lazy dog' in a text editor: every letter pops above the cursor with confetti, a '30 COMBO!' badge appears, and Enter sets off a big 'BOOM!'. Then git commit in a terminal, where green code-like letters pop above the prompt">

## Install

With [Homebrew](https://brew.sh):

```bash
brew trust --cask devsehyeon/tap/typepop
brew install --cask devsehyeon/tap/typepop
```

(Homebrew 7 asks you to trust a third-party tap's cask once before installing it.)

Or with the install script, which downloads the latest release, checks that it's signed by this project and notarized by Apple, and moves it to Applications:

```bash
curl -fsSL https://raw.githubusercontent.com/devsehyeon/typepop/main/install.sh | bash
```

Or by hand: download `typepop.zip` from the [latest release](https://github.com/devsehyeon/typepop/releases/latest), unzip it, and move `TypePop.app` to Applications.

Requires macOS 14 or later. Runs natively on Apple Silicon and Intel. TypePop updates itself with [Sparkle](https://sparkle-project.org): it checks once a day and shows "Install Version …" in its menu instead of interrupting your typing with a window.

### Turn on two permissions

macOS doesn't let apps or scripts grant these for you, so you turn them on yourself in **System Settings › Privacy & Security**. The welcome window walks you through it.

<img width="560" src="docs/images/en/onboarding.png" alt="Welcome window: explains why Input Monitoring and Accessibility are needed, with an Open Settings button for each and a hint to add TypePop with the + button">

1. **Input Monitoring**, so TypePop knows which key you pressed.
   On recent macOS, TypePop won't show up in this list on its own. Click **+** below the list, choose `TypePop` from Applications, and turn it on. Reopen TypePop afterward (its menu has "Reopen to Start").
2. **Accessibility**, so TypePop knows where your text cursor is.
   Without it, TypePop still works, but letters pop at the bottom center of the screen instead of next to the cursor.

### Installing with an AI agent

If you ask an agent like Claude Code or Codex to install TypePop from this repository:

- Use one of the install commands above. Don't build from source unless the user asks.
- When it's done, tell the user to turn on **Input Monitoring** and **Accessibility** for TypePop in System Settings › Privacy & Security themselves, then reopen TypePop. Don't click Allow in System Settings on the user's behalf.

## Privacy

A keyboard app has to earn trust, so here is exactly what TypePop does. The code is all here to check.

- **Keystrokes are used only to draw the effect, then dropped.** TypePop listens with a listen-only event tap ([`KeyboardMonitor.swift`](TypePop/Input/KeyboardMonitor.swift)); it can't change or block your keys.
- **Nothing you type is saved or sent.** The only thing saved is one number per day for the key counter, like `2026-12-09 = 3214` ([`TypingLog.swift`](Core/TypingLog.swift)). Not which keys, not which app, not what time.
- **Nothing pops in password fields.** When Secure Event Input is on or the focused field is a password field, TypePop shows nothing and throws away any half-composed letter ([`CaretLocator.swift`](TypePop/Input/CaretLocator.swift)).
- **To find the cursor, TypePop asks for the position of the selection, not the text** (Accessibility API). It never reads field contents or window titles.
- **The only network access is the update check.** Sparkle fetches `appcast.xml` from this repository's latest GitHub release once a day (or when you click "Check for Updates"). No keystrokes or history are sent. A new version installs only if both this project's Sparkle signature and Developer ID signature match. You can turn off automatic checks in Settings › About.
- **Logs never contain keystrokes**, only events like "event tap started" and permission states.
- In memory only, briefly: the Korean syllable being composed and up to 8 just-popped letters for the backspace effect. Cleared after 3 seconds of no typing, a click, an arrow key, or switching apps or input sources.

## What it does

- **Letters** jump out of the cursor, hang for a moment, and burst.
- **Enter** sets off a big explosion with **POP!**, **BAM!**, or **POW!** (**KABOOM!** or **BOOM!** when you're on fire).
- **Backspace** brings the deleted letter back above the cursor and sucks it into the cursor. Hold it down and it rewinds fast.
- **Space** sends a ripple out on both sides of the cursor.
- **Combo and heat**: the faster you type, the bigger the letters, the hotter the colors, and the more particles. Badges pop at 30, 60, and 100, then every 100.
- **6 styles**, previewed right over the Settings window when you pick one.
  - Loud & bouncy: **Sticker** (chunky letters and confetti), **Neon** (glowing sign letters and sparks), **Pixel** (dot letters that crumble into their pixels)
  - Calm & polished: **Terminal** (phosphor-green D2Coding letters that glitch into code fragments; Enter types out a result line like `✓ build passed`, `exit 0`, `200 OK`, or `LGTM`, and `$ git push` when you're fast), **Glass** (squishy glass letters that pop into droplets with an iridescent ring), **Gold** (gold-leaf serif letters that crumble into drifting gold dust)
- **4 positions**: next to the cursor (default), bottom center of the screen, bottom right, or a custom spot you drag a little target window to. In a fixed spot, letters swap in one place, which is great for screen sharing and recording.
- **4 effect levels**: Letters only (no particles, good for quiet work), Subtle, Normal, Wild. Plus sliders for particle amount, spread, hang time, and rise height, and switches for each key's effect.
- **Size, backing, font, color**: letter size from 0.5× to 1.8×, a dark or light translucent backing behind letters for busy screens, 16 fonts that macOS provides, and style colors, rainbow, or a single color.
- **Key counter**: today's key count sits next to the menu bar icon (shortened to 12.3K / 1.2M past 9,999), with the last 7 days in the menu and 30 days in Settings.
- **Per-app off switch**: turn TypePop off in apps you present or share your screen with.
- **Korean input, composed live**: with the Korean 2-Set keyboard, the syllable morphs above the cursor as you type (ㅎ → 하 → 한) and pops when it's complete.
- **English or Korean UI**, following your system language.

<img width="880" src="docs/images/en/styles.png" alt="The six styles: Sticker, Neon, Pixel, Terminal, Glass, and Gold">

## Menu and Settings

Click the T in the menu bar (next to today's count):

<img width="420" src="docs/images/en/menu.png" alt="Menu: today's key count with a 7-day bar chart, then Enable TypePop, Turn Off in TextEdit, Settings, and Quit TypePop">

Settings looks like System Settings: pick a page in the sidebar (searchable), and long pages scroll inside the window.

<img width="640" src="docs/images/en/settings-look.png" alt="Settings, Appearance page: style cards for Sticker, Neon, Pixel, Terminal, Glass, and Gold, then font and color">

| Page | What's there |
| --- | --- |
| General | Enable, open at login, today's key count in the menu bar (short 12.3K or full 12,345) with a preview, permission status |
| Appearance | Style, font, color (style default / rainbow / single color), backing behind letters, letter size |
| Effects | Effect level, fine-tuning sliders, per-key effects (heat, Enter, Backspace, Space, combo counter) |
| Position | Where letters pop, custom spot, which display to use with multiple displays |
| Apps | Apps where TypePop stays off |
| History | Today, last 7 and 30 days, best day, a 30-day chart, how long to keep history, clear all |
| About | Version, privacy, updates, GitHub, welcome guide |

## Limitations

- Some apps don't report their text cursor position (Chrome and some Electron apps). There, letters pop in a line at the bottom center of the screen.
- Live composition is for Korean 2-Set keyboards. With other input methods (like Japanese or Chinese), you'll see the Latin keys you press.
- TypePop uses the Accessibility API, so it can't be sandboxed for the Mac App Store.

Found an app where it misbehaves? Please [open an issue](https://github.com/devsehyeon/typepop/issues).

## Build from source

You need macOS 14+ and Xcode 26+ (the app icon is an Icon Composer document).

```bash
git clone https://github.com/devsehyeon/typepop.git
cd typepop
scripts/dev-install.sh
```

This builds Release, signs it with your "Apple Development" certificate, installs it to `/Applications/TypePop.app`, and relaunches it. To build with another team, change `DEVELOPMENT_TEAM` in the Xcode project. Builds you make yourself don't update themselves (the update feed is only added to release builds).

macOS remembers permissions by bundle ID and signature. Release builds (Developer ID) and your own builds are signed differently, so switching between them means turning the permissions on again.

## Development

```bash
swift test
```

Runs the tests for the Korean composer, combo and heat, the demo script parser, the daily key log, and the menu bar number format.

UI strings live in [`TypePop/Localizable.xcstrings`](TypePop/Localizable.xcstrings): English keys with Korean translations. Code comments are in Korean.

| Task | How |
| --- | --- |
| Record a demo | `scripts/record-demo.sh sticker demo.mp4 15` opens a demo window that types a script and records only TypePop's windows (ScreenCaptureKit). Script syntax: `{ko}` `{en}` input, `{cps 8}` speed, `{wait 0.3}`, `⏎`, `⌫`, `{style neon}`, `{pos bottomRight}`, `{set fx 0}` and more (see [README.ko.md](README.ko.md#개발)). |
| Re-make the intro video | `design/promo/record-real.sh` records real typing in Safari, TextEdit, and Terminal (hands off the keyboard for a few minutes; `PROMO_LANG=en` for English), then `build/promo/compose` (build it with `swiftc -O -o build/promo/compose design/promo/compose.swift`) lays it out in 16:9 and 4:5. |
| Release | `scripts/release.sh` builds a universal binary, signs it with Developer ID, notarizes it, and writes the zips and a signed Sparkle `appcast.xml`. Then update `version` and `sha256` in [devsehyeon/homebrew-tap](https://github.com/devsehyeon/homebrew-tap). |

## License

[MIT](LICENSE)
