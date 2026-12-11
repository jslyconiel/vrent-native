import 'package:flutter_test/flutter_test.dart';

import 'package:vrent/core/performance/performance_config.dart';
import 'package:vrent/core/performance/search_debouncer.dart';

void main() {
  group('Image optimization', () {
    test('mobile image decode width', () {
      expect(
        PerformanceConfig.imageDecodeWidth(
          logicalWidth: 300,
          devicePixelRatio: 2,
        ),
        600,
      );
    });

    test('large image respects maximum width', () {
      expect(
        PerformanceConfig.imageDecodeWidth(
          logicalWidth: 1000,
          devicePixelRatio: 3,
        ),
        960,
      );
    });

    test('thumbnail respects custom maximum', () {
      expect(
        PerformanceConfig.imageDecodeWidth(
          logicalWidth: 300,
          devicePixelRatio: 3,
          maximumWidth: 480,
        ),
        480,
      );
    });

    test('invalid dimensions are rejected', () {
      expect(
        () => PerformanceConfig.imageDecodeWidth(
          logicalWidth: 0,
          devicePixelRatio: 2,
        ),
        throwsArgumentError,
      );
    });

    test('image cache is limited to 64 MiB', () {
      expect(PerformanceConfig.imageCacheBytes, 64 * 1024 * 1024);
    });
  });

  group('Pagination', () {
    test('normal page size is preserved', () {
      expect(PerformanceConfig.normalizePageSize(20), 20);
    });

    test('large page size is limited', () {
      expect(PerformanceConfig.normalizePageSize(500), 100);
    });

    test('minimum page size is one', () {
      expect(PerformanceConfig.normalizePageSize(0), 1);
    });
  });

  group('Search debouncing', () {
    testWidgets('only the latest search runs', (tester) async {
      final debouncer = SearchDebouncer();

      var calls = 0;

      debouncer.run(() => calls++);
      debouncer.run(() => calls++);
      debouncer.run(() => calls++);

      await tester.pump(const Duration(milliseconds: 350));

      expect(calls, 1);

      debouncer.dispose();
    });

    testWidgets('disposed search does not execute', (tester) async {
      final debouncer = SearchDebouncer();

      var calls = 0;

      debouncer.run(() => calls++);
      debouncer.dispose();

      await tester.pump(const Duration(milliseconds: 350));

      expect(calls, 0);
    });
  });
}
