# Divva

A small, native window manager for Macs with Apple silicon. Press a hotkey, drag across a grid, and the
current window takes that shape.

Divva is free and open source. It is inspired by Divvy by Mizage, and is not affiliated with or endorsed by them.

## Use

1. Open Divva and allow it under **System Settings > Privacy & Security > Accessibility**. macOS requires this for any app that moves other apps' windows.
2. Press **⌘⇧Space** and drag across the grid.

| While the grid is open | |
|---|---|
| Esc | Cancel the drag, or close the grid |
| Shift while releasing | Keep the grid open (or close it, if it normally stays open) |
| ⌥ | Double the grid, or restore it |
| ⌘+ / ⌘- | Add or remove a row |
| ⇧⌘+ / ⇧⌘- | Add or remove a column |
| ⌘, | Open settings |

Save the regions you use most in **Settings > Regions**, each with its own shortcut.

Divva needs macOS 14 or later. It makes no network connections.

## Build

You need Xcode 27 or later.

```sh
cp Config/Local.xcconfig.example Config/Local.xcconfig   # then add your team ID
open Divva.xcodeproj
```

The first step is optional, but without it macOS forgets the Accessibility permission on every rebuild.

Run the tests with `swift test --package-path DivvaCore`.

## Release

Pushing a tag such as `v1.0.0` builds, signs, notarizes and publishes a GitHub release.
Running the Release workflow by hand on `main` does the same, but saves the app as a workflow artifact instead of publishing it.

Both need these secrets in the repository's `release` environment:

| Secret | Value |
|---|---|
| `DEVELOPER_ID_P12_BASE64` | Developer ID Application certificate and key, exported as .p12 and base64 encoded |
| `DEVELOPER_ID_P12_PASSWORD` | Password for that file |
| `APPLE_TEAM_ID` | Apple Developer team ID |
| `NOTARY_KEY_P8` | Contents of an App Store Connect team API key |
| `NOTARY_KEY_ID`, `NOTARY_ISSUER_ID` | That key's ID and issuer ID |

## License

[MIT](LICENSE)
