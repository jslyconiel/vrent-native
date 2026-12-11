import 'package:flutter_test/flutter_test.dart';
import 'package:vrent/core/theme/vrent_design.dart';
import 'package:vrent/core/widgets/vrent_stats_grid.dart';

void main() {
  group('Responsive property layout', () {
    test('small mobile uses one column', () {
      expect(VRentDesign.propertyColumns(320), 1);
    });

    test('standard mobile uses one column', () {
      expect(VRentDesign.propertyColumns(390), 1);
    });

    test('tablet uses two columns', () {
      expect(VRentDesign.propertyColumns(768), 2);
    });

    test('desktop uses three columns', () {
      expect(VRentDesign.propertyColumns(1280), 3);
    });

    test('large desktop uses four columns', () {
      expect(VRentDesign.propertyColumns(1920), 4);
    });
  });

  group('Responsive dashboard statistics', () {
    test('small mobile uses one column', () {
      expect(VRentStatsGrid.columnsForWidth(320), 1);
    });

    test('standard mobile uses two columns', () {
      expect(VRentStatsGrid.columnsForWidth(390), 2);
    });

    test('tablet uses three columns', () {
      expect(VRentStatsGrid.columnsForWidth(900), 3);
    });

    test('desktop uses four columns', () {
      expect(VRentStatsGrid.columnsForWidth(1440), 4);
    });
  });
}
