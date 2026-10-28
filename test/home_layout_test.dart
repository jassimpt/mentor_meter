import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:web_scoket/features/MentorMeter/modules/auth/controllers/auth_controller.dart';
import 'package:web_scoket/features/MentorMeter/modules/home/home_screen.dart';
import 'package:web_scoket/features/MentorMeter/modules/reviewForm/controller/review_controller.dart';

class _LocalReviews extends ReviewController {
  @override
  Future<void> loadPaymentAmount() async {}

  @override
  Future<void> fetchReviews(
      {int? limit,
      int? offset,
      String orderBy = 'created_at',
      bool ascending = false}) async {}

  @override
  String get totalPaymentThisMonthFormatted => '₹123456789.00';

  @override
  String get totalEarningsTodayFormatted => '₹123456789.00';
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final width in [320.0, 390.0]) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('dashboard fits ${width}px with ${scale}x text',
          (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 844);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        PackageInfo.setMockInitialValues(
            appName: 'MentorMeter',
            packageName: 'com.pt.mentormeter',
            version: '3.0.0',
            buildNumber: '1',
            buildSignature: '');
        await tester.pumpWidget(MultiProvider(
          providers: [
            ChangeNotifierProvider(create: (_) => AuthController()),
            ChangeNotifierProvider<ReviewController>(
                create: (_) => _LocalReviews()),
          ],
          child: MaterialApp(
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const HomeScreenMentor(),
          ),
        ));
        await tester.pumpAndSettle();
        expect(find.text('Total Reviews'), findsOneWidget);
        expect(find.text("Today's Earnings"), findsOneWidget);
        expect(find.text('Save Review'), findsOneWidget);
        expect(find.text('Schedule'), findsOneWidget);
        expect(tester.takeException(), isNull);
        await tester.pumpWidget(const SizedBox());
      });
    }
  }
}
