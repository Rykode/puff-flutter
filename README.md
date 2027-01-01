# Puff

An animation system for Flutter apps. An app's design system gives the look; Puff gives the motion.

Puff imports only `package:flutter/widgets.dart`. It works under Material, Cupertino or a design system of your own, and brings no colours, fonts or icons.

## Add it

```yaml
dependencies:
  puff:
    git:
      url: https://github.com/Rykode/puff.git
      ref: v0.1.0
```

Always pin a version. `main` can change under you.

## Set it up

Put `PuffMotion` above your navigator, so dialogs and menus follow it too, and `PuffScrollBehavior` on your app:

```dart
MaterialApp(
  scrollBehavior: const PuffScrollBehavior(parent: MaterialScrollBehavior()),
  builder: (context, child) => PuffMotion(prefs: prefs, child: child!),
)
```

`PuffMotionPrefs` holds what a user may choose: `intensity`, `speed`, `entrance`, `press`, `ripple`, `scrollReveal`, `threshold` and `animatedNumbers`. If you leave `osReduced` out, the system's "reduce motion" setting turns motion off by itself.

Code that must not import Flutter can use `package:puff/prefs.dart` for the settings alone.

## Use it

| To move | Use |
| --- | --- |
| A button under a press | `PuffPressMotion`; raise `pulse` for a key press |
| Cards and rows as a page opens or scrolls | `PuffRevealScope` round the page, `PuffReveal` round each |
| A menu, tooltip, side panel or toast | `PuffPresence(visible:, kind:)` |
| The lines inside one | `PuffCascadeItem` |
| A dialog | `showPuffModal` with `PuffModalFrame`, and `puffModalPart` round its parts |
| A fold | `PuffDisclosure` with `PuffDisclosureItem` |
| The mark of what is selected | `PuffShared`, with `PuffSharedIcon` for the icon it lands on |
| An icon | `PuffPlayingIcon`, with `PuffIconPlay` round its button |
| A dragged card and what it leaves behind | `PuffDragLift`, `PuffDragGhost` |
| A number | `PuffAnimatedNumber` |
| The window at launch | `PuffShellIntro` |
| Anything else | `PuffTween` or `PuffFrom` with a `PuffPose` |
| A colour, border or size change | `PuffMotion.of(context).css(PuffDurations.color)` with a curve from `PuffCurves` |

`PuffPresence` keeps its child up until it has left. Set `visible` to false, and remove it only when `onExited` says so.

### Lengths

Lengths are written at speed 1, and the default speed is 1.5: a length of 0.3 seconds takes 0.2. Never hand a raw length to a controller. Pass it through the settings:

```dart
final motion = PuffMotion.of(context);
motion.gsap(0.3);                  // seconds
motion.css(PuffDurations.color);   // a Duration
```

Rolling numbers and the wheel keep their own pace whatever the speed.

## See it

```sh
cd example
flutter run -d windows
```

The demo shows every motion, with controls for speed, intensity and reduced motion.

## Work on it with an app

To try a change in an app before releasing it, put a `pubspec_overrides.yaml` next to the app's `pubspec.yaml`, and keep it out of git:

```yaml
dependency_overrides:
  puff:
    path: ../PuffFlutter  # where your copy of this repository is
```

Delete the file and run `flutter pub get` to go back to the released version.

## Release a version

1. Raise `version` in `pubspec.yaml` and say what changed in `CHANGELOG.md`.
2. Merge to `main` and wait for the checks.
3. Tag that commit: `git tag v0.2.0 && git push origin v0.2.0`. The release is made from the changelog, and refused if the tag and `pubspec.yaml` disagree.
4. Raise `ref` in each app.

A released tag never moves. A mistake gets a new version.

## Licence

[MIT](LICENSE)
