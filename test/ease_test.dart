import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:puff/puff.dart';

void main() {
  final fixture = jsonDecode(File('test/fixtures/gsap_eases.json').readAsStringSync()) as Map<String, dynamic>;
  final samples = (fixture['samples'] as List).cast<num>().map((n) => n.toDouble()).toList();
  final eases = (fixture['eases'] as Map<String, dynamic>);

  for (final entry in eases.entries) {
    test('${entry.key} matches GSAP 3.15', () {
      final curve = GsapEase(entry.key);
      final expected = (entry.value as List).cast<num>();
      for (var i = 0; i < samples.length; i++) {
        expect(curve.transform(samples[i]), closeTo(expected[i].toDouble(), 1e-12), reason: '${entry.key} at ${samples[i]}');
      }
    });
  }

  test('app aliases resolve to the GSAP names', () {
    expect(PuffEase.out.name, 'expo.out');
    expect(PuffEase.soft.name, 'power3.out');
    expect(PuffEase.easeIn.name, 'power2.in');
    expect(PuffEase.spring.name, 'back.out(1.8)');
    expect(PuffEase.pop.name, 'back.out(2.6)');
    expect(PuffEase.elastic.name, 'elastic.out(1.1, 0.4)');
    expect(PuffEase.defaultEase.name, 'power1.out');
  });
}
