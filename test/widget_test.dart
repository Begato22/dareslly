import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'package:darselly/main.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  Future<void> openLoginScreen(WidgetTester tester) async {
    await tester.pumpWidget(const DarsellyApp());
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
  }

  testWidgets('logs in with fixed credentials', (WidgetTester tester) async {
    await openLoginScreen(tester);

    expect(find.text('أهلا بعودتك'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).at(0), 'eslam');
    await tester.enterText(find.byType(TextFormField).at(1), '123456');
    await tester.tap(find.byIcon(Icons.login));
    await tester.pumpAndSettle();

    expect(find.text('لوحة التحكم'), findsOneWidget);
    expect(
      find.text('مرحبا، Eslam Ramadan. اختر ما تريد عمله الآن.'),
      findsOneWidget,
    );
    expect(find.text('إنشاء امتحان'), findsOneWidget);
    expect(find.text('بنك الأسئلة'), findsNothing);
    expect(find.text('استيراد الأسئلة'), findsNothing);
  });

  testWidgets('shows an error for invalid credentials', (
    WidgetTester tester,
  ) async {
    await openLoginScreen(tester);

    await tester.enterText(find.byType(TextFormField).at(0), 'wrong');
    await tester.enterText(find.byType(TextFormField).at(1), 'password');
    await tester.tap(find.byIcon(Icons.login));
    await tester.pump();

    expect(find.text('اسم المستخدم أو كلمة المرور غير صحيحة.'), findsOneWidget);
  });
}
