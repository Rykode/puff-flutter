import 'package:flutter/widgets.dart';
import 'package:puff/puff.dart';

import 'demos.dart';
import 'kit.dart';

void main() => runApp(const DemoApp());

class DemoApp extends StatefulWidget {
  const DemoApp({super.key});

  @override
  State<DemoApp> createState() => _DemoAppState();
}

class _DemoAppState extends State<DemoApp> {
  PuffMotionPrefs _prefs = const PuffMotionPrefs();
  bool _reduced = false;
  int _replay = 0;

  void _set(PuffMotionPrefs prefs) => setState(() => _prefs = prefs);

  @override
  Widget build(BuildContext context) => WidgetsApp(
    title: 'Puff',
    color: Look.accent,
    debugShowCheckedModeBanner: false,
    textStyle: const TextStyle(color: Look.text, fontSize: 14, height: 1.4),
    pageRouteBuilder: <T>(settings, builder) => PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
    // Above the navigator, so that dialogs and menus follow the settings too.
    // Null leaves the computer's own "reduce motion" in charge.
    builder: (context, child) => PuffMotion(prefs: _prefs, osReduced: _reduced ? true : null, child: child!),
    home: ScrollConfiguration(
      behavior: const PuffScrollBehavior(),
      child: ColoredBox(
        color: Look.page,
        child: SafeArea(
          child: LayoutBuilder(
            builder: (context, box) {
              final controls = _Controls(
                prefs: _prefs,
                reduced: _reduced,
                onPrefs: _set,
                onReduced: (v) => setState(() => _reduced = v),
                onReplay: () => setState(() => _replay++),
              );
              if (box.maxWidth < 820) {
                return SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 24,
                    children: [
                      controls,
                      Demos(replay: _replay),
                    ],
                  ),
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(
                    width: 300,
                    child: SingleChildScrollView(padding: const EdgeInsets.all(24), child: controls),
                  ),
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(0, 24, 24, 48),
                      child: Demos(replay: _replay),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({required this.prefs, required this.reduced, required this.onPrefs, required this.onReduced, required this.onReplay});

  final PuffMotionPrefs prefs;
  final bool reduced;
  final ValueChanged<PuffMotionPrefs> onPrefs;
  final ValueChanged<bool> onReduced;
  final VoidCallback onReplay;

  Widget _row(String label, Widget control) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 6,
    children: [
      Text(label, style: const TextStyle(color: Look.quiet)),
      control,
    ],
  );

  Widget _switch(String label, bool value, ValueChanged<bool> onChanged) =>
      _row(label, Choice<bool>(tag: label, options: const {true: 'On', false: 'Off'}, value: value, onChanged: onChanged));

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 16,
    children: [
      PuffLetterRise(
        text: 'Puff',
        replay: prefs.intensity,
        style: const TextStyle(fontSize: 40, fontWeight: FontWeight.w800, color: Look.accent, height: 1.2),
      ),
      _row(
        'Motion',
        Choice<PuffMotionIntensity>(
          tag: 'intensity',
          options: const {PuffMotionIntensity.full: 'Full', PuffMotionIntensity.subtle: 'Subtle', PuffMotionIntensity.none: 'None'},
          value: prefs.intensity,
          onChanged: (v) => onPrefs(prefs.copyWith(intensity: v)),
        ),
      ),
      _row(
        'Speed',
        Choice<double>(
          tag: 'speed',
          options: {0.3: '0.3×', 0.75: '0.75×', 1.5: '1.5×', 2.5: '2.5×'},
          value: prefs.speed,
          onChanged: (v) => onPrefs(prefs.copyWith(speed: v)),
        ),
      ),
      _row(
        'Entrance',
        Choice<PuffViewEntrance>(
          tag: 'entrance',
          options: const {
            PuffViewEntrance.slide: 'Slide',
            PuffViewEntrance.scale: 'Scale',
            PuffViewEntrance.fade: 'Fade',
            PuffViewEntrance.none: 'None',
          },
          value: prefs.entrance,
          onChanged: (v) => onPrefs(prefs.copyWith(entrance: v)),
        ),
      ),
      _switch('Computer asks for less motion', reduced, onReduced),
      _switch('Press', prefs.press, (v) => onPrefs(prefs.copyWith(press: v))),
      _switch('Ripple', prefs.ripple, (v) => onPrefs(prefs.copyWith(ripple: v))),
      _switch('Reveal on scroll', prefs.scrollReveal, (v) => onPrefs(prefs.copyWith(scrollReveal: v))),
      _switch('Rolling numbers', prefs.animatedNumbers, (v) => onPrefs(prefs.copyWith(animatedNumbers: v))),
      Button(label: 'Play the entrances again', strong: true, onPressed: onReplay),
    ],
  );
}
