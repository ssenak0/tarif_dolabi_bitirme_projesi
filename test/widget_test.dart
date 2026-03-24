import 'package:flutter_test/flutter_test.dart';
import 'package:tarif_dolabi/main.dart';

void main() {
  testWidgets('Uygulama yükleme testi', (WidgetTester tester) async {
    // TarifDolabiApp'i başlat (Artık MyApp değil!)
    await tester.pumpWidget(const TarifDolabiApp());

    // Ana sayfa yazısının ekranda olup olmadığını kontrol et
    expect(find.text('Ana Sayfa'), findsOneWidget);
  });
}
