# best moments

choose one video. press **find my moments**. watch up to four playable moments and keep the one you like.

[download the mac app](https://github.com/ugotthesauce/best-moments/releases/latest) · [opening screen](design/welcome.jpg) · [third moment](design/third.jpg)

![the fourth moment plays in the large preview and is highlighted in the matching card and timeline slot](design/picks.jpg)

the app now uses the **soft bloom** look. these screenshots show the earlier look. see `design/soft-bloom-handoff.md` and the two `design/soft-bloom-*.html` mockups for the new one.

## your first video

1. drop a downloaded video into the window, click **open video**, or try the included **golden hour** sample.
2. leave the request blank. the default is **best visuals**, **up to 4**, **5–15 seconds**. choose **chatgpt** or **on this mac**, then click **find my moments**.
3. the star marks the top choice. click play, then click another card or numbered area on the timeline to compare. the numbers follow the video from beginning to end. click or drag the **this moment** line, or the selected block on the timeline, to jump anywhere inside the clip.
4. click **keep clip** to bookmark that time range, or **export clip** to make a separate mp4. use **adjust start & end** if you'd like to move either cut.

the source video stays untouched. bookmarks need the original in the same location. export makes a separate file in `~/Movies/best moments/`. click **export folder** in the sidebar to open it. sound starts muted for preview. exports include original audio when available. listen before sharing.

## what goes where

- **chatgpt** uses the existing signed-in codex command line on this mac. the app sends small, time-labeled sheets of preview images and your request to openai after you press **find my moments**. those images may show people or text in the recording. the full video and audio stay on the mac. this mode uses your plan and needs internet access. for extra direction, try “a spontaneous smile followed by eye contact.”
- **on this mac** uses apple vision and local scoring for light, framing, movement and facial clarity. it keeps the review on the mac and works without a cloud account. use one of the three visual presets in this mode.
- **saved clips** stores local bookmarks, including the file path, timing, title and reason, in `~/Library/Application Support/best moments/saved-clips.json`. removing a bookmark leaves the original and exported files in place. unkept moments are temporary. opening another video or quitting clears them.
- the app deletes its temporary review folder after normal completion or cancellation. it checks for leftover review folders over ten minutes old on launch. cancellation cannot recall a request already sent.
- the app has no connection to github or a photo library. this repository contains code, an illustrated design study and screenshots of the generated sample. the app bundle includes a playable copy of that sample.

## what the review sees

the mac checks frames across the recording and finds candidate ranges that do not overlap. for longer recordings it examines those ranges more closely. chatgpt mode uses `gpt-6.3-astra` through codex to compare up to 16 candidate ranges with eight sample frames per range. the app checks returned times against the source before it shows them. one clip identity connects its card, thumbnail, description, preview, timeline and export.

both modes judge the visuals. they may miss a fast gesture or cut in the middle of a sentence. a shorter video or one with long blank stretches can give fewer options. for four short moments, start with at least 20 seconds of usable footage. the longer setting needs at least a minute for four moments.

## keyboard shortcuts

| action | shortcut |
| --- | --- |
| open video | ⌘ o |
| find my moments | ⌘ return |
| play a moment | 1–4 |
| play or pause | space |
| step through a paused video | ← or → |
| move one second inside a moment | ⇧ ← or ⇧ → |
| next moment | ⌘ ] |
| keep clip | ⌘ s |
| export clip | ⌘ e |
| open export folder | ⇧ ⌘ e |
| cancel a review or close adjustments | esc |

## build from source

the packaged release targets apple silicon and macos 15 or newer. it is a personal, ad hoc signed build. it has no apple notarization. macos may block a copy downloaded from the web. to build locally, use xcode with a swift 6 toolchain and the macos 15 or newer sdk. there are no third-party package dependencies. the app was tested on apple silicon.

```sh
scripts/build.sh release
open "dist/best moments.app"
```

the build generates its sample recordings locally. the offline suite exercises scoring, trimming, clip identity, playback, bookmark recovery, cancellation, portrait rotation, audio and exports. the live chatgpt test is optional and uses only the generated landscape sample. run it with an authenticated codex installation and a fresh set of generated fixtures.

```sh
SAMPLE_FOLDER="$PWD/.build/fixtures" swift test -c release
RUN_CHAT_SAMPLE=1 SAMPLE_FOLDER="$PWD/.build/fixtures" swift test -c release --filter AnalysisTests.testChatOnGeneratedMovie
```

every merge to `main` runs `.github/workflows/build-mac-app.yml` on a github mac, which runs `scripts/package.sh` and publishes the zip as a new release. pull requests keep the zip with their run under **artifacts**. the first time you open a downloaded copy, macos may block it: control-click the app, choose **open**, then **open** again.

`scripts/package.sh` builds the app, runs the offline tests, signs and checks the bundle, then extracts and compares a zip and creates a sha256 checksum in `dist/`. it leaves publishing to the repository owner. `design/vanilla-pearl.html` is the old interactive design reference. the current look is in `design/soft-bloom-handoff.md`. the installed app runs swiftui, avfoundation and vision.
