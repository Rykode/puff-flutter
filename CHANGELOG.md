# Changelog

Versions follow [semantic versioning](https://semver.org). Before 1.0.0, a change that breaks an app raises the middle number. A changed timing, curve or distance counts as one: apps see it.

## 0.1.0

The first version, taken from [Golem](https://github.com/Rykode/Golem) with its timings, curves and distances unchanged.

- Motion settings: intensity, speed, entrance, and switches for press, ripple, reveal on scroll and rolling numbers. Follows the system's "reduce motion".
- Entrances: reveals, a launch intro, letters rising, image fades.
- Coming and going: menus, tooltips, dialogs, panels, toasts, folding.
- Under the hand: press and ripple, icon motion, dragging, wheel scrolling, a shared mark, a magnet, ring pulses.
- Rolling numbers.
- A demo app in `example/`.

What moves is as in Golem. What is underneath differs in a few places: a finger that starts to scroll lets go of what it pressed, a click lands while the wheel is still gliding, a press whose widget goes away ends quietly, and a click on something that plays icons or a magnet reaches what is round it. What is on screen is judged by the window, so an app that zooms itself still shows everything. The window intro has no hand-off from another sequence, and a ripple with no text colour round it is grey.

Added: the wheel glide can be turned on for a whole app with `PuffScrollBehavior`. In Golem each view asks for it.
