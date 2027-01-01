/// The user's motion settings. Plain Dart: nothing here needs Flutter.
library;

enum PuffMotionIntensity {
  full,
  subtle,
  none;

  static PuffMotionIntensity parse(String value) => values.firstWhere((v) => v.name == value, orElse: () => PuffMotionIntensity.full);
}

enum PuffViewEntrance {
  fade,
  slide,
  scale,
  none;

  static PuffViewEntrance parse(String value) => values.firstWhere((v) => v.name == value, orElse: () => PuffViewEntrance.slide);
}

class PuffMotionPrefs {
  const PuffMotionPrefs({
    this.intensity = PuffMotionIntensity.full,
    this.speed = 1.5,
    this.entrance = PuffViewEntrance.slide,
    this.threshold = 20,
    this.scrollReveal = true,
    this.ripple = true,
    this.press = true,
    this.animatedNumbers = true,
  });

  final PuffMotionIntensity intensity;
  final double speed;
  final PuffViewEntrance entrance;
  final int threshold;
  final bool scrollReveal;
  final bool ripple;
  final bool press;
  final bool animatedNumbers;

  PuffMotionPrefs copyWith({
    PuffMotionIntensity? intensity,
    double? speed,
    PuffViewEntrance? entrance,
    int? threshold,
    bool? scrollReveal,
    bool? ripple,
    bool? press,
    bool? animatedNumbers,
  }) {
    return PuffMotionPrefs(
      intensity: intensity ?? this.intensity,
      speed: speed ?? this.speed,
      entrance: entrance ?? this.entrance,
      threshold: threshold ?? this.threshold,
      scrollReveal: scrollReveal ?? this.scrollReveal,
      ripple: ripple ?? this.ripple,
      press: press ?? this.press,
      animatedNumbers: animatedNumbers ?? this.animatedNumbers,
    );
  }

  @override
  bool operator ==(Object other) =>
      other is PuffMotionPrefs &&
      other.intensity == intensity &&
      other.speed == speed &&
      other.entrance == entrance &&
      other.threshold == threshold &&
      other.scrollReveal == scrollReveal &&
      other.ripple == ripple &&
      other.press == press &&
      other.animatedNumbers == animatedNumbers;

  @override
  int get hashCode => Object.hash(intensity, speed, entrance, threshold, scrollReveal, ripple, press, animatedNumbers);
}
