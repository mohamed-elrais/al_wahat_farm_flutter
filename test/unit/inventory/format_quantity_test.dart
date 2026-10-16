import 'package:al_wahat_farm_flutter/features/inventory/presentation/inventory_screen.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('quantities show at most 2 decimals, halves rounded up', () {
    expect(formatQuantity(2.565), '2.57');
    expect(formatQuantity(26.435), '26.44');
    expect(formatQuantity(3), '3');
    expect(formatQuantity(0.1), '0.1');
    expect(formatQuantity(42.133), '42.13');
    expect(formatQuantity(1000.005), '1000.01');
    expect(formatQuantity(0), '0');
    expect(formatQuantity(-2.565), '-2.57');
    expect(formatQuantity(-0.001), '0');
  });
}
