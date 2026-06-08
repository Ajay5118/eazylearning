import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:eazylearning/core/models/subject.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('catalog includes grade 11-12 calculus and electricity lessons', () async {
    final manifestRaw =
        await rootBundle.loadString('assets/content/manifest.json');
    final manifest = jsonDecode(manifestRaw) as Map<String, dynamic>;
    final entries = (manifest['subjects'] as List).cast<Map<String, dynamic>>();

    final allLessons = <({String subject, int grade, String title})>[];

    for (final entry in entries) {
      final subjectId = entry['id'] as String;
      final files = (entry['files'] as List).map((e) => e.toString()).toList();

      Subject? merged;
      for (final file in files) {
        final raw = await rootBundle.loadString('assets/content/$file');
        final parsed =
            Subject.fromJson(jsonDecode(raw) as Map<String, dynamic>);
        merged = merged == null ? parsed : merged.mergedWith(parsed);
      }

      for (final m in merged!.modules) {
        for (final c in m.chapters) {
          for (final l in c.lessons) {
            allLessons.add((subject: subjectId, grade: l.grade, title: l.title));
          }
        }
      }
    }

    final inBand =
        allLessons.where((l) => l.grade >= 11 && l.grade <= 12).toList();

    // Reload mathematics with merge to inspect calculus module.
    final mathEntry = entries.firstWhere((e) => e['id'] == 'mathematics');
    final mathFiles =
        (mathEntry['files'] as List).map((e) => e.toString()).toList();
    Subject? mathMerged;
    for (final file in mathFiles) {
      final raw = await rootBundle.loadString('assets/content/$file');
      final parsed =
          Subject.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      mathMerged = mathMerged == null ? parsed : mathMerged.mergedWith(parsed);
    }
    final calc =
        mathMerged!.modules.firstWhere((m) => m.id == 'mod_calculus');

    final physicsEntry = entries.firstWhere((e) => e['id'] == 'physics');
    final physicsFiles =
        (physicsEntry['files'] as List).map((e) => e.toString()).toList();
    Subject? physicsMerged;
    for (final file in physicsFiles) {
      final raw = await rootBundle.loadString('assets/content/$file');
      final parsed =
          Subject.fromJson(jsonDecode(raw) as Map<String, dynamic>);
      physicsMerged =
          physicsMerged == null ? parsed : physicsMerged.mergedWith(parsed);
    }
    final kinematics =
        physicsMerged!.modules.firstWhere((m) => m.id == 'mod_kinematics');
    final electricity =
        physicsMerged.modules.firstWhere((m) => m.id == 'mod_electricity');

    expect(
      inBand.any((l) => l.title == 'Rate of Change'),
      isTrue,
      reason: 'Calculus lesson missing from catalog',
    );
    expect(
      inBand.any((l) => l.title == "Ohm's Law"),
      isTrue,
      reason: 'Electricity lesson missing from catalog',
    );
    expect(calc.chapters.length, greaterThanOrEqualTo(5));
    expect(
      calc.chapters.expand((c) => c.lessons).length,
      greaterThanOrEqualTo(17),
    );
    expect(kinematics.chapters.length, greaterThanOrEqualTo(3));
    expect(
      kinematics.chapters.expand((c) => c.lessons).length,
      greaterThanOrEqualTo(7),
    );
    expect(electricity.chapters.length, greaterThanOrEqualTo(2));
    expect(
      electricity.chapters.expand((c) => c.lessons).length,
      greaterThanOrEqualTo(6),
    );
    final numberSystems =
        mathMerged!.modules.firstWhere((m) => m.id == 'mod_number_systems');
    expect(
      numberSystems.chapters.first.lessons.length,
      greaterThanOrEqualTo(6),
      reason: 'Grade 9 Number Systems chapter should have full AP Ch.1 coverage',
    );
    expect(
      allLessons.any(
        (l) => l.subject == 'mathematics' && l.grade == 9 && l.title.contains('1.1 Natural'),
      ),
      isTrue,
      reason: 'Number Systems lesson missing for grade 9',
    );
    expect(inBand.length, greaterThanOrEqualTo(25));
  });
}
