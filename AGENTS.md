# best moments for mac

- the approved look is **soft bloom** (zoë chose it on dec 22, 2026). follow `design/soft-bloom-handoff.md` exactly, and use `design/soft-bloom-main-screen.html` and `design/soft-bloom-top-moments.html` for the exact values. layers take turns: shimmer background, frosted panels, shimmer boxes, frosted white controls. all words lowercase, untinted video. `design/vanilla-pearl.html` is the old look: don't build from it.
- never use the word "pick" anywhere in the app, including menus, alerts, help and accessibility labels. say "moment", "top choice" for the favorite and "clip" for the file.
- show zoë a mockup before any change to how the app looks. if the handoff doesn't cover a case, ask her first.
- keep filenames, paths and user input intact.
- preserve the zero-prompt path. one local video, four moments by default, with optional adjustments. give each clip a stable identity and one chronological number shared by its card, preview and timeline. a star denotes the favorite independently.
- do not write to originals. never commit personal files, credentials, preview samples or local app records. use generated fixtures to test.
- keep this app independent from other apps. run swift test and verify the packaged app before publishing a private github release.
