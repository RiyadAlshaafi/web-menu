import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:menu_web_v1/features/app_feature.dart';

void main() {
  test('online device roles survive feature filtering; legacy and offline devices allow both roles', () {
    for (final role in DeviceRole.values) {
      final config = '{"device_role":"${role.name}","features":[]}';
      final set = FeatureSet.fromJson(config).intersect(FeatureSet.all);
      expect(set.deviceRole, role);
      expect(set.deviceRole.allowsOwner, role != DeviceRole.cashier);
      expect(set.deviceRole.allowsCashier, role != DeviceRole.owner);
    }
    expect(FeatureSet.fromJson('{"features":[]}').deviceRole, DeviceRole.both);
    expect(FeatureSet.fromJson('{"mode":"offline","device_role":"owner","features":[]}').deviceRole, DeviceRole.both);
  });

  test('every feature has a unique key', () {
    final keys = AppFeature.values.map((f) => f.key).toSet();
    expect(keys.length, AppFeature.values.length);
  });

  test('all allows every feature', () {
    for (final feature in AppFeature.values) {
      expect(FeatureSet.all.allows(feature), isTrue, reason: feature.key);
    }
  });

  test('fromKeys keeps listed features and drops the rest', () {
    final set = FeatureSet.fromKeys(['tables', 'expenses']);
    expect(set.allows(AppFeature.tables), isTrue);
    expect(set.allows(AppFeature.expenses), isTrue);
    expect(set.allows(AppFeature.discounts), isFalse);
  });

  test('fromKeys ignores unknown keys, including removed ones', () {
    final set = FeatureSet.fromKeys(['expenses', 'wages', 'shifts', 'not_a_feature']);
    expect(set.allows(AppFeature.expenses), isTrue);
    expect(AppFeature.fromKey('wages'), isNull);
    expect(AppFeature.fromKey('shifts'), isNull);
  });

  test('a feature is off when the feature it needs is off', () {
    final set = FeatureSet.fromKeys(['qr_ordering', 'location_check']);
    expect(set.allows(AppFeature.qrOrdering), isFalse);
    expect(set.allows(AppFeature.locationCheck), isFalse);
  });

  test('a feature chain is on when every link is on', () {
    final set = FeatureSet.fromKeys(['tables', 'qr_ordering', 'location_check']);
    expect(set.allows(AppFeature.locationCheck), isTrue);
  });

  test('fromJson reads the installer file', () {
    final set = FeatureSet.fromJson('{"features": ["reports", "expenses"]}');
    expect(set.mode, InstallMode.online);
    expect(set.allows(AppFeature.reports), isTrue);
    expect(set.allows(AppFeature.expenses), isTrue);
    expect(set.allows(AppFeature.tables), isFalse);
  });

  test('fromJson with an empty list allows only core and the standard features', () {
    final listed = [for (final feature in AppFeature.values) '"${feature.key}"'].join(', ');
    final set = FeatureSet.fromJson('{"features": [], "listed": [$listed]}');
    for (final feature in AppFeature.values) {
      expect(set.allows(feature), feature.standard, reason: feature.key);
    }
    expect([for (final f in AppFeature.values) if (f.standard) f], [AppFeature.expenses, AppFeature.reports, AppFeature.paymentTypes]);
  });

  test('menu design is online only and needs QR ordering', () {
    final online = FeatureSet.fromKeys(['menu_design']);
    expect(online.allows(AppFeature.menuDesign), isFalse, reason: 'no QR ordering');
    expect(FeatureSet.fromKeys(['menu_design', 'qr_ordering', 'tables']).allows(AppFeature.menuDesign), isTrue);
    final offline = FeatureSet.fromKeys(['menu_design', 'qr_ordering', 'tables'], mode: InstallMode.offline);
    expect(offline.allows(AppFeature.menuDesign), isFalse);
  });

  test('a file from before stock, kitchen printing and dish choices keeps all three on', () {
    final set = FeatureSet.fromJson('{"mode": "offline", "features": ["tables"]}');
    expect(set.allows(AppFeature.stock), isTrue);
    expect(set.allows(AppFeature.kitchenPrinter), isTrue);
    expect(set.allows(AppFeature.dishChoices), isTrue);
    expect(set.allows(AppFeature.waiterPhones), isTrue, reason: 'tills set up before 2.7.8 keep their waiter phones');
    expect(set.allows(AppFeature.cashDrawer), isTrue);
    expect(set.allows(AppFeature.moveTables), isTrue);
    expect(set.allows(AppFeature.serviceCharge), isTrue);
    expect(set.allows(AppFeature.discounts), isFalse);
  });

  test('a 2.7.7 setup that never showed the new boxes keeps them on after the update', () {
    final set = FeatureSet.fromJson(
      '{"mode": "online", "features": ["tables", "stock"], "listed": ["tables", "qr_ordering", "stock", "kitchen_printer", "dish_choices"]}',
    );
    expect(set.allows(AppFeature.waiterPhones), isTrue);
    expect(set.allows(AppFeature.cashDrawer), isTrue);
    expect(set.allows(AppFeature.moveTables), isTrue);
    expect(set.allows(AppFeature.serviceCharge), isTrue);
    expect(set.allows(AppFeature.kitchenPrinter), isFalse, reason: 'shown and left unticked');
    expect(set.allows(AppFeature.stock), isTrue);
  });

  test('a 2.7.7 setup that never showed the new boxes keeps them on after the update', () {
    final set = FeatureSet.fromJson(
      '{"mode": "online", "features": ["tables", "stock"], "listed": ["tables", "qr_ordering", "stock", "kitchen_printer", "dish_choices"]}',
    );
    expect(set.allows(AppFeature.waiterPhones), isTrue);
    expect(set.allows(AppFeature.cashDrawer), isTrue);
    expect(set.allows(AppFeature.moveTables), isTrue);
    expect(set.allows(AppFeature.serviceCharge), isTrue);
    expect(set.allows(AppFeature.kitchenPrinter), isFalse, reason: 'shown and left unticked');
    expect(set.allows(AppFeature.stock), isTrue);
  });

  test('a setup that listed the new boxes and left them unticked turns them off', () {
    final set = FeatureSet.fromJson(
      '{"mode": "offline", "features": ["tables"], "listed": ["tables", "cash_drawer", "move_tables", "service_charge"]}',
    );
    expect(set.allows(AppFeature.cashDrawer), isFalse);
    expect(set.allows(AppFeature.moveTables), isFalse);
    expect(set.allows(AppFeature.serviceCharge), isFalse);
  });

  test('moving tables and the service charge need tables', () {
    final set = FeatureSet.fromKeys(['move_tables', 'service_charge', 'cash_drawer']);
    expect(set.allows(AppFeature.moveTables), isFalse);
    expect(set.allows(AppFeature.serviceCharge), isFalse);
    expect(set.allows(AppFeature.cashDrawer), isTrue);
  });

  test('a newer setup that showed stock and kitchen printing and left them unticked turns them off', () {
    final set = FeatureSet.fromJson('{"mode": "online", "features": ["tables"], "listed": ["tables", "stock", "kitchen_printer"]}');
    expect(set.allows(AppFeature.stock), isFalse);
    expect(set.allows(AppFeature.kitchenPrinter), isFalse);
    final ticked = FeatureSet.fromJson('{"mode": "offline", "features": ["stock", "kitchen_printer"], "listed": ["stock", "kitchen_printer"]}');
    expect(ticked.allows(AppFeature.stock), isTrue, reason: 'stock works offline');
    expect(ticked.allows(AppFeature.kitchenPrinter), isTrue, reason: 'kitchen printing works offline');
  });

  test('a setup that showed dish choices and left the box unticked turns them off; ticked keeps them', () {
    final off = FeatureSet.fromJson('{"mode": "online", "features": ["tables"], "listed": ["tables", "dish_choices"]}');
    expect(off.allows(AppFeature.dishChoices), isFalse);
    final on = FeatureSet.fromJson('{"mode": "offline", "features": ["dish_choices"], "listed": ["dish_choices"]}');
    expect(on.allows(AppFeature.dishChoices), isTrue, reason: 'dish choices work offline');
  });

  test('fromJson falls back to all when there is no file or it is broken', () {
    expect(FeatureSet.fromJson(null).allows(AppFeature.discounts), isTrue);
    expect(FeatureSet.fromJson('not json').allows(AppFeature.discounts), isTrue);
    expect(FeatureSet.fromJson('{"features": "tables"}').allows(AppFeature.discounts), isTrue);
  });

  test('offline mode offers only features that work without internet', () {
    final offered = AppFeature.offeredIn(InstallMode.offline);
    expect(offered, [
      AppFeature.tables,
      AppFeature.discounts,
      AppFeature.dishToggle,
      AppFeature.expenses,
      AppFeature.reports,
      AppFeature.branding,
      AppFeature.paymentTypes,
      AppFeature.stock,
      AppFeature.kitchenPrinter,
      AppFeature.dishChoices,
      AppFeature.waiterPhones,
      AppFeature.cashDrawer,
      AppFeature.moveTables,
      AppFeature.serviceCharge,
      AppFeature.languages,
      AppFeature.takeoutLayout,
      AppFeature.receiptEditor,
      AppFeature.costCalculator,
      AppFeature.materialStock,
      AppFeature.presto,
    ]);
    expect(AppFeature.offeredIn(InstallMode.online), AppFeature.values);
  });

  test('offline mode blocks online features even if they are listed', () {
    final set = FeatureSet.fromJson('{"mode": "offline", "features": ["tables", "qr_ordering", "location_check", "expenses"]}');
    expect(set.mode, InstallMode.offline);
    expect(set.allows(AppFeature.expenses), isTrue);
    expect(set.allows(AppFeature.tables), isTrue, reason: 'tables work offline as open tabs');
    expect(set.allows(AppFeature.qrOrdering), isFalse);
    expect(set.allows(AppFeature.locationCheck), isFalse);
  });

  test('reads the cafe slot picked in an online setup', () {
    expect(FeatureSet.fromJson('{"mode": "online", "features": [], "slot": 3}').slot, 3);
    expect(FeatureSet.fromJson('{"mode": "online", "features": []}').slot, isNull);
    expect(FeatureSet.all.slot, isNull);
  });

  test('ignores a slot that is out of range, not a number, or on an offline install', () {
    expect(FeatureSet.fromJson('{"features": [], "slot": 0}').slot, isNull);
    expect(FeatureSet.fromJson('{"features": [], "slot": 9}').slot, isNull);
    expect(FeatureSet.fromJson('{"features": [], "slot": "3"}').slot, isNull);
    expect(FeatureSet.fromJson('{"mode": "offline", "features": [], "slot": 3}').slot, isNull);
  });

  test('an unknown mode is read as online', () {
    expect(FeatureSet.fromJson('{"mode": "x", "features": []}').mode, InstallMode.online);
  });

  test('intersect keeps only features both sets allow', () {
    final installer = FeatureSet.fromKeys(['tables', 'stock']);
    final paid = FeatureSet.fromKeys(['tables', 'discounts']);
    final both = installer.intersect(paid);
    expect(both.allows(AppFeature.tables), isTrue);
    expect(both.allows(AppFeature.stock), isFalse);
    expect(both.allows(AppFeature.discounts), isFalse);
  });

  test('intersect is offline when either side is offline', () {
    final installer = FeatureSet.fromKeys(['qr_ordering', 'tables', 'expenses'], mode: InstallMode.offline);
    final both = installer.intersect(FeatureSet.all);
    expect(both.mode, InstallMode.offline);
    expect(both.allows(AppFeature.qrOrdering), isFalse);
    expect(both.allows(AppFeature.expenses), isTrue);
  });

  group('server', () {
    const url = 'https://abcdefgh.supabase.co';
    const key = 'sb_publishable_AbC_12-x';

    test('file without server keys stays on the main server', () {
      final set = FeatureSet.fromJson('{"mode": "online", "features": [], "slot": 2}');
      expect(set.server, isNull);
      expect(set.slot, 2);
    });

    test('reads an extra server picked in setup', () {
      final set = FeatureSet.fromJson(
        '{"mode": "online", "features": [], "slot": 3, "server": 2, "server_url": "$url/", "server_key": "$key"}',
      );
      expect(set.server?.id, 2);
      expect(set.server?.url, url);
      expect(set.server?.key, key);
    });

    test('ignores a non-Supabase url', () {
      final set = FeatureSet.fromJson(
        '{"mode": "online", "features": [], "server": 2, "server_url": "http://evil.example.com", "server_key": "$key"}',
      );
      expect(set.server, isNull);
    });

    test('ignores a secret key', () {
      final set = FeatureSet.fromJson(
        '{"mode": "online", "features": [], "server": 2, "server_url": "$url", "server_key": "sb_secret_xyz"}',
      );
      expect(set.server, isNull);
    });

    test('offline installs never use a server', () {
      final set = FeatureSet.fromJson(
        '{"mode": "offline", "features": [], "server": 2, "server_url": "$url", "server_key": "$key"}',
      );
      expect(set.server, isNull);
    });
  });

  group('the Windows setup lists the same features as the app', () {
    final iss = File('windows/installer/cafe_pos.iss').readAsStringSync();
    Set<String> keysIn(String text) => {for (final m in RegExp(r"'([a-z_]+)'").allMatches(text)) m.group(1)!};
    String block(String start, String end) {
      final from = iss.indexOf(start);
      expect(from, isNot(-1), reason: start);
      return iss.substring(from, iss.indexOf(end, from));
    }

    test('every optional feature has a checkbox, and the count matches', () {
      final listed = [for (final m in RegExp(r"FeatureKeys\[\d+\] := '([a-z_]+)'").allMatches(iss)) m.group(1)!];
      final optional = {for (final f in AppFeature.values) if (!f.standard) f.key};
      expect(listed.toSet(), optional);
      expect(iss, contains('FeatureCount = ${listed.length};'));
    });

    test('added-later, offline and needs-another-feature match', () {
      final addedLater = keysIn(block('function AddedLater', 'end;'));
      expect(addedLater, {for (final f in AppFeature.values) if (f.addedLater) f.key});
      final onlineOnly = keysIn(block('function WorksOffline', 'end;'));
      expect(onlineOnly, {for (final f in AppFeature.values) if (!f.worksOffline && !f.standard) f.key});
      final required = {
        for (final m in RegExp(r"'([a-z_]+)': Result := '([a-z_]+)';").allMatches(block('function RequiredKey', 'end;')))
          m.group(1)!: m.group(2)!,
      };
      expect(required, {for (final f in AppFeature.values) if (f.requires case final needed?) f.key: needed.key});
    });

    test('material stock needs the Cost Calculator', () {
      final costsOnly = FeatureSet.fromKeys(const ['cost_calculator']);
      expect(costsOnly.allows(AppFeature.materialStock), isFalse);
      expect(FeatureSet.fromKeys(const ['material_stock']).allows(AppFeature.materialStock), isFalse);
      for (final mode in InstallMode.values) {
        expect(FeatureSet.fromKeys(const ['cost_calculator', 'material_stock'], mode: mode).allows(AppFeature.materialStock), isTrue);
      }
    });
  });
}
