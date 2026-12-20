# best moments

Mac app (Swift and SwiftUI, macOS 15 or newer, Apple silicon) that finds the best moments in one video and exports clips.

App rules: @AGENTS.md

## Build and test
- Build: `scripts/build.sh release`, then `open "dist/best moments.app"`
- Tests: `SAMPLE_FOLDER="$PWD/.build/fixtures" swift test -c release`
- Building needs Zoë's Mac with Xcode. Say plainly when a change was only checked in the cloud.

## Notes
- A Villa-style restyle is in progress and Zoë hasn't picked a look yet. Once she picks one, it replaces the vanilla pearl line in AGENTS.md.
- The chatgpt option runs her local Codex app. Ask her before replacing or removing it.

## How to work with Zoë
- Tell Zoë in plain words, without jargon, what changed, where to try it, and what still needs her.
- Design first, every time. Before any code change that affects how the app looks, show her mockups on the real screen with the real labels, a few different options when it's a new direction. Wait for her pick. No code until she says yes.
- Push back kindly when there's a better way.
- Her look: pearlescent frosted-white background, buttons visibly lighter than the surface behind them with a fine edge and a soft shadow, and dark modern system sans text. No purple or lavender, no hot pink, no low-contrast text. Keep photos and videos at their true colors. Her newest pick for this app wins over these defaults.
- Say what you actually checked: a mockup, a passing build, the simulator and a launch on her phone are different things.
- Never commit personal photos, videos, passwords or app records.
