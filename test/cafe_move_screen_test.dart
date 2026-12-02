import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/data/app_database.dart';
import 'package:menu_web_v1/l10n/app_localizations.dart';
import 'package:menu_web_v1/main.dart';
import 'package:menu_web_v1/models/models.dart';
import 'package:menu_web_v1/offline/offline_sync.dart';
import 'package:menu_web_v1/offline/outbox_store.dart';
import 'package:menu_web_v1/state/cafe_store.dart';

void main() {
  late CafeStore store;
  setUp(() {
    final db = AppDatabase.instance;
    db.cafeRoute = null;
    db.boundRestaurantId = null;
    db.restaurantId = null;
    db.cafeMoveState = 'preparing';
    db.cafeMoveBlock = null;
    store = CafeStore(db)..authKind = AuthKind.cashier;
  });
  tearDown(() => store.dispose());

  Widget screen({String locale = 'en'}) => MaterialApp(
    locale: Locale(locale),
    localizationsDelegates: AppLocalizations.localizationsDelegates,
    supportedLocales: AppLocalizations.supportedLocales,
    home: AnimatedBuilder(
      animation: store,
      builder: (_, _) => CafeMoveScreen(store: store),
    ),
  );

  test('a signed-out till can authenticate during preparing, then sales remain gated', () {
    store.authKind = AuthKind.none;
    expect(store.cafeMoveBlocked, isFalse);
    store.authKind = AuthKind.cashier;
    expect(store.cafeMoveBlocked, isTrue);
    store.authKind = AuthKind.none;
    store.db.cafeMoveState = 'frozen';
    expect(store.cafeMoveBlocked, isTrue);
    store.db.cafeMoveState = 'active';
    store.db.cafeMoveBlock = 'restart';
    expect(store.cafeMoveBlocked, isTrue);
  });

  testWidgets(
    'clearing a draft requires confirmation and preserves the durable receipt queue',
    (tester) async {
      final queue = MemoryOutboxStore();
      store.offline = OfflineSync(
        store: queue,
        rpc: (_, _) async => {'ok': true},
      );
      await store.offline!.enqueue(
        OutboxItem(
          id: 'saved-receipt',
          kind: 'takeout',
          payload: {
            'params': {'p_client_id': 'saved-receipt'},
          },
          createdAt: DateTime.utc(2026),
        ),
      );
      store.takeoutTicket.add(
        OrderLine(menuItemId: 'coffee', name: 'Coffee', qty: 1, unitPrice: 5),
      );
      await tester.pumpWidget(screen());
      await tester.pumpAndSettle();
      await tester.tap(find.text('Clear unsent ticket'));
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Cancel'));
      await tester.pumpAndSettle();
      expect(store.takeoutTicket, hasLength(1));
      await tester.tap(find.text('Clear unsent ticket'));
      await tester.pumpAndSettle();
      await tester.tap(
        find
            .descendant(
              of: find.byType(AlertDialog),
              matching: find.text('Clear unsent ticket'),
            )
            .last,
      );
      await tester.pumpAndSettle();
      expect(store.takeoutTicket, isEmpty);
      expect((await queue.pending()).single.id, 'saved-receipt');
      expect(await queue.failed(), isEmpty);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'restart screen is translated and handles a narrow Arabic display',
    (tester) async {
      tester.view.physicalSize = const Size(320, 640);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      store.db.cafeMoveBlock = 'restart';
      await tester.pumpWidget(screen(locale: 'ar'));
      await tester.pumpAndSettle();
      expect(find.text('أعد تشغيل طاولة للاتصال مجدداً'), findsOneWidget);
      expect(find.text('تحقق مجدداً'), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
