// Comprueba que la identidad visual se carga y se adapta a anchos reducidos.
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gd_tickets/branding/brand.dart';

void main() {
  testWidgets('El símbolo oficial está incluido y el panel cabe en móvil', (
    tester,
  ) async {
    final asset = await rootBundle.load('assets/branding/mark.png');
    expect(asset.lengthInBytes, greaterThan(0));
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: Center(
            child: SizedBox(width: 260, child: BrandPanel(wide: false)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Global Data Tickets'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('La barra reutiliza el símbolo y el nombre', (tester) async {
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(appBar: AppBar(title: const BrandTitle()))),
    );
    await tester.pumpAndSettle();
    expect(find.text('GD-Tickets'), findsOneWidget);
    expect(find.byType(Image), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
