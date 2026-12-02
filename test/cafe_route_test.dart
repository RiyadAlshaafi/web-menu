import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:menu_web_v1/data/cafe_route.dart';
import 'package:menu_web_v1/offline/offline_sync.dart';
import 'package:menu_web_v1/offline/outbox_store.dart';

const cafeId = '11111111-1111-4111-8111-111111111111';

Map<String, dynamic> route({
  int server = 2,
  String url = 'https://next.supabase.co',
}) => {
  'ok': true,
  'found': true,
  'restaurant_id': cafeId,
  'server_id': server,
  'slot': 4,
  'generation': 2,
  'state': 'active',
  'url': url,
  'publishable_key': 'sb_publishable_test',
  'job_id': null,
};

OutboxItem receipt() => OutboxItem(
  id: 'receipt',
  kind: 'takeout',
  payload: {
    'params': {'p_client_id': 'receipt'},
  },
  createdAt: DateTime.utc(2026),
);

void main() {
  test(
    'stable identity resolves destination without a session or redirects',
    () async {
      final resolved = await resolveCafeRoute(
        mainUrl: 'https://main.supabase.co',
        mainKey: 'main-public',
        restaurantId: cafeId,
        serverId: 1,
        slot: 1,
        client: MockClient((request) async {
          expect(
            request.url.toString(),
            'https://main.supabase.co/rest/v1/rpc/resolve_cafe_route',
          );
          expect(request.followRedirects, isFalse);
          expect(request.headers.containsKey('Authorization'), isFalse);
          expect(jsonDecode(request.body), {
            'p_restaurant_id': cafeId,
            'p_server_id': 1,
            'p_slot': 1,
          });
          return http.Response(jsonEncode(route()), 200);
        }),
      );
      expect(resolved!.restaurantId, cafeId);
      expect(resolved.serverId, 2);
      expect(resolved.slot, 4);
      expect(resolved.generation, 2);
    },
  );

  test(
    'main server route uses trusted compiled connection, not response URL',
    () {
      final resolved = CafeRoute.fromJson(
        route(server: 1, url: 'https://attacker.example'),
        mainUrl: 'https://main.supabase.co',
        mainKey: 'trusted-public',
      );
      expect(resolved.url, 'https://main.supabase.co');
      expect(resolved.key, 'trusted-public');
    },
  );

  test(
    'untrusted destinations and stale response identity fail closed',
    () async {
      for (final url in [
        'http://next.supabase.co',
        'https://evil.example',
        'https://next.supabase.co/path',
        'https://next.supabase.co.evil.com',
      ]) {
        expect(
          () => CafeRoute.fromJson(
            route(url: url),
            mainUrl: 'https://main.supabase.co',
            mainKey: 'main',
          ),
          throwsFormatException,
        );
      }
      await expectLater(
        resolveCafeRoute(
          mainUrl: 'https://main.supabase.co',
          mainKey: 'main',
          restaurantId: '22222222-2222-4222-8222-222222222222',
          serverId: 1,
          client: MockClient(
            (_) async => http.Response(jsonEncode(route()), 200),
          ),
        ),
        throwsA(isA<CafeRouteUnavailable>()),
      );
    },
  );

  test('only explicit missing route permits legacy source; malformed and failures do not', () async {
    Future<CafeRoute?> resolve(int code, String body) => resolveCafeRoute(
      mainUrl: 'https://main.supabase.co',
      mainKey: 'main',
      serverId: 1,
      slot: 1,
      client: MockClient((_) async => http.Response(body, code)),
    );
    expect(await resolve(404, '{"code":"PGRST202"}'), isNull);
    await expectLater(resolve(404, ''), throwsA(isA<CafeRouteUnavailable>()));
    expect(await resolve(200, '{"ok":true,"found":false}'), isNull);
    await expectLater(resolve(503, ''), throwsA(isA<CafeRouteUnavailable>()));
    await expectLater(
      resolve(200, '{"ok":true}'),
      throwsA(isA<CafeRouteUnavailable>()),
    );
  });

  test('pending, failed or currently flushing work prevents changing server queues', () {
    expect(cafeRouteMayChange(pending: 0, failed: 0, flushing: false), isTrue);
    expect(cafeRouteMayChange(pending: 1, failed: 0, flushing: false), isFalse);
    expect(cafeRouteMayChange(pending: 0, failed: 1, flushing: false), isFalse);
    expect(cafeRouteMayChange(pending: 0, failed: 0, flushing: true), isFalse);
  });

  test('every move generation requires fresh sign-in even on returning to an old server', () {
    final old = CafeRoute.fromJson(
      route(),
      mainUrl: 'https://main.supabase.co',
      mainKey: 'main',
    );
    final next = CafeRoute.fromJson(
      {...route(), 'generation': 3},
      mainUrl: 'https://main.supabase.co',
      mainKey: 'main',
    );
    expect(cafeRouteNeedsFreshSignIn(old, old, old.url), isFalse);
    expect(cafeRouteNeedsFreshSignIn(old, next, old.url), isTrue);
    final moved = CafeRoute.fromJson(
      route(url: 'https://other.supabase.co'),
      mainUrl: 'https://main.supabase.co',
      mainKey: 'main',
    );
    expect(cafeRouteNeedsFreshSignIn(old, moved, old.url), isTrue);
  });

  test(
    'preparing stops new receipts while already saved receipts may drain',
    () async {
      final sync = OfflineSync(
        store: MemoryOutboxStore(),
        rpc: (_, _) async => {'ok': true},
      );
      await sync.enqueue(receipt());
      sync.acceptingWork = false;
      await expectLater(sync.enqueue(receipt()), throwsStateError);
      expect(await sync.takeNumber(), isNull);
      expect(await sync.flush(), 1);
      expect(sync.pendingCount, 0);
    },
  );

  test(
    'frozen queue preserves every receipt and never calls old server',
    () async {
      var calls = 0;
      final sync = OfflineSync(
        store: MemoryOutboxStore(),
        rpc: (_, _) async {
          calls++;
          return {'ok': true};
        },
      );
      await sync.enqueue(receipt());
      sync.uploadsPaused = true;
      expect(await sync.flush(), 0);
      expect(calls, 0);
      expect(sync.pendingCount, 1);
      expect(sync.failedCount, 0);
    },
  );

  for (final message in [
    'cafe_maintenance',
    'cafe_moved',
    'cafe_move_frozen',
  ]) {
    test('$message response preserves queued work for recovery', () async {
      final sync = OfflineSync(
        store: MemoryOutboxStore(),
        rpc: (_, _) async => {'ok': false, 'error': message},
      );
      await sync.enqueue(receipt());
      expect(await sync.flush(), 0);
      expect(sync.pendingCount, 1);
      expect(sync.failedCount, 0);
      expect(
        classifyUploadError(
          'PostgrestException(message: $message, code: P0001)',
        ),
        UploadError.retryLater,
      );
    });
  }
}
