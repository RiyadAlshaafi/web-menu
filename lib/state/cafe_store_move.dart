part of 'cafe_store.dart';

extension CafeStoreMove on CafeStore {
  bool get cafeMoveBlocked =>
      db.cafeMoveBlocked &&
      (db.cafeMoveState != 'preparing' ||
          authKind != AuthKind.none ||
          db.cafeMoveBlock != null);

  bool get checkingCafeMove => _checkingMove || _retryingMove;
  int get movePendingUploads => offline?.pendingCount ?? 0;
  int get moveFailedUploads => offline?.failedCount ?? 0;

  void _applyMovePause() {
    final sync = offline;
    if (sync == null) return;
    sync.acceptingWork = !db.cafeMoveBlocked;
    sync.uploadsPaused =
        db.cafeMoveBlock != null ||
        const ['frozen', 'moved', 'receiving'].contains(db.cafeMoveState);
  }

  /// This identifier survives app restarts and is independent of cashier sessions and servers.
  Future<String> _moveDeviceId() async {
    final prefs = await SharedPreferences.getInstance();
    const key = 'cafe_move_device_id_v1';
    final previous = prefs.getString(key);
    if (previous != null && RegExp(r'^[0-9a-fA-F-]{36}$').hasMatch(previous)) {
      return previous;
    }
    final id = Secrets.id();
    await prefs.setString(key, id);
    return id;
  }

  /// Readiness is reported from the actual queue, never from a presence timeout or a UI label.
  Future<void> checkCafeMove() async {
    if (_checkingMove || db.isLocal || _moveDisposed) return;
    final id =
        db.cafeRoute?.restaurantId ?? db.boundRestaurantId ?? db.restaurantId;
    if (id == null) return;
    _checkingMove = true;
    try {
      try {
        final current = db.cafeRoute;
        final fresh = await resolveCafeRoute(
          mainUrl: AppDatabase.mainSupabaseUrl,
          mainKey: AppDatabase.mainSupabaseKey,
          restaurantId: id,
          serverId: current?.serverId ?? features.server?.id ?? 1,
          slot: current?.slot ?? db.boundSlot,
        );
        if (fresh == null && (current?.generation ?? 0) > 0) {
          db.cafeMoveBlock = 'route_unavailable';
        }
        if (fresh != null) {
          if (fresh.generation < (current?.generation ?? 0)) {
            db.cafeMoveBlock = 'route_unavailable';
          } else if (fresh.url != AppDatabase.supabaseUrl ||
              fresh.generation > (current?.generation ?? 0) &&
                  fresh.state == 'active') {
            db.cafeMoveBlock = 'restart';
          } else if (fresh.blocked) {
            db.cafeMoveState = fresh.state;
            db.cafeMoveJobId = fresh.jobId;
          }
        }
      } on CafeRouteUnavailable {
        // Retain a known maintenance/frozen state through a connection failure.
      }
      _applyMovePause();
      final client = db.client;
      if (client == null ||
          (db.cashierToken == null && client.auth.currentUser == null)) {
        return;
      }
      final sync = offline;
      final queueUnknown = !kIsWeb && !isAndroidDevice && sync == null;
      final pending = sync == null ? 0 : (await sync.pendingItems()).length;
      final failed = sync == null ? 0 : (await sync.failedItems()).length;
      final localBusy =
          _pendingWrites > 0 ||
          _takeoutBusy ||
          takeoutTicket.isNotEmpty ||
          prestoTicket.isNotEmpty ||
          sync?.flushing == true;
      final status = await db.callRpc('cafe_move_status', {
        'p_restaurant_id': id,
        'p_device_id': await _moveDeviceId(),
        'p_pending': pending + (localBusy || queueUnknown ? 1 : 0),
        'p_failed': failed + (queueUnknown ? 1 : 0),
        'p_protocol': 1,
      });
      if (status is Map) db.acceptCafeMoveStatus(status);
      _applyMovePause();
    } on Object {
      // Old schemas and network failures must not invent a readiness acknowledgement.
    } finally {
      _checkingMove = false;
      if (!_moveDisposed) notifyListeners();
    }
  }

  Future<void> retryCafeMoveCheck() async {
    if (_retryingMove) return;
    _retryingMove = true;
    try {
      await checkCafeMove();
      if (db.cafeMoveState == 'preparing' && db.cafeMoveBlock == null) {
        await _uploadNow();
        await checkCafeMove();
      }
    } finally {
      _retryingMove = false;
      if (!_moveDisposed) notifyListeners();
    }
  }

  Future<void> clearUnsentCafeMoveTicket() async {
    if (db.cafeMoveState != 'preparing' || db.cafeMoveBlock != null) return;
    takeoutTicket.clear();
    prestoTicket.clear();
    if (!_moveDisposed) notifyListeners();
    await checkCafeMove();
  }
}
