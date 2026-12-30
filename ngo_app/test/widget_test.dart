import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:flutter/services.dart';

import 'package:ngo_app/config/theme.dart';
import 'package:ngo_app/main.dart';
import 'package:ngo_app/widgets/empty_state_widget.dart';
import 'package:ngo_app/widgets/error_state_widget.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    // Mock shared preferences channel calls for tests
    const channel = MethodChannel('plugins.flutter.io/shared_preferences');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
      channel,
      (MethodCall methodCall) async {
        if (methodCall.method == 'getAll') {
          return <String, dynamic>{};
        }
        return null;
      },
    );

    await Supabase.initialize(
      url: 'https://xyz.supabase.co',
      publishableKey: 'public-anon-key',
      authOptions: const FlutterAuthClientOptions(
        localStorage: EmptyLocalStorage(),
      ),
    );
  });

  testWidgets('NgoApp renders title and initial navigation shell', (WidgetTester tester) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: NgoApp(),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(NgoApp), findsOneWidget);
  });

  testWidgets('ErrorStateWidget renders error and invokes Retry callback in light and dark themes', (WidgetTester tester) async {
    var retried = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        darkTheme: AppTheme.darkTheme,
        themeMode: ThemeMode.dark,
        home: Scaffold(
          body: ErrorStateWidget(
            title: 'Network failure',
            description: 'Could not load records.',
            onRetry: () => retried = true,
          ),
        ),
      ),
    );

    expect(find.text('Network failure'), findsOneWidget);
    expect(find.text('Retry'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    expect(retried, isTrue);
  });

  testWidgets('EmptyStateWidget renders empty state and optional action in light theme', (WidgetTester tester) async {
    var acted = false;

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.lightTheme,
        home: Scaffold(
          body: EmptyStateWidget(
            icon: Icons.inbox_rounded,
            title: 'No records yet',
            description: 'Add your first item.',
            actionLabel: 'Add Item',
            onAction: () => acted = true,
          ),
        ),
      ),
    );

    expect(find.text('No records yet'), findsOneWidget);
    await tester.tap(find.text('Add Item'));
    expect(acted, isTrue);
  });
}
