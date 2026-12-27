# Contributing

Padglide is at version 0.1.1. It has been used by hand on one MacBook; much of it is covered by tests but not by fingers. Reports from other Macs, other trackpads and macOS 26 help most.

## Report a problem

Open an issue with the bug form. It asks for the macOS version, the Mac, the trackpad and what you did. If a gesture misbehaves, a recording from the touch inspector helps: it holds finger positions, times and held modifier keys, but no key codes and no characters.

For a security problem, see [SECURITY.md](SECURITY.md).

## Change the code

For anything larger than a fix, open an issue first and say what you want to change.

Build and test as the [README](README.md#build-it-yourself) describes:

```sh
swift test --package-path Packages/PadglideKit
xcodebuild -project Padglide.xcodeproj -scheme Padglide -configuration Debug -derivedDataPath .build/xcode build
```

A pull request needs:

- **Tests for logic.** Recognition, layout rules and actions live in `Packages/PadglideKit` and are tested there. The views in `App/` have no tests; say in the pull request what you looked at.
- **Both languages.** Every text the user sees has an English and a German entry in `App/Resources/Localizable.xcstrings`.
- **A regenerated project** if you added or removed files under `App/`: run `xcodegen generate` and commit `Padglide.xcodeproj`.
- **What you tried by hand,** on which Mac and macOS. CI has no trackpad. [docs/manual-test.md](docs/manual-test.md) (German) lists what needs fingers.

Commit messages follow `type(scope): what changes`, for example `fix(app): the welcome window opens in front`.

The README and the comments in the code are in English. The design, the checklist and the measurements under `docs/` are in German.

## License

Your contribution is published under the [MIT license](LICENSE) of this repository.
