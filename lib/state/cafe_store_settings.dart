part of 'cafe_store.dart';

/// The guest menu address used when a cafe has none of its own yet: the same one the web
/// build defaults to (tool/build_web.sh).
const defaultGuestMenuUrl = 'https://tawla.ly';

extension CafeStoreSettings on CafeStore {
  String get cafeName {
    final name = (cafe['name'] as String?)?.trim() ?? '';
    return name.isEmpty ? 'Tawla' : name;
  }

  String get logoUrl => (cafe['logoUrl'] as String?)?.trim() ?? '';

  /// The web address this cafe's guests open, saved with the cafe. Only the developer sets it
  /// (dev screen); empty until then.
  String get publicMenuUrl => (cafe['publicMenuUrl'] as String?)?.trim() ?? '';

  /// Address table QR codes point to: the cafe's own menu address first, then the
  /// PUBLIC_MENU_URL build setting, then the address the admin is using unless that is a local
  /// test address (a QR pointing at localhost works on no guest's phone), then
  /// [defaultGuestMenuUrl], so a new cafe's QR codes work before the developer sets one.
  /// Empty only when the saved address is not a web address, so no QR is made.
  String get guestMenuBase {
    var base = publicMenuUrl;
    if (base.isEmpty) base = const String.fromEnvironment('PUBLIC_MENU_URL').trim();
    if (base.isEmpty && kIsWeb) {
      final host = Uri.base.host;
      final local = host.isEmpty || host == 'localhost' || host == '127.0.0.1' || host == '::1';
      final origin = Uri.base.origin;
      if (!local && origin.startsWith('http')) base = origin;
    }
    if (base.isEmpty) base = defaultGuestMenuUrl;
    base = base.trim().replaceFirst(RegExp(r'/+$'), '');
    if (base.endsWith('/rest/v1')) base = base.substring(0, base.length - 7).replaceFirst(RegExp(r'/+$'), '');
    return base.startsWith('http') ? base : '';
  }

  /// The table's guest menu link, or empty when there is no address (see [guestMenuBase]).
  String guestLink(String slug) {
    final base = guestMenuBase;
    if (base.isEmpty) return '';
    // A plain path: the guest web app (guest-web/) serves /t/<slug>, and a hash never reaches it.
    return '$base/t/$slug';
  }

  /// The developer saved a new guest menu address for this cafe on the dev screen.
  void applyPublicMenuUrl(String url) {
    cafe = {...cafe, 'publicMenuUrl': url.trim()};
    db.rememberPublicMenuUrl(url.trim());
    notifyListeners();
  }

  Future<void> saveCompany({
    required String name,
    String? logoDataUrl,
    bool removeLogo = false,
  }) async {
    var logo = logoUrl;
    if (removeLogo) {
      logo = '';
    } else if (logoDataUrl != null && logoDataUrl.startsWith('data:')) {
      logo = await db.storeLogo(logoDataUrl);
    }
    cafe = {
      ...cafe,
      'name': name.trim(),
      'logoUrl': logo,
    };
    await db.writeCafe(cafe);
    notifyListeners();
  }

  Future<void> savePosAppearance(CafeSurfaces colors) async {
    await db.writePosAppearance(
      header: CafeColors.toHex(colors.header),
      sidebar: CafeColors.toHex(colors.sidebar),
      background: CafeColors.toHex(colors.background),
      button: CafeColors.toHex(colors.button),
      card: CafeColors.toHex(colors.card),
    );
    cafe = db.cafe;
    notifyListeners();
  }

  Future<void> saveQrAppearance(Map<String, String> colors) async {
    await db.writeQrAppearance(colors);
    cafe = db.cafe;
    notifyListeners();
  }

  /// The percent saved for the cafe, whether or not this install charges it.
  double get savedServiceChargeRate => (cafe['serviceChargeRate'] as num?)?.toDouble() ?? 0;

  /// What bills charge: nothing when the setup left "Service charge" off.
  double get serviceChargeRate => allows(AppFeature.serviceCharge) ? savedServiceChargeRate : 0;

  /// The service percent for labels: "10", "12.5".
  String get serviceChargePercentLabel {
    final percent = savedServiceChargeRate * 100;
    return percent == percent.roundToDouble() ? '${percent.round()}' : percent.toStringAsFixed(1);
  }

  /// Whether this till sells on Presto (the delivery app): the setup ticked it and the admin
  /// turned it on.
  bool get prestoEnabled => allows(AppFeature.presto) && cafe['prestoEnabled'] == true;

  /// The cut Presto takes, 0.15 for 15%, whether or not Presto is on.
  double get prestoRate => (cafe['prestoRate'] as num?)?.toDouble() ?? 0;

  /// The payment type Presto sales are paid with, once the first one was sold.
  String? get prestoPaymentTypeId => db.cafe['prestoPaymentTypeId'] as String?;

  /// Whether the database can hold Presto (its migration is applied, or the local database).
  bool get prestoReady => db.hasPresto;

  /// The Presto percent for labels: "15", "12.5".
  String get prestoPercentLabel {
    final percent = prestoRate * 100;
    return percent == percent.roundToDouble() ? '${percent.round()}' : percent.toStringAsFixed(1);
  }

  Future<String?> setPresto({required bool enabled, required double rate}) async {
    final error = await db.writePresto(enabled: enabled, rate: rate);
    if (error == null) cafe = db.cafe;
    notifyListeners();
    return error;
  }

  Future<void> setServiceChargeRate(double rate) async {
    cafe = {...cafe, 'serviceChargeRate': rate};
    notifyListeners();
    await db.writeCafe(cafe);
  }
  bool get autoPrintReceipt => cafe['autoPrintReceipt'] as bool? ?? true;

  Future<void> setAutoPrintReceipt(bool value) async {
    cafe = {...cafe, 'autoPrintReceipt': value};
    notifyListeners();
    await db.writeAutoPrintReceipt(value);
  }
  /// How the cafe's printouts look, the same on every till.
  ReceiptSettings get receiptSettings => ReceiptSettings.fromJson(cafe['receiptSettings']);

  Future<void> saveReceiptSettings(ReceiptSettings value) async {
    final json = value.toJson();
    cafe = {...cafe, 'receiptSettings': json};
    notifyListeners();
    await db.writeReceiptSettings(json);
  }

  /// How the takeout counter shows the menu: 'cards' (category cards with pictures) or 'classic'
  /// (every dish with a category bar on top).
  bool get takeoutCards => (cafe['takeoutLayout'] as String?) != 'classic';

  Future<void> setTakeoutCards(bool value) async {
    final layout = value ? 'cards' : 'classic';
    cafe = {...cafe, 'takeoutLayout': layout};
    notifyListeners();
    await db.writeTakeoutLayout(layout);
  }

  /// How the guest QR menu lays out dishes: false for the list (the default), true for the photo grid.
  bool get guestMenuGrid => (cafe['guestMenuLayout'] as String?) == 'grid';

  Future<void> setGuestMenuGrid(bool value) async {
    final layout = value ? 'grid' : 'list';
    cafe = {...cafe, 'guestMenuLayout': layout};
    notifyListeners();
    await db.writeGuestMenuLayout(layout);
  }

  /// Contact details shown at the bottom of the guest menu, keyed like the contact_info column.
  Map<String, String> get contactInfo {
    final raw = cafe['contactInfo'];
    return raw is Map ? {for (final MapEntry(:key, :value) in raw.entries) if (value is String) key as String: value} : const {};
  }

  /// Saves the contact details, dropping empty ones so the guest page shows only what is filled.
  Future<void> saveContactInfo(Map<String, String> info) async {
    final cleaned = {
      for (final MapEntry(:key, :value) in info.entries)
        if (value.trim().isNotEmpty) key: value.trim(),
    };
    await db.writeContactInfo(cleaned);
    cafe = db.cafe;
    notifyListeners();
  }

  /// Guests can only order while a cashier device is online (off until the admin turns it on).
  bool get requireCashierOnline => cafe['requireCashierOnline'] as bool? ?? false;

  Future<void> setRequireCashierOnline(bool value) async {
    cafe = {...cafe, 'requireCashierOnline': value};
    notifyListeners();
    await db.writeRequireCashierOnline(value);
  }

  double get taxRate => (cafe['taxRate'] as num?)?.toDouble() ?? 0;
  Future<void> setLocale(String value) async {
    locale = value;
    await db.writeLocale(value);
    notifyListeners();
  }
}
