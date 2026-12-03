import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

/// Automated Architectural Fitness Test enforcing FSD v2.1 Unidirectional Import Law
/// (`app -> features -> entities -> shared`, zero cross-feature imports)
/// and Standard Afghan Dari (`LANGUAGE.md`) zero-Iranian-terminology policy.
void main() {
  final libDir = Directory('lib');

  test('FSD v2.1 unidirectional import boundaries hold across lib/', () {
    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'));

    for (final file in dartFiles) {
      final path = file.path.replaceAll('\\', '/');
      final content = file.readAsStringSync();
      final imports = RegExp(r'''import\s+['"]([^'"]+)['"]''')
          .allMatches(content)
          .map((RegExpMatch m) => m.group(1)!)
          .toList();

      if (path.contains('/shared/')) {
        for (final imp in imports) {
          expect(imp.contains('/entities/'), isFalse, reason: '$path must not import entities/');
          expect(imp.contains('/features/'), isFalse, reason: '$path must not import features/');
          expect(imp.contains('/app/'), isFalse, reason: '$path must not import app/');
        }
      }

      if (path.contains('/entities/')) {
        for (final imp in imports) {
          expect(imp.contains('/features/'), isFalse, reason: '$path must not import features/');
          expect(imp.contains('/app/'), isFalse, reason: '$path must not import app/');
        }
      }

      final featureMatch = RegExp(r'/features/([^/]+)/').firstMatch(path);
      if (featureMatch != null) {
        final currentFeature = featureMatch.group(1)!;
        for (final imp in imports) {
          expect(imp.contains('/app/'), isFalse, reason: '$path must not import app/');
          final importedFeature = RegExp(r'/features/([^/]+)/').firstMatch(imp)?.group(1);
          if (importedFeature != null) {
            expect(
              importedFeature,
              equals(currentFeature),
              reason: '$path violates FSD by importing sibling feature $importedFeature',
            );
          }
        }
      }
    }
  });

  test('Zero forbidden Iranian terms exist in Afghan Dari UI code', () {
    const forbiddenExactSubstrings = <String>[
      'پیامک',
      'رمز پویا',
      'کارت ملی',
      'شبا',
      'قبض',
      'دلار',
      'فروردین',
      'اردیبهشت',
      'خرداد',
      'مرداد',
      'شهریور',
      'آبان',
      'آذر',
      'بهمن',
      'اسفند',
    ];
    // Short 2-3 letter month words checked on Persian word boundaries so words like 'معتمدی' or 'ودیعه' are not misclassified
    const forbiddenStandaloneWords = <String>['تیر', 'مهر', 'دی'];

    final dartFiles = libDir
        .listSync(recursive: true)
        .whereType<File>()
        .where((File f) => f.path.endsWith('.dart'));

    for (final file in dartFiles) {
      final content = file.readAsStringSync();
      for (final term in forbiddenExactSubstrings) {
        expect(
          content.contains(term),
          isFalse,
          reason: '${file.path} contains forbidden non-Afghan term: $term',
        );
      }
      for (final word in forbiddenStandaloneWords) {
        final re = RegExp('(^|[^\\u0600-\\u06FF\\u200C])$word(\$|[^\\u0600-\\u06FF\\u200C])');
        expect(
          re.hasMatch(content),
          isFalse,
          reason: '${file.path} contains forbidden standalone non-Afghan month: $word',
        );
      }
    }
  });
}
