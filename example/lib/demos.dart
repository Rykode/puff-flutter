import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:puff/puff.dart';

import 'kit.dart';

/// Every motion, one section each.
class Demos extends StatelessWidget {
  const Demos({super.key, required this.replay});

  final int replay;

  @override
  Widget build(BuildContext context) => PuffRevealScope(
    replay: replay,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 16,
      children: [
        for (final (title, about, demo) in <(String, String, Widget)>[
          ('Press', 'Down, back past its size, and a ripple from the pointer.', const _Press()),
          ('Menu', 'Drops from its button; its lines follow each other in.', const _Menu()),
          ('Dialog', 'The dimming, the box and its parts on one clock.', const _Dialog()),
          ('Tooltip', 'Grows from the side it points to.', const _Tooltip()),
          ('Toast', 'Swings in. Leaving, its room closes behind it.', const _Toasts()),
          ('Panel', 'Comes from the edge over a dimmed page.', const _SidePanel()),
          ('Folding', 'Opens to its height, its lines one after another.', const _Folding()),
          ('Shared mark', 'One mark travels between the things it marks.', const _SharedMark()),
          ('Dragging', 'The lifted card grows a little; the one left behind fades.', const _Dragging()),
          ('Rolling number', 'Digits roll the way the number went.', const _Numbers()),
          ('Icons', 'Each plays once as the pointer comes onto its button.', const _Icons()),
          ('Call to action', 'Rings pulse round it and it leans to the pointer.', const _CallToAction()),
          ('Tiles', 'A grid pops in, tile by tile.', const _Tiles()),
        ])
          PuffReveal(
            id: title,
            child: _Section(title: title, about: about, child: demo),
          ),
      ],
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.about, required this.child});

  final String title;
  final String about;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(20),
    decoration: BoxDecoration(color: Look.card, borderRadius: BorderRadius.circular(16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
        Text(about, style: const TextStyle(color: Look.quiet)),
        const SizedBox(height: 16),
        child,
      ],
    ),
  );
}

class _Press extends StatelessWidget {
  const _Press();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    children: [
      Button(label: 'A', onPressed: () {}),
      Button(label: 'Medium', onPressed: () {}, width: 140),
      Button(label: 'A wide one gives less', onPressed: () {}, width: 300),
      const Button(label: 'Disabled', onPressed: null),
    ],
  );
}

class _Menu extends StatefulWidget {
  const _Menu();

  @override
  State<_Menu> createState() => _MenuState();
}

class _MenuState extends State<_Menu> {
  final _portal = OverlayPortalController();
  final _link = LayerLink();
  bool _open = false;

  void _toggle() {
    if (!_open) {
      _portal.show();
    }
    setState(() => _open = !_open);
  }

  @override
  Widget build(BuildContext context) => TapRegion(
    groupId: this,
    onTapOutside: (_) {
      if (_open) {
        _toggle();
      }
    },
    child: CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portal,
        overlayChildBuilder: (context) => Positioned(
          width: 200,
          child: CompositedTransformFollower(
            link: _link,
            targetAnchor: Alignment.bottomLeft,
            offset: const Offset(0, 6),
            child: TapRegion(
              groupId: this,
              child: PuffPresence(
                visible: _open,
                kind: PuffPresenceKind.popover,
                origin: Alignment.topLeft,
                onExited: _portal.hide,
                child: Panel(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 10,
                    children: [
                      for (final line in ['Rename', 'Duplicate', 'Move to', 'Share', 'Delete'])
                        PuffCascadeItem(role: PuffCascadeRole.menuItem, child: Text(line)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
        child: Button(label: 'Open the menu', onPressed: _toggle),
      ),
    ),
  );
}

class _Dialog extends StatelessWidget {
  const _Dialog();

  @override
  Widget build(BuildContext context) => Button(
    label: 'Open the dialog',
    onPressed: () => showPuffModal<void>(
      context,
      (context) => PuffModalFrame(
        semanticLabel: 'Delete this note?',
        onDismiss: () => Navigator.of(context).pop(),
        child: Panel(
          width: 360,
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 12,
            children: [
              puffModalPart(const Text('Delete this note?', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700))),
              puffModalPart(const Text('It goes to the trash, where you can get it back.', style: TextStyle(color: Look.quiet))),
              Row(
                spacing: 8,
                children: [
                  const Spacer(),
                  puffModalPart(Button(label: 'Cancel', onPressed: () => Navigator.of(context).pop())),
                  puffModalPart(Button(label: 'Delete', strong: true, onPressed: () => Navigator.of(context).pop())),
                ],
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

class _Tooltip extends StatefulWidget {
  const _Tooltip();

  @override
  State<_Tooltip> createState() => _TooltipState();
}

class _TooltipState extends State<_Tooltip> {
  bool _over = false;

  @override
  Widget build(BuildContext context) => Row(
    spacing: 10,
    children: [
      MouseRegion(
        onEnter: (_) => setState(() => _over = true),
        onExit: (_) => setState(() => _over = false),
        child: Button(label: 'Point here', onPressed: () => setState(() => _over = !_over)),
      ),
      PuffPresence(
        visible: _over,
        kind: PuffPresenceKind.tooltip,
        origin: Alignment.centerLeft,
        child: const Panel(padding: EdgeInsets.symmetric(horizontal: 10, vertical: 6), child: Text('Here I am')),
      ),
    ],
  );
}

class _Toasts extends StatefulWidget {
  const _Toasts();

  @override
  State<_Toasts> createState() => _ToastsState();
}

class _ToastsState extends State<_Toasts> {
  final _up = <int, bool>{};
  final _timers = <Timer>[];
  int _next = 1;

  void _add() {
    final id = _next++;
    setState(() => _up[id] = true);
    _timers.add(
      Timer(const Duration(seconds: 3), () {
        if (mounted && _up.containsKey(id)) {
          setState(() => _up[id] = false);
        }
      }),
    );
  }

  @override
  void dispose() {
    for (final timer in _timers) {
      timer.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Button(label: 'Say something', onPressed: _add),
      const SizedBox(width: 16),
      Expanded(
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final MapEntry(key: id, value: visible) in _up.entries)
                PuffPresence(
                  key: ValueKey(id),
                  visible: visible,
                  kind: PuffPresenceKind.toast,
                  onExited: () => setState(() => _up.remove(id)),
                  child: PuffPresenceBuilder(
                    builder: (context, clock, child) =>
                        Align(alignment: Alignment.topRight, heightFactor: 1 - puffToastCollapse(clock), child: child),
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Panel(width: 220, child: Text('Saved, for the $id. time')),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    ],
  );
}

class _SidePanel extends StatefulWidget {
  const _SidePanel();

  @override
  State<_SidePanel> createState() => _SidePanelState();
}

class _SidePanelState extends State<_SidePanel> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: Look.radius,
    child: SizedBox(
      height: 200,
      child: Stack(
        children: [
          const Positioned.fill(child: ColoredBox(color: Look.page)),
          Center(
            child: Button(label: 'Open the panel', onPressed: () => setState(() => _open = true)),
          ),
          Positioned.fill(
            child: PuffPresence(
              visible: _open,
              kind: PuffPresenceKind.backdrop,
              child: GestureDetector(
                onTap: () => setState(() => _open = false),
                child: const ColoredBox(color: Color(0xB3000000)),
              ),
            ),
          ),
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 220,
            child: PuffPresence(
              visible: _open,
              kind: PuffPresenceKind.panel,
              child: const ColoredBox(
                color: Look.raised,
                child: Center(child: Text('Click beside me to close')),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _Folding extends StatefulWidget {
  const _Folding();

  @override
  State<_Folding> createState() => _FoldingState();
}

class _FoldingState extends State<_Folding> {
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Button(
        label: _open ? 'Fold' : 'Unfold',
        onPressed: () => setState(() => _open = !_open),
        icon: AnimatedRotation(
          turns: _open ? 0.5 : 0,
          duration: PuffMotion.of(context).css(PuffDurations.iconTransform),
          curve: PuffCurves.spring,
          child: const Glyph.chevron(),
        ),
      ),
      PuffDisclosure(
        open: _open,
        child: Padding(
          padding: const EdgeInsets.only(top: 12, left: 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              for (final line in ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday']) PuffDisclosureItem(child: Text(line)),
            ],
          ),
        ),
      ),
    ],
  );
}

class _SharedMark extends StatefulWidget {
  const _SharedMark();

  @override
  State<_SharedMark> createState() => _SharedMarkState();
}

class _SharedMarkState extends State<_SharedMark> {
  String _at = 'Notes';

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(maxWidth: 420),
    child: Choice<String>(
      tag: 'demo-mark',
      options: const {'Notes': 'Notes', 'Graph': 'Graph', 'Tags': 'Tags', 'Trash': 'Trash'},
      value: _at,
      onChanged: (v) => setState(() => _at = v),
    ),
  );
}

class _Dragging extends StatelessWidget {
  const _Dragging();

  @override
  Widget build(BuildContext context) {
    const card = Panel(width: 180, child: Text('Drag me'));
    return Draggable<int>(
      data: 1,
      feedback: DefaultTextStyle(
        style: DefaultTextStyle.of(context).style,
        child: const PuffDragLift(child: card),
      ),
      childWhenDragging: const PuffDragGhost(ghost: true, child: card),
      child: const MouseRegion(cursor: SystemMouseCursors.grab, child: card),
    );
  }
}

class _Numbers extends StatefulWidget {
  const _Numbers();

  @override
  State<_Numbers> createState() => _NumbersState();
}

class _NumbersState extends State<_Numbers> {
  int _value = 987;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 12,
    runSpacing: 12,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      for (final step in [-250, -1, 1, 250])
        Button(label: step > 0 ? '+$step' : '−${-step}', onPressed: () => setState(() => _value += step)),
      PuffAnimatedNumber(
        _value,
        style: const TextStyle(fontSize: 34, height: 1.3, fontWeight: FontWeight.w700, color: Look.text),
      ),
    ],
  );
}

class _Icons extends StatefulWidget {
  const _Icons();

  @override
  State<_Icons> createState() => _IconsState();
}

class _IconsState extends State<_Icons> {
  final _plays = <PuffIconAnimation, int>{};

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [
      for (final motion in PuffIconAnimation.values)
        if (motion != PuffIconAnimation.none)
          Button(
            label: motion.name,
            onPressed: () => setState(() => _plays[motion] = (_plays[motion] ?? 0) + 1),
            icon: PuffPlayingIcon(motion: motion, replay: _plays[motion], child: const Glyph.plus()),
          ),
    ],
  );
}

class _CallToAction extends StatelessWidget {
  const _CallToAction();

  @override
  Widget build(BuildContext context) => PuffMagneticArea(
    child: SizedBox(
      height: 130,
      child: Center(
        child: PuffMagnet(
          child: PuffRingPulse(
            color: Look.accent,
            radius: 10,
            child: Button(label: 'Start writing', strong: true, onPressed: () {}),
          ),
        ),
      ),
    ),
  );
}

class _Tiles extends StatelessWidget {
  const _Tiles();

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 10,
    runSpacing: 10,
    children: [
      for (var i = 0; i < 12; i++)
        PuffReveal(
          id: 'tile$i',
          kind: PuffRevealKind.tile,
          child: Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(color: Color.lerp(Look.raised, Look.accent, i / 14), borderRadius: Look.radius),
          ),
        ),
    ],
  );
}
