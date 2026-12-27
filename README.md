# Divva

A small, native window manager for Macs with Apple silicon. Press a hotkey, drag across a grid, and the
current window takes that shape.

Divva is free and open source. It is inspired by Divvy by Mizage, and is not affiliated with or endorsed by them.

## Use

1. Open Divva and allow it under **System Settings > Privacy & Security > Accessibility**. macOS requires this for any app that moves other apps' windows.
2. Press **⌘⇧Space**, or click the menu bar icon, and drag across the grid.

| While the grid is open | |
|---|---|
| Esc | Cancel the drag, or close the grid |
| Shift while releasing | Keep the grid open (or close it, if it normally stays open) |
| ⌥ | Double the grid, or restore it |
| ⌘+ / ⌘- | Add or remove a row |
| ⇧⌘+ / ⇧⌘- | Add or remove a column |
| ⌘, | Open settings |

⌥ and the row and column shortcuts are off when **Settings > Grid > Use fixed grid size** is on.

Save the areas you use most in **Settings > Presets**, each with its own shortcut. Tick **Global** to use one without opening the grid.

To quit, use **Settings > General > Quit Divva**.

Divva needs macOS 14 or later.

## Privacy

Divva makes no network connections and stores only its own settings. It uses the Accessibility permission to find the
current window, read its position, size and full screen state, and move it. It never reads window contents or records what you type.

## Build

You need Xcode 27 or later.

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # then add your team ID
open Divva.xcodeproj
```

The first step is optional, but without it macOS forgets the Accessibility permission on every rebuild.

Run the tests with `swift test --package-path DivvaCore`.

## Release

To release, raise `MARKETING_VERSION` in `Config/Divva.xcconfig` as part of a pull request. When it is merged, the Release
workflow builds, signs and notarizes that version, then tags and publishes it. Merges that don't change the version publish nothing.

Running the workflow by hand on `main` saves a signed test build as a workflow artifact instead of publishing it.

Both need these secrets in the repository's `release` environment. `scripts/set-release-secrets.sh certificate.p12 AuthKey_ID.p8`
checks and stores them all:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12_BASE64` | Developer ID Application certificate and key, exported as .p12 and base64 encoded |
| `DEVELOPER_ID_P12_PASSWORD` | Password for that file |
| `APPLE_TEAM_ID` | Apple Developer team ID |
| `NOTARY_KEY_P8` | Contents of an App Store Connect team API key |
| `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID` | That key's ID and issuer ID |

## License

[MIT](LICENSE)
