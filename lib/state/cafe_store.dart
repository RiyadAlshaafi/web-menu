import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:menu_web_v1/l10n/app_localizations.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/default_locale.dart';
import '../platform/alert_sound.dart';
import '../data/admin_reset.dart';
import '../data/app_database.dart';
import '../data/cafe_route.dart';
import '../data/error_codes.dart';
import '../data/local_state_store.dart';
import '../platform/device_location.dart';
import '../platform/device_os.dart';
import '../data/live_updates.dart';
import '../features/app_feature.dart';
import '../features/feature_file.dart';
import '../lan/waiter_hub.dart';
import '../models/models.dart';
import '../core/money.dart';
import '../core/sales_report.dart';
import '../core/time_format.dart';
import '../offline/offline_sync.dart';
import '../offline/outbox_store.dart';
import '../core/report_error.dart';
import '../printing/receipt_settings.dart';
import '../printing/takeout_receipt.dart';
import '../theme/cafe_theme.dart';
import '../update/app_version.dart';
import '../update/release_info.dart';
import '../update/update_checks.dart';
import '../update/update_platform.dart';

part 'cafe_store_settings.dart';
part 'cafe_store_catalog.dart';
part 'cafe_store_orders.dart';
part 'cafe_store_payments.dart';
part 'cafe_store_location.dart';
part 'cafe_store_feedback.dart';
part 'cafe_store_offline.dart';
part 'cafe_store_update.dart';
part 'cafe_store_move.dart';

/// [cashier] is a till; [waiter] is a server's tablet or phone, which never handles money.
enum AuthKind { none, admin, cashier, waiter }

enum GuestLocationStatus { off, checking, allowed, tooFar, denied, unavailable }

class CafeStore extends ChangeNotifier {
  CafeStore(this.db);

  final AppDatabase db;
  CafeMoney get currency => CafeMoney(locale);

  late Map<String, dynamic> cafe;
  String locale = defaultLocale;
  AdminAccount? admin;
  List<Cashier> cashiers = [];
  List<CafeTable> tables = [];
  List<MenuCategory> categories = [];
  List<Kitchen> kitchens = [];
  List<MenuItem> menuItems = [];
  List<CafeOrder> orders = [];

  /// The quick takeout ticket being built; kept here so leaving the screen does not lose it.
  final takeoutTicket = <OrderLine>[];

  /// The Presto ticket being built, kept apart from takeout so its prices never mix.
  final prestoTicket = <OrderLine>[];

  /// The voided sale the takeout ticket is re-ringing under its order number, if any.
  Payment? takeoutReissue;
  Map<String, CartState> carts = {};
  List<Payment> payments = [];
  List<PaymentType> paymentTypes = [];
  List<ExpenseCategory> expenseCategories = [];
  List<CashShift> shifts = [];
  List<ShiftExpense> expenses = [];
  List<StaffCall> calls = [];

  AuthKind authKind = AuthKind.none;

  /// Waiter phones on the Wi-Fi; set only on a desktop till (see lib/lan/store_hub_host.dart).
  WaiterHub? waiterHub;
  Cashier? currentCashier;
  CashShift? currentShift;

  String selectedCashierId = '';
  String pinBuffer = '';
  String? loginError;
  String? adminError;

  String otpEmail = '';
  DateTime? otpSentAt;
  bool otpVerified = false;
  int otpSecondsLeft = 0;
  Timer? _liveSync;
  DateTime _lastSyncAt = DateTime.fromMillisecondsSinceEpoch(0);

  /// How often to reload while realtime is connected; it pushes every change, so this only
  /// catches a ping that got lost. Without a connection the app reloads every [_pollOffline].
  static const _pollWhileLive = Duration(minutes: 10);
  static const _pollOffline = Duration(seconds: 90);

  /// Fingerprint of local state, computed lazily so mutations stay cheap.
  String? _syncStampCache;
  String get _syncStamp => _syncStampCache ??= _stamp();
  GuestLocationStatus guestLocation = GuestLocationStatus.off;
  DateTime? _guestNearUntil;
  double? _guestLat;
  double? _guestLng;
  double? _guestAccuracyM;
  bool _guestLocationStarted = false;
  bool _guestLocationBusy = false;
  bool _takeoutBusy = false;

  /// Local outbox and uploader (desktop only; null on the web or if the file can't open).
  OfflineSync? offline;
  final List<OutboxItem> _localItems = [];
  Timer? _cashierPulse;
  Timer? _movePulse;
  bool _checkingMove = false;
  bool _retryingMove = false;
  bool _moveDisposed = false;
  int _lastFailedCount = 0;

  /// Features this install shows, from the installer's features.json (all on when there is none).
  FeatureSet features = FeatureSet.all;

  bool allows(AppFeature feature) => features.allows(feature);

  /// The saved language, or Arabic when the install has no language switch: the cashier and
  /// admin then have no way to change it, so it must not stay on English.
  String _startLocale(String saved) => allows(AppFeature.languages) ? saved : defaultLocale;

  /// The admin's summary report of the Tripoli days [from] to [to]; see [AppDatabase.salesReport].
  Future<({SalesReport? report, String? error})> salesReport(DateTime from, DateTime to) => db.salesReport(from, to);

  /// Whether [item] offers choices on this till: it has some and the install has the feature on.
  bool hasChoices(MenuItem item) => item.options.isNotEmpty && allows(AppFeature.dishChoices);

  /// The server could not be reached at startup (or since); the till can run from its saved copy.
  bool serverUnreachable = false;

  /// A saved copy of the menu exists, so offline mode can start.
  bool canStartOffline = false;

  /// Running without internet and without a signed-in cashier (started offline).
  bool offlineSession = false;

  /// The connection came back during an offline session; the offline work needs a cashier.
  bool reconnectPending = false;
  Timer? _reconnectProbe;
  Timer? _linkProbe;
  bool _probing = false;
  String? _savedSnapshot;

  /// False while no cashier device is online; guests can then only browse the menu.
  bool guestOrderingOpen = true;

  /// Self-update of the Windows app (cafe_store_update.dart).
  UpdatePlatform updatePlatform = UpdatePlatform.create();
  String appVersion = '';
  String? minAppVersion;
  ReleaseInfo? updateRelease;
  String? updateFile;
  bool updateBusy = false;
  UpdateBlock? updateBlock;
  UpdateNotice? updateNotice;
  String? updateBackupPath;
  ({UploadSummary local, UploadSummary server})? lastUploadCheck;
  Timer? _updateTimer;

  bool get canPlaceOrder =>
      guestOrderingOpen &&
      (guestLocation == GuestLocationStatus.off ||
          guestLocation == GuestLocationStatus.allowed);

  /// Offline mode: this install keeps everything in a local database and never needs a server.
  bool get isLocalMode => db.isLocal;

  /// Offline mode: the setup's ticket for resetting a forgotten admin password, until it is used.
  AdminResetTicket? adminResetTicket;
  AdminResetFile _adminResetFile = const AdminResetFile();

  /// The seller re-ran the setup with "Reset the offline admin password": admin sign-in asks for
  /// a new password instead of the old one.
  bool get adminResetReady => adminResetTicket != null;

  /// The offline admin's email, shown on the reset form so the cafe knows which account it is.
  String get adminResetEmail => db.isLocal ? db.localAdminEmail ?? '' : '';

  /// Starts the app. [localStore] forces offline mode on that database (tests); otherwise the
  /// installer's features.json decides. [resetFile] stands in for the setup's reset ticket (tests).
  Future<void> load({LocalStateStore? localStore, AdminResetFile? resetFile}) async {
    features = FeatureSet.fromJson(await readFeatureFile());
    if (localStore != null) {
      await db.initLocal(localStore);
      await _checkAdminReset(resetFile ?? const AdminResetFile());
    } else if (features.mode == InstallMode.offline && !kIsWeb) {
      await db.initLocal(await openLocalStateStore());
      await _checkAdminReset(resetFile ?? const AdminResetFile());
    } else {
      await db.init(
        slot: features.slot,
        serverId: features.server?.id ?? 1,
        serverUrl: features.server?.url,
        serverKey: features.server?.key,
      );
      await _initOffline();
      _applyMovePause();
      if (!db.cafeMoveBlocked) await _checkConnectionAtStart();
      // Don't open on an empty app: give the first data load up to 15 seconds.
      if (!serverUnreachable) await db.waitForFirstLoad(const Duration(seconds: 15));
    }
    cafe = db.cafe;
    locale = _startLocale(db.locale);
    admin = db.admin;
    cashiers = db.cashiers;
    tables = db.tables;
    categories = db.categories;
    kitchens = db.kitchens;
    menuItems = db.menuItems;
    orders = db.orders;
    carts = db.carts;
    payments = db.payments;
    paymentTypes = db.paymentTypes;
    expenseCategories = db.expenseCategories;
    shifts = db.shifts;
    expenses = db.expenses;
    calls = db.calls;
    _mergeLocalItems();
    _syncStampCache = null;
    if (db.adminFromOtherCafe || (!features.deviceRole.allowsOwner && db.client?.auth.currentSession != null)) {
      // A saved session from another cafe must not reopen this device's cafe.
      await _dropForeignAdmin();
    } else if (db.rememberAdmin && admin != null) {
      authKind = AuthKind.admin;
    }
    await _initUpdates();
    if (!db.isLocal) {
      await checkCafeMove();
      _movePulse?.cancel();
      _movePulse = Timer.periodic(const Duration(seconds: 15), (_) => unawaited(checkCafeMove()));
    }
    notifyListeners();
    startLiveSync();
  }

  /// Raised by one for every batch of new guest orders a signed-in cashier should notice; the
  /// cashier screens show a toast for it. [lastNewOrders] is that batch.
  int newOrderAlerts = 0;
  List<CafeOrder> lastNewOrders = const [];
  final NewOrderWatch _newOrderWatch = NewOrderWatch();
  final NewRequestWatch _newRequestWatch = NewRequestWatch();
  AppLifecycleListener? _lifecycle;

  void startLiveSync() {
    _liveSync?.cancel();
    // What is on screen now is known; only orders arriving after this ring.
    _newOrderWatch
      ..reset()
      ..newOrders(orders);
    _newRequestWatch.reset();
    _learnRequests();
    // A tab or window coming back may have missed pings while it slept: catch up at once.
    _lifecycle ??= AppLifecycleListener(
      onResume: () {
        if (db.onLiveChange != null) unawaited(syncFromDisk());
      },
    );
    db.onLiveChange = (salesOnly) {
      unawaited(syncFromDisk(salesOnly: salesOnly));
    };
    db.startRealtime();
    // Realtime pushes changes; this poll is only a safety net if a ping is lost or the channel drops.
    _liveSync = Timer.periodic(_pollOffline, (_) {
      final quiet = DateTime.now().difference(_lastSyncAt);
      if (db.liveConnected && quiet < _pollWhileLive) return;
      unawaited(syncFromDisk());
    });
  }

  void stopLiveSync() {
    _liveSync?.cancel();
    _liveSync = null;
    db.onLiveChange = null;
    db.stopRealtime();
  }

  @override
  void notifyListeners() {
    _syncStampCache = null;
    super.notifyListeners();
  }

  @override
  void dispose() {
    _moveDisposed = true;
    _lifecycle?.dispose();
    stopLiveSync();
    _cashierPulse?.cancel();
    _movePulse?.cancel();
    _reconnectProbe?.cancel();
    _linkProbe?.cancel();
    _updateTimer?.cancel();
    super.dispose();
  }

  String _cafeStamp(Map<String, dynamic> cafe, String locale) =>
      '$locale|${cafe['name']}|${cafe['logoUrl']}|${cafe['headerColor']}|${cafe['sidebarColor']}|${cafe['backgroundColor']}|${cafe['buttonColor']}'
      '|${cafe['posCardColor']}|${jsonEncode(cafe['qrTheme'])}|${jsonEncode(cafe['receiptSettings'])}';

  String _stamp() => _fingerprint(
    cafe: cafe,
    locale: locale,
    orders: orders,
    tables: tables,
    carts: carts,
    menu: menuItems,
    categories: categories,
    kitchens: kitchens,
    calls: calls,
    payments: payments,
    paymentTypes: paymentTypes,
    expenseCategories: expenseCategories,
    shifts: shifts,
    expenses: expenses,
  );

  int _pendingWrites = 0;
  final Set<String> _sendingTables = {};
  final Set<String> _confirmingOrders = {};

  /// A live update arrived while a local save was running.
  bool _syncDeferred = false;

  /// Ends one local save; runs the live update that arrived during it.
  void _writeFinished() {
    if (_pendingWrites > 0) _pendingWrites -= 1;
    if (_pendingWrites == 0 && _syncDeferred) {
      _syncDeferred = false;
      unawaited(syncFromDisk());
    }
  }

  /// Reloads what live screens show. [salesOnly] skips the menu and settings (a sales ping).
  Future<void> syncFromDisk({bool salesOnly = false}) async {
    if (_pendingWrites > 0) {
      // Loading now would bring back the pre-save copy; sync once it lands.
      _syncDeferred = true;
      return;
    }
    _lastSyncAt = DateTime.now();
    await db.refreshFromDisk(liveOnly: true, salesOnly: salesOnly);
    final next = _stampFromDb();
    if (next != _syncStamp) {
      _hydrateOperational();
      _syncStampCache = next;
      if (!_alertNewOrders()) _alertNewRequests();
      notifyListeners();
    }
    await ensureShiftNumbers();
  }

  /// Rings for orders not seen before; [exceptTableId]'s order is the cashier's own and stays quiet.
  /// Returns whether it rang, so a bill or call in the same batch does not ring over it.
  bool _alertNewOrders({String? exceptTableId}) {
    final fresh = _newOrderWatch.newOrders(orders).where((order) => order.tableId != exceptTableId).toList();
    if (fresh.isEmpty || authKind != AuthKind.cashier) return false;
    lastNewOrders = fresh;
    newOrderAlerts++;
    playAlertSound(AlertKind.order);
    return true;
  }

  Iterable<({String kind, String tableId})> get _openRequests => [
    for (final call in openCalls) (kind: call.kind, tableId: call.tableId),
    for (final table in billTables) (kind: 'bill', tableId: table.id),
  ];

  /// Rings for a guest's new bill request or staff call; a bill outranks a call.
  void _alertNewRequests() {
    final fresh = _newRequestWatch.newKinds(_openRequests);
    if (fresh.isEmpty || authKind != AuthKind.cashier) return;
    playAlertSound(fresh.contains('bill') ? AlertKind.bill : AlertKind.call);
  }

  /// Learns the requests on screen without ringing: the cashier's own bill or call stays quiet.
  void _learnRequests() => _newRequestWatch.newKinds(_openRequests);

  bool _assigningNumbers = false;

  Future<void> ensureShiftNumbers() async {
    if (_assigningNumbers || authKind != AuthKind.cashier) return;
    final ids = orders
        .where(
          (order) =>
              order.status != OrderStatus.paid &&
              order.shiftOrderNumber == null,
        )
        .map((order) => order.id)
        .toList();
    if (ids.isEmpty) return;
    _assigningNumbers = true;
    try {
      final error = await db.assignShiftOrderNumbers(ids);
      if (_sessionExpired(error)) return;
      await db.refreshFromDisk(liveOnly: true);
      _hydrateOperational();
      _syncStampCache = null;
      notifyListeners();
    } finally {
      _assigningNumbers = false;
    }
  }

  String _stampFromDb() => _fingerprint(
    cafe: db.cafe,
    locale: db.locale,
    orders: db.orders,
    tables: db.tables,
    carts: db.carts,
    menu: db.menuItems,
    categories: db.categories,
    kitchens: db.kitchens,
    calls: db.calls,
    payments: db.payments,
    paymentTypes: db.paymentTypes,
    expenseCategories: db.expenseCategories,
    shifts: db.shifts,
    expenses: db.expenses,
  );

  String _fingerprint({
    required Map<String, dynamic> cafe,
    required String locale,
    required List<CafeOrder> orders,
    required List<CafeTable> tables,
    required Map<String, CartState> carts,
    required List<MenuItem> menu,
    required List<MenuCategory> categories,
    required List<Kitchen> kitchens,
    required List<StaffCall> calls,
    required List<Payment> payments,
    required List<PaymentType> paymentTypes,
    required List<ExpenseCategory> expenseCategories,
    required List<CashShift> shifts,
    required List<ShiftExpense> expenses,
  }) {
    final buffer = StringBuffer(_cafeStamp(cafe, locale));
    for (final item in menu) {
      buffer.write(item.syncKey);
    }
    for (final category in categories) {
      buffer
        ..write(category.id)
        ..write(category.visible)
        ..write(category.sortOrder)
        ..write(category.nameEn)
        ..write(category.nameAr)
        ..write(category.kitchenId);
    }
    for (final kitchen in kitchens) {
      buffer
        ..write(kitchen.id)
        ..write(kitchen.name)
        ..write(kitchen.sortOrder);
    }
    for (final table in tables) {
      buffer
        ..write(table.id)
        ..write(table.status.name)
        ..write(table.guests)
        ..write(table.number)
        ..write(table.archived);
    }
    for (final order in orders) {
      buffer
        ..write(order.id)
        ..write(order.status.name)
        ..write(order.tableId)
        ..write(order.awaitingCustomerConfirmation)
        ..write(order.refusalNotice)
        ..write(order.paymentTypeId)
        ..write(order.serviceType);
      for (final line in order.lines) {
        buffer
          ..write(line.menuItemId)
          ..write(line.qty)
          ..write(line.unitPrice)
          ..write(line.listUnitPrice)
          ..write(line.round)
          ..write(choiceKey(line.choices));
      }
    }
    for (final cart in carts.values) {
      buffer.write(cart.tableId);
      for (final line in cart.lines) {
        buffer
          ..write(line.menuItemId)
          ..write(line.qty)
          ..write(line.unitPrice)
          ..write(line.listUnitPrice)
          ..write(choiceKey(line.choices));
      }
    }
    for (final call in calls) {
      buffer
        ..write(call.id)
        ..write(call.resolved)
        ..write(call.kind);
    }
    for (final payment in payments) {
      buffer
        ..write(payment.id)
        ..write(payment.totalDue)
        ..write(payment.paymentTypeId)
        ..write(payment.paymentTypeNameEn)
        ..write(payment.isVoided)
        ..write(payment.changes.length)
        ..write(payment.refunds.length);
    }
    for (final type in paymentTypes) {
      buffer
        ..write(type.id)
        ..write(type.enabled)
        ..write(type.archived)
        ..write(type.nameEn)
        ..write(type.nameAr);
    }
    for (final category in expenseCategories) {
      buffer
        ..write(category.id)
        ..write(category.enabled)
        ..write(category.nameEn)
        ..write(category.nameAr);
    }
    for (final shift in shifts) {
      buffer
        ..write(shift.id)
        ..write(shift.isOpen)
        ..write(shift.cashSales)
        ..write(shift.closedAt);
    }
    for (final expense in expenses) {
      buffer
        ..write(expense.id)
        ..write(expense.shiftId)
        ..write(expense.amount)
        ..write(expense.description)
        ..write(expense.paidToCafe)
        ..write(expense.paidToCashierId)
        ..write(expense.staffId)
        ..write(expense.voided)
        ..write(expense.editedFrom)
        ..write(expense.displayNumber)
        ..write(expense.categoryId)
        ..write(expense.categoryNameEn)
        ..write(expense.categoryNameAr);
    }
    return buffer.toString();
  }

  void _hydrateOperational() {
    cafe = db.cafe;
    locale = _startLocale(db.locale);
    admin = db.admin;
    cashiers = db.cashiers;
    tables = db.tables;
    categories = db.categories;
    kitchens = db.kitchens;
    menuItems = db.menuItems;
    orders = db.orders;
    carts = db.carts;
    payments = db.payments;
    paymentTypes = db.paymentTypes;
    expenseCategories = db.expenseCategories;
    shifts = db.shifts;
    expenses = db.expenses;
    calls = db.calls;
    _mergeLocalItems();
    if (currentShift != null) {
      final match = shifts.where((shift) => shift.id == currentShift!.id);
      currentShift = match.isEmpty ? currentShift : match.first;
    }
  }

  /// Offline mode: shows what the developer tools just changed in the local database.
  void reloadLocalData() {
    if (!db.isLocal) return;
    _hydrateOperational();
    notifyListeners();
  }

  bool get hasAdmin => admin != null || db.anyAdmin;

  /// The cafe slot (1-8) this install is linked to, or null if unlinked.
  int? get deviceSlot => db.boundSlot;

  /// Links this install to cafe [slot] and reloads that cafe's data.
  Future<String?> linkDeviceToSlot(int slot) async {
    if (authKind != AuthKind.none) signOut();
    final error = await db.bindSlot(slot);
    if (error == null) _afterRelink();
    return error;
  }

  /// Links this browser to the cafe at `/c/slug`. Returns whether it worked.
  Future<bool> linkDeviceToSlug(String slug) async {
    if (authKind != AuthKind.none) signOut();
    final ok = await db.bindSlug(slug);
    if (ok) _afterRelink();
    return ok;
  }

  void _afterRelink() {
    _hydrateOperational();
    _syncStampCache = null;
    notifyListeners();
  }

  AppLocalizations get l10n => lookupAppLocalizations(Locale(locale));

  /// The name an offline admin account carries where an online one has its email.
  static const localAdminName = 'admin';

  /// Whether this install is linked to one of the cafe slots.
  bool get deviceLinked => db.isLocal || db.boundSlot != null;

  Future<String?> createAdmin({
    required String email,
    required String password,
    required String confirm,
    String setupCode = '',
  }) async {
    if (!features.deviceRole.allowsOwner) return l10n.authOwnerDeviceSetup;
    if (admin != null) return l10n.errAdminExists;
    if (!db.isLocal && db.boundSlot == null) return l10n.authDeviceNotLinked;
    if (db.isLocal) {
      // Offline the admin has only a PIN; the account keeps a fixed name in place of an email.
      if (password != confirm) return l10n.errPinsMismatch;
      if (!Secrets.validAdminPin(password)) return l10n.errWeakAdminPin('${Secrets.minAdminPin}');
      if (db.createLocalAdmin(email: localAdminName, password: password) != null) return l10n.errAdminExists;
      _hydrateOperational();
      _syncStampCache = null;
      admin = db.admin;
      authKind = AuthKind.admin;
      notifyListeners();
      return null;
    }
    final trimmed = email.trim().toLowerCase();
    if (!_validEmail(trimmed)) return l10n.errInvalidEmail;
    if (password != confirm) return l10n.errPasswordsMismatch;
    if (!Secrets.validPassword(password)) return l10n.errWeakPassword;
    if (db.client == null) {
      return l10n.errNotConfigured;
    }
    final AuthResponse response;
    try {
      response = await db.client!.auth.signUp(
        email: trimmed,
        password: password,
        data: {'slot': db.boundSlot, 'setup_code': setupCode.trim().toUpperCase()},
      );
    } on AuthException catch (error, stackTrace) {
      reportError('create admin', error, stackTrace);
      // Supabase hides the database's own message behind a generic one when
      // the slot/code check rejects the signup.
      if (error.message.contains('Database error')) return l10n.authSetupCodeInvalid;
      return error.message;
    } catch (error, stackTrace) {
      reportError('create admin', error, stackTrace);
      return l10n.errNetwork;
    }
    if (response.session == null) {
      await db.refreshFromDisk();
      _afterRelink();
      return l10n.authConfirmEmailFirst;
    }
    await db.refreshFromDisk();
    _hydrateOperational();
    _syncStampCache = null;
    admin = db.admin;
    authKind = AuthKind.admin;
    startLiveSync();
    notifyListeners();
    return null;
  }

  Future<String?> signInAdmin(
    String email,
    String password, {
    bool remember = false,
  }) async {
    if (!features.deviceRole.allowsOwner) return l10n.authOwnerDeviceSetup;
    // Offline there is one admin and only a PIN: the email is the saved one, whatever was typed.
    if (db.isLocal) return _signInLocalAdmin(db.localAdminEmail ?? '', password, remember: remember);
    if (db.client == null) {
      return l10n.errNotConfigured;
    }
    try {
      await db.client!.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
    } on AuthException catch (error, stackTrace) {
      reportError('admin sign in', error, stackTrace);
      adminError = error.statusCode == '400'
          ? l10n.errBadCredentials
          : error.message;
      notifyListeners();
      return adminError;
    } catch (error, stackTrace) {
      reportError('admin sign in', error, stackTrace);
      adminError = l10n.errNetwork;
      notifyListeners();
      return adminError;
    }
    await db.refreshFromDisk();
    if (db.adminFromOtherCafe || (!features.deviceRole.allowsOwner && db.client?.auth.currentSession != null)) {
      // Supabase accepted the password, but this admin belongs to another
      // cafe slot. Drop the session so this device's cafe stays locked.
      await _dropForeignAdmin();
      adminError = l10n.errNoAdminForCafe;
      notifyListeners();
      return adminError;
    }
    // Copy the signed-in data (sales, expenses, orders...) to the screens, not
    // just the admin's name; otherwise the dashboard keeps the empty pre-login
    // data until the next live update.
    _hydrateOperational();
    _syncStampCache = null;
    admin = db.admin;
    if (admin == null) {
      adminError = l10n.errNoAdmin;
      notifyListeners();
      return adminError;
    }
    authKind = AuthKind.admin;
    adminError = null;
    await checkCafeMove();
    await db.writeRememberAdmin(remember);
    startLiveSync();
    notifyListeners();
    return null;
  }

  /// Keeps a valid reset ticket for the sign-in screen. A broken, expired or used ticket, or one
  /// with no admin to reset yet, is removed.
  Future<void> _checkAdminReset(AdminResetFile file) async {
    _adminResetFile = file;
    adminResetTicket = null;
    final text = await file.read();
    if (text == null) return;
    final ticket = AdminResetTicket.check(text, now: DateTime.now(), used: db.usedLocalAdminResets);
    if (ticket != null && db.anyAdmin) {
      adminResetTicket = ticket;
      return;
    }
    if (ticket == null) reportError('admin reset', StateError('the reset ticket is broken, expired or used'));
    await file.delete();
  }

  /// Forgotten offline admin password: sets [password] using the setup's reset ticket, then
  /// signs the admin in. Sales, menu and settings are kept. Returns a translated error, or null.
  Future<String?> resetAdminPassword({required String password, required String confirm}) async {
    final ticket = adminResetTicket;
    final email = db.isLocal ? db.localAdminEmail : null;
    if (ticket == null || email == null) return l10n.authResetUnavailable;
    if (DateTime.now().difference(ticket.issuedAt) > adminResetLifetime) {
      adminResetTicket = null;
      await _adminResetFile.delete();
      notifyListeners();
      return l10n.authResetUnavailable;
    }
    if (password != confirm) return l10n.errPinsMismatch;
    if (!Secrets.validAdminPin(password)) return l10n.errWeakAdminPin('${Secrets.minAdminPin}');
    if (!db.resetLocalAdminPassword(nonce: ticket.nonce, next: password)) return l10n.authResetUnavailable;
    adminResetTicket = null;
    await _adminResetFile.delete();
    return _signInLocalAdmin(email, password, remember: false);
  }

  String? _signInLocalAdmin(String email, String password, {required bool remember}) {
    if (!db.signInLocalAdmin(email: email, password: password, remember: remember)) {
      final locked = db.localAdminLockedFor;
      adminError = locked == null ? l10n.errBadAdminPin : l10n.errAdminLocked('${locked.inMinutes + 1}');
      notifyListeners();
      return adminError;
    }
    _hydrateOperational();
    _syncStampCache = null;
    admin = db.admin;
    authKind = AuthKind.admin;
    adminError = null;
    notifyListeners();
    return null;
  }

  /// Sends the recovery code. Returns a translated error, or null when sent.
  Future<String?> requestPasswordReset(String email) async {
    final client = db.client;
    if (client == null) return l10n.errNotConfigured;
    otpEmail = email.trim().toLowerCase();
    otpVerified = false;
    try {
      await client.auth.resetPasswordForEmail(otpEmail);
    } on AuthException catch (error, stackTrace) {
      reportError('password reset email', error, stackTrace);
      return l10n.errResetEmailFailed;
    } catch (error, stackTrace) {
      reportError('password reset email', error, stackTrace);
      return l10n.errNetwork;
    }
    otpSentAt = DateTime.now();
    notifyListeners();
    return null;
  }

  Future<String?> verifyOtp(String code) async {
    if (db.client == null) return l10n.errBadCode;
    try {
      await db.client!.auth.verifyOTP(
        email: otpEmail,
        token: code,
        type: OtpType.recovery,
      );
    } on AuthException {
      return l10n.errBadCode;
    }
    otpVerified = true;
    notifyListeners();
    return null;
  }

  Future<String?> completePasswordReset({
    required String password,
    required String confirm,
  }) async {
    if (!otpVerified) return l10n.errVerifyCodeFirst;
    if (password != confirm) return l10n.errPasswordsMismatch;
    if (!Secrets.validPassword(password)) return l10n.errWeakPassword;
    final client = db.client;
    if (client == null) return l10n.errNotConfigured;
    try {
      await client.auth.updateUser(UserAttributes(password: password));
    } on AuthException catch (error, stackTrace) {
      reportError('complete password reset', error, stackTrace);
      return l10n.errPasswordNotChanged;
    } catch (error, stackTrace) {
      reportError('complete password reset', error, stackTrace);
      return l10n.errNetwork;
    }
    otpVerified = false;
    notifyListeners();
    return null;
  }

  /// Who may sign in on this till. Offline a server never does: their phone runs the waiter app,
  /// which the cashier allows once and which asks for nothing. Online a device server signs in
  /// as a waiter with their PIN.
  bool signsInHere(Cashier member) => member.active && member.canSignIn && !(db.isLocal && member.isWaiter);

  void selectCashier(String id) {
    selectedCashierId = id;
    loginError = null;
    notifyListeners();
  }

  void enterPinDigit(String digit) {
    if (pinBuffer.length >= 4) return;
    pinBuffer += digit;
    loginError = null;
    notifyListeners();
  }

  void clearPin() {
    pinBuffer = '';
    notifyListeners();
  }

  void deletePin() {
    if (pinBuffer.isEmpty) return;
    pinBuffer = pinBuffer.substring(0, pinBuffer.length - 1);
    notifyListeners();
  }

  Future<bool> signInCashier() async {
    if (!features.deviceRole.allowsCashier) return false;
    if (belowMinVersion) {
      loginError = l10n.updateRequiredTitle;
      notifyListeners();
      return false;
    }
    if (selectedCashierId.isEmpty) {
      loginError = l10n.errSelectCashier;
      notifyListeners();
      return false;
    }
    final member = cashiers.where((item) => item.id == selectedCashierId).firstOrNull;
    if (member != null && !signsInHere(member)) {
      loginError = l10n.errSelectCashier;
      notifyListeners();
      return false;
    }
    if (pinBuffer.length != 4) {
      loginError = l10n.errEnterPin;
      notifyListeners();
      return false;
    }
    final result = await db.loginCashier(selectedCashierId, pinBuffer);
    if (result['ok'] != true) {
      final name = member?.name ?? '';
      if (result['code'] == 'locked') {
        final seconds = (result['retry_after_seconds'] as num?)?.toInt() ?? 900;
        loginError = l10n.errPinLocked(name, (seconds / 60).ceil());
      } else {
        loginError = result['error'] as String? ?? l10n.errPinMismatch(name);
      }
      pinBuffer = '';
      notifyListeners();
      return false;
    }
    await syncFromDisk();
    currentCashier =
        cashiers.where((item) => item.id == selectedCashierId).firstOrNull ??
        cashiers.firstOrNull;
    authKind = result['kind'] == 'waiter' ? AuthKind.waiter : AuthKind.cashier;
    pinBuffer = '';
    loginError = null;
    await checkCafeMove();
    if (db.cafeMoveBlocked) {
      notifyListeners();
      return true;
    }
    if (authKind == AuthKind.waiter) {
      // No shift or receipt numbers: those belong to the till.
      startLiveSync();
      _startCashierPulse();
      notifyListeners();
      return true;
    }
    try {
      await _ensureShift();
    } catch (error, stackTrace) {
      reportError('cashier shift', error, stackTrace);
      loginError = '$error';
      notifyListeners();
      return false;
    }
    await ensureShiftNumbers();
    if (authKind != AuthKind.cashier) return false;
    startLiveSync();
    _startCashierPulse();
    notifyListeners();
    return true;
  }

  Future<void> _ensureShift() async {
    final cashier = currentCashier;
    if (cashier == null) return;
    if (db.client != null) {
      // The server finds or opens this cashier's shift, so a device never
      // writes shift totals of its own.
      final opened = await db.openShift();
      final shiftId = opened.shiftId;
      if (opened.error != null || shiftId == null) {
        throw StateError(opened.error ?? 'The shift was not opened.');
      }
      await db.refreshFromDisk(liveOnly: true);
      _hydrateOperational();
      currentShift = shifts.where((shift) => shift.id == shiftId).firstOrNull ??
          CashShift(id: shiftId, cashierId: cashier.id, openedAt: DateTime.now(), openingCash: 0);
      return;
    }
    final existing = shifts.where(
      (shift) => shift.isOpen && shift.cashierId == cashier.id,
    );
    if (existing.isNotEmpty) {
      currentShift = existing.first;
      return;
    }
    currentShift = CashShift(
      id: Secrets.id('shift'),
      cashierId: cashier.id,
      openedAt: DateTime.now(),
      openingCash: 0,
    );
    shifts.insert(0, currentShift!);
    await db.writeShifts(shifts);
  }

  Future<void> _dropForeignAdmin() async {
    try {
      await db.client?.auth.signOut();
    } catch (error, stackTrace) {
      reportError('sign out foreign admin', error, stackTrace);
    }
    await db.refreshFromDisk();
    _hydrateOperational();
    admin = null;
    authKind = AuthKind.none;
  }

  void signOut() {
    final token = db.cashierToken;
    if (token != null) unawaited(db.cashierLogout(token));
    authKind = AuthKind.none;
    currentCashier = null;
    currentShift = null;
    pinBuffer = '';
    takeoutTicket.clear();
    prestoTicket.clear();
    takeoutReissue = null;
    db.cashierToken = null;
    if (db.isLocal) {
      db.localCashierId = null;
      db.signOutLocalAdmin();
      admin = null;
    }
    // Leaving an offline session keeps its saved work; the next cashier is asked about it.
    offlineSession = false;
    _stopCashierPulse();
    stopLiveSync();
    final auth = db.client?.auth;
    if (auth != null) {
      unawaited(
        auth.signOut().catchError((Object error, StackTrace stackTrace) {
          reportError('sign out', error, stackTrace);
        }),
      );
    }
    notifyListeners();
  }

  bool _sessionExpired(String? error) {
    if (error != 'session expired, sign in again') return false;
    loginError = error;
    signOut();
    return true;
  }

  Future<void> addCashier({
    required String name,
    String pin = '',
    String role = StaffJob.cashier,
    bool usesDevice = false,
  }) async {
    final initials = name
        .trim()
        .split(RegExp(r'\s+'))
        .where((part) => part.isNotEmpty)
        .map((part) => part[0])
        .take(2)
        .join()
        .toUpperCase();
    final id = await db.createCashier(
      name: name.trim(),
      pin: pin,
      initials: initials.isEmpty ? 'C' : initials,
      role: role,
      usesDevice: usesDevice,
    );
    if (id == null) return;
    await syncFromDisk();
    cashiers = db.cashiers;
    notifyListeners();
  }

  /// Removes a cashier from the sign-in screen. The row stays (deactivated)
  /// because their past payments and shifts point at it.
  Future<String?> deleteCashier(String id) async {
    final error = await db.deactivateCashier(id);
    if (error != null) return error;
    cashiers.removeWhere((item) => item.id == id);
    notifyListeners();
    return null;
  }

  /// Changes the signed-in admin's password after checking the current one.
  Future<String?> changeAdminPassword({required String current, required String next}) async {
    if (db.isLocal) {
      if (!Secrets.validAdminPin(next)) return l10n.errWeakAdminPin('${Secrets.minAdminPin}');
      return db.changeLocalAdminPassword(current: current, next: next) ? null : l10n.catalogCurrentPasswordWrong;
    }
    final client = db.client;
    final email = client?.auth.currentUser?.email ?? admin?.email ?? '';
    if (client == null || email.isEmpty) return l10n.errNoAdmin;
    if (!Secrets.validPassword(next)) return l10n.errWeakPassword;
    try {
      await client.auth.signInWithPassword(email: email, password: current);
    } on AuthException catch (error, stackTrace) {
      reportError('change password check', error, stackTrace);
      return l10n.catalogCurrentPasswordWrong;
    } catch (error, stackTrace) {
      reportError('change password check', error, stackTrace);
      return l10n.errNetwork;
    }
    try {
      await client.auth.updateUser(UserAttributes(password: next));
    } on AuthException catch (error, stackTrace) {
      reportError('change password', error, stackTrace);
      return error.message;
    } catch (error, stackTrace) {
      reportError('change password', error, stackTrace);
      return l10n.errNetwork;
    }
    return null;
  }

  bool _validEmail(String value) =>
      RegExp(r'^[^@]+@[^@]+\.[^@]+$').hasMatch(value);
}
