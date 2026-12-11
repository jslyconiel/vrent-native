import 'package:flutter_test/flutter_test.dart';
import 'package:vrent/core/theme/vrent_design.dart';

void main() {
  group('VRent responsive design', () {
    test('mobile layout', () {
      expect(VRentDesign.isMobile(390), isTrue);
      expect(VRentDesign.propertyColumns(390), 1);
      expect(VRentDesign.horizontalPadding(390), 16);
    });

    test('tablet layout', () {
      expect(VRentDesign.isTablet(768), isTrue);
      expect(VRentDesign.propertyColumns(768), 2);
      expect(VRentDesign.horizontalPadding(768), 24);
    });

    test('desktop layout', () {
      expect(VRentDesign.isDesktop(1280), isTrue);
      expect(VRentDesign.propertyColumns(1280), 3);
      expect(VRentDesign.horizontalPadding(1280), 32);
    });

    test('large desktop layout', () {
      expect(VRentDesign.propertyColumns(1920), 4);
    });

    test('minimum touch target', () {
      expect(VRentDesign.minimumTouchTarget, 48);
    });

    test('responsive breakpoint boundaries', () {
      expect(VRentDesign.isMobile(599), isTrue);
      expect(VRentDesign.isTablet(600), isTrue);
      expect(VRentDesign.isTablet(1023), isTrue);
      expect(VRentDesign.isDesktop(1024), isTrue);
    });
  });
}
