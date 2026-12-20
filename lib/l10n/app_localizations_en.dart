// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get cafeMoveTitle => 'This café is moving servers';

  @override
  String get cafeMovePreparingBody =>
      'Keep this till open and connected. Saved receipts are finishing their upload. New sales are paused.';

  @override
  String get cafeMoveFrozenBody =>
      'The café is paused while its records and images move. Keep this till connected and wait for the vendor to finish.';

  @override
  String get cafeMoveRestartTitle => 'Restart Tawla to reconnect';

  @override
  String get cafeMoveRestartBody =>
      'The café\'s server location changed. Close and reopen Tawla, then sign in again. Saved work stays on this device.';

  @override
  String get cafeMoveReviewTitle => 'This till needs review';

  @override
  String get cafeMoveReviewBody =>
      'The café\'s server location or saved uploads need checking. Keep this till closed for sales and contact the vendor. No saved receipts have been deleted.';

  @override
  String get cafeMoveCheckAgain => 'Check again';

  @override
  String get cafeMoveClearDraft => 'Clear unsent ticket';

  @override
  String get cafeMoveClearDraftBody =>
      'Remove the open ticket that has not been saved or paid so this till can be ready for the move? Saved receipts are kept.';

  @override
  String cafeMoveUploads(int pending, int failed) {
    return 'Waiting uploads: $pending · Uploads needing review: $failed';
  }

  @override
  String get noTables => 'No tables have been created yet.';

  @override
  String get noOrders => 'No active orders.';

  @override
  String get noCashiers => 'No cashiers have been created yet.';

  @override
  String get noTransactions => 'No transactions yet.';

  @override
  String get insufficientCash => 'Insufficient cash.';

  @override
  String get createCategoryFirst => 'Create a category first.';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonDelete => 'Delete';

  @override
  String get navMenuCatalogLabel => 'Menu Catalog &\nLayout';

  @override
  String get navMenuCatalog => 'Menu Catalog & Layout';

  @override
  String get navDiscounts => 'Discounts';

  @override
  String get navTablesQr => 'Tables & QR Hub';

  @override
  String get navSettings => 'Settings';

  @override
  String get navSalesLog => 'Sales Log';

  @override
  String get navDishAvailability => 'Dish availability';

  @override
  String get dishSearchHint => 'Search dishes';

  @override
  String get dishFilterAll => 'All';

  @override
  String get dishFilterActive => 'Active';

  @override
  String get dishFilterInactive => 'Inactive';

  @override
  String get dishAllCategories => 'All categories';

  @override
  String get dishInactive => 'Inactive';

  @override
  String get dishActivateAll => 'Activate all';

  @override
  String get dishDeactivateAll => 'Deactivate all';

  @override
  String get dishBulkTitle => 'Update this category?';

  @override
  String dishBulkMessage(String category) {
    return 'This changes every dish in $category.';
  }

  @override
  String get salesSearchHint => 'Search table, cashier, or transaction';

  @override
  String get salesDateFrom => 'From';

  @override
  String get salesDateTo => 'To';

  @override
  String get datePickerClearDate => 'Clear date';

  @override
  String get datePickerBackToCalendar => 'Back to calendar';

  @override
  String get datePickerSelectMonth => 'Select month';

  @override
  String get salesAllCashiers => 'All cashiers';

  @override
  String get salesAllTables => 'All tables';

  @override
  String get salesAllMethods => 'All methods';

  @override
  String get salesExportCsv => 'Export CSV';

  @override
  String get salesExportPdf => 'Export PDF';

  @override
  String get salesReceiptNo => 'Receipt No.';

  @override
  String get salesOrderNo => 'Order #';

  @override
  String salesReceiptLine(String number) {
    return 'Receipt No. $number';
  }

  @override
  String get salesColWhen => 'Date & time';

  @override
  String get salesColTable => 'Table';

  @override
  String get salesColCashier => 'Cashier';

  @override
  String get salesColItems => 'Items';

  @override
  String get salesColSubtotal => 'Subtotal';

  @override
  String get salesColDiscount => 'Discount';

  @override
  String get salesColTotal => 'Total';

  @override
  String get salesColMethod => 'Method';

  @override
  String get salesColStatus => 'Status';

  @override
  String get salesPaid => 'Paid';

  @override
  String get salesEmpty => 'No sales match these filters.';

  @override
  String salesPage(int page, int pages) {
    return 'Page $page of $pages';
  }

  @override
  String get navQuickTakeout => 'Quick Takeout';

  @override
  String get quickTakeoutSearch => 'Search a dish';

  @override
  String get quickTakeoutAll => 'All';

  @override
  String get quickTakeoutEmpty => 'Tap a dish to start the ticket.';

  @override
  String get quickTakeoutPay => 'Take payment';

  @override
  String quickTakeoutPayAmount(String amount) {
    return 'Take payment · $amount';
  }

  @override
  String get quickTakeoutBusy => 'That receipt is already being saved.';

  @override
  String get quickTakeoutPaid => 'Takeout paid.';

  @override
  String get navLiveAlerts => 'Live Alerts & Queue';

  @override
  String get navFloorOverview => 'Floor Overview';

  @override
  String get navShiftSales => 'Shift Sales & Logs';

  @override
  String get errAdminExists => 'Admin already exists.';

  @override
  String get errInvalidEmail => 'Enter a valid email.';

  @override
  String get errPasswordsMismatch => 'Passwords must match exactly.';

  @override
  String get errWeakPassword =>
      'Password must include 8+ characters, a capital letter, a number, and a special symbol.';

  @override
  String get errNoAdmin => 'No admin account exists yet.';

  @override
  String get errNoAdminForCafe => 'No admin found for this cafe.';

  @override
  String get errBadCredentials => 'Invalid email or password.';

  @override
  String get errBadCode => 'Invalid or expired code.';

  @override
  String get errVerifyCodeFirst => 'Verify the safe code first.';

  @override
  String get errSelectCashier => 'Select a cashier profile.';

  @override
  String get errEnterPin => 'Enter the 4-digit PIN.';

  @override
  String errPinMismatch(String name) {
    return 'PIN does not match $name.';
  }

  @override
  String errPinLocked(String name, int minutes) {
    return 'Too many wrong PINs for $name. Try again in $minutes min.';
  }

  @override
  String get errCashierSignInFirst => 'Sign in as a cashier first.';

  @override
  String get errNoOpenBill => 'This table has no open bill.';

  @override
  String get errNoOpenShift => 'No open shift.';

  @override
  String get errUnpaidOrdersOpen =>
      'Some tables still have unpaid orders. Settle them before closing the shift.';

  @override
  String get authGuestCashier => 'Guest Cashier';

  @override
  String get authPosTerminalSubtitle => 'Point of Sale\nTerminal';

  @override
  String get authSwitchToAdminSignIn => 'Switch to Admin Sign In';

  @override
  String get authCashierSignInTitle => 'Cashier Sign In';

  @override
  String get authOwnerDeviceSetup =>
      'Use an owner-enabled device to set up or sign in to the owner account.';

  @override
  String get authCashierSignInSubtitle =>
      'Select cashier profile and enter 4-digit PIN';

  @override
  String get authAuthenticatingAs => 'Authenticating as ';

  @override
  String get authSignIn => 'Sign In';

  @override
  String authPosFooter(String cafe) {
    return '$cafe  •  Tawla POS';
  }

  @override
  String get authPinClear => 'Clear';

  @override
  String get authStaffPos => 'Staff POS  →';

  @override
  String get authCreateAdminAccess => 'Create Admin Access';

  @override
  String get authAdminSignIn => 'Admin Sign In';

  @override
  String get authManagerEmail => 'Manager Email';

  @override
  String get authPassword => 'Password';

  @override
  String get authForgotPasswordLink => 'Forgot password?';

  @override
  String get authCreateStrongPassword => 'Create a strong password';

  @override
  String get authConfirmPassword => 'Confirm Password';

  @override
  String get authRepeatPassword => 'Repeat password';

  @override
  String get authKeepSignedIn => 'Keep me signed in';

  @override
  String get authCreateAccessCta => 'Create Access  →';

  @override
  String get authSignInCta => 'Sign In  →';

  @override
  String get authHaveAccountSignIn => 'Already have an account? Sign in';

  @override
  String get authResetTitle => 'Set a New Admin Password';

  @override
  String authResetBody(String email) {
    return 'The setup unlocked a one-time password reset for $email. Sales, menu and settings stay as they are.';
  }

  @override
  String get authResetNewPassword => 'New Password';

  @override
  String get authResetCta => 'Save New Password  →';

  @override
  String get authResetUnavailable =>
      'This password reset has expired or was already used. Run the setup again to get a new one.';

  @override
  String get authResetReady => 'The admin password can be reset now.';

  @override
  String get authResetOpen => 'Set new password';

  @override
  String get authForgotPasswordTitle => 'Forgot Password';

  @override
  String get authForgotPasswordSubtitle =>
      'Enter the safe code to change your password';

  @override
  String get authSafeCodeSent =>
      'A security safe code was sent to the registered manager device / email.';

  @override
  String get authDidntReceive => 'Didn\'t receive it?  ';

  @override
  String authResendCodeIn(String time) {
    return 'Resend safe code ($time)';
  }

  @override
  String get authResendCode => 'Resend safe code';

  @override
  String get authVerifyCodeCta => 'Verify Code & Continue  →';

  @override
  String get authBackToSignIn => '←  Back to Sign In';

  @override
  String get authForgotFooter =>
      'Station #POS-01   •   256-Bit Cryptographic Vault';

  @override
  String get authHospitalityCoreAdmin => 'HOSPITALITY CORE • ADMIN';

  @override
  String get authSetNewPasswordTitle => 'Set New Password';

  @override
  String get authSetNewPasswordSubtitle =>
      'Enter your new password to regain access to your admin account and management console.';

  @override
  String get authNewPassword => 'New Password';

  @override
  String get authConfirmNewPassword => 'Confirm New Password';

  @override
  String get authPasswordsMustMatch => 'Passwords must match exactly';

  @override
  String get authPasswordRequirements => 'PASSWORD REQUIREMENTS';

  @override
  String get authReqMinLength => '8+ characters';

  @override
  String get authReqNumber => 'At least 1 number';

  @override
  String get authReqCapital => 'Capital letter';

  @override
  String get authReqSymbol => 'Special symbol';

  @override
  String get authUpdatePasswordCta => 'Update Password & Continue  →';

  @override
  String get authReturnToStaffSignIn => '←  Return to Staff Sign In';

  @override
  String authChangePasswordFooter(String cafe, String version) {
    return '$cafe  •  Tawla $version';
  }

  @override
  String get adminConsoleLabel => 'ADMIN CONSOLE';

  @override
  String get adminDefaultName => 'Admin';

  @override
  String get adminGeneralManager => 'General Manager';

  @override
  String get adminCustomerView => 'Customer View';

  @override
  String get adminSearchTableHint => 'Search table or zone...';

  @override
  String get adminAddTableButton => '+ Add Table';

  @override
  String get adminRegenerateQr => 'Regenerate QR';

  @override
  String get adminRegenerateAllQr => 'Regenerate all QR codes';

  @override
  String adminTableNumber(String number) {
    return 'Table $number';
  }

  @override
  String get adminTableAvailable => 'Available';

  @override
  String get adminTableOccupied => 'Occupied';

  @override
  String get adminScanToOrderPay => 'Scan to Order & Pay';

  @override
  String get adminNoAppInstall => 'No app install required';

  @override
  String get adminPrintStandCard => 'Print Stand Card (PDF)';

  @override
  String get adminAddTableTitle => 'Add Table';

  @override
  String get adminTableNumberLabel => 'Table number / name';

  @override
  String get adminCreate => 'Create';

  @override
  String get adminDeleteTableTitle => 'Delete Table?';

  @override
  String get adminDeleteTableMessage =>
      'Do you want to delete this table? It will be removed from the floor plan, QR codes and ordering. Its past receipts and sales history are kept.';

  @override
  String get adminDeleteTableConfirm => 'Delete Table';

  @override
  String get layoutTitle => 'Menu Layout & Display Editor';

  @override
  String get layoutSavedSnack => 'Menu layout saved.';

  @override
  String get layoutSaveMenu => 'Save Menu Layout';

  @override
  String get layoutSequencingHeading => 'CATEGORY SEQUENCING & DISHES TREE';

  @override
  String get layoutReorderHint => 'Use arrows to reorder';

  @override
  String get layoutCategoryNameHint =>
      'Enter Category Name (e.g. Drinks, Desserts)';

  @override
  String get layoutCreateCategory => 'Create Category';

  @override
  String get layoutSpotlight => 'SPOTLIGHT';

  @override
  String get layoutOneDish => '1 Dish';

  @override
  String layoutDishCount(String count) {
    return '$count Dishes';
  }

  @override
  String get layoutCurrentlyInspecting => 'Currently Inspecting';

  @override
  String get layoutAddDish => 'Add Dish';

  @override
  String layoutDishesInCategory(String category, String count) {
    return 'DISHES IN $category ($count ACTIVE)';
  }

  @override
  String get layoutDeleteCategoryTitle => 'Delete Category?';

  @override
  String get layoutDeleteCategoryMessage =>
      'Do you want to delete this category? This action cannot be undone and will permanently remove it and its associated items from the menu system.';

  @override
  String get layoutDeleteCategoryConfirm => 'Delete Category';

  @override
  String get layoutHeroCard => 'HERO CARD';

  @override
  String get layoutActive => 'Active';

  @override
  String get layoutHero => 'Hero';

  @override
  String get layoutList => 'List';

  @override
  String get layoutDeleteDishTitle => 'Delete dish?';

  @override
  String layoutDeleteDishMessage(String name) {
    return 'Remove $name from the digital menu?';
  }

  @override
  String get layoutAddNewDish => 'Add New Dish';

  @override
  String get layoutAddDishSubtitle =>
      'Enter dish details to add to digital menu catalog.';

  @override
  String get layoutDishNameAr => 'ARABIC NAME *';

  @override
  String get layoutDishNameArHint => 'اسم الطبق بالعربية';

  @override
  String get layoutDishNameEn => 'ENGLISH NAME *';

  @override
  String get layoutDishNameEnHint => 'e.g., Truffle tagliolini';

  @override
  String get layoutPriceLabel => 'PRICE (LYD) *';

  @override
  String get layoutDishPictureLabel => 'DISH PICTURE';

  @override
  String get layoutAddCategoryPhoto => 'Add category photo';

  @override
  String get layoutChangeCategoryPhoto => 'Change category photo';

  @override
  String get layoutImageTooLarge => 'Image must be 10MB or smaller.';

  @override
  String get layoutUploadPrompt => 'Click or drag image to upload';

  @override
  String get layoutUploadHint => 'Optional · JPG, PNG up to 10MB';

  @override
  String get layoutEnterDishName => 'Enter a dish name.';

  @override
  String get layoutSaveAndAddDish => 'Save & Add Dish';

  @override
  String get layoutSaveDish => 'Save Dish';

  @override
  String layoutSaveDishError(String error) {
    return 'Could not save dish: $error';
  }

  @override
  String get catalogNewDiscount => 'New Discount';

  @override
  String catalogAllCategoriesCount(String count) {
    return 'All Categories ($count)';
  }

  @override
  String get catalogSearchDishesHint => 'Search dishes...';

  @override
  String get catalogNoDishesHint =>
      'No dishes yet. Add dishes from Menu Layout, then apply discounts here.';

  @override
  String get catalogApplyDiscountPromo => 'Apply Discount Promo';

  @override
  String get catalogTargetCategory => 'TARGET CATEGORY';

  @override
  String get catalogAllCategories => 'All Categories';

  @override
  String get catalogDiscountRate => 'DISCOUNT RATE (%)';

  @override
  String get catalogPromoLabel => 'PROMO LABEL / DESCRIPTION (OPTIONAL)';

  @override
  String get catalogPromoLabelHint => 'e.g. Happy Hour Special';

  @override
  String get catalogActivateImmediately => 'Activate Immediately';

  @override
  String get catalogActivateImmediatelyDesc =>
      'Sync instantly to active tables and digital order catalog';

  @override
  String get catalogApplyDiscount => 'Apply Discount';

  @override
  String catalogPercentOff(String percent) {
    return '$percent% Off';
  }

  @override
  String get catalogNoPromo => 'No Promo';

  @override
  String get catalogDiscount => 'Discount';

  @override
  String get catalogApply => 'Apply';

  @override
  String get catalogCompanyInfo => 'Company / Cafe Info';

  @override
  String get catalogCafeName => 'Cafe name';

  @override
  String get catalogPublicMenuUrl =>
      'Guest menu address (used in table QR codes)';

  @override
  String get catalogPublicMenuUrlHint => 'https://menu.your-cafe.ly';

  @override
  String get catalogChooseLogo => 'Choose logo';

  @override
  String get catalogRemoveLogo => 'Remove logo';

  @override
  String get catalogSaveCompany => 'Save cafe info';

  @override
  String get catalogAppearance => 'Appearance / Theme Colors';

  @override
  String get catalogHeaderColor => 'Header color';

  @override
  String get catalogSidebarColor => 'Sidebar color';

  @override
  String get catalogBackgroundColor => 'Background color';

  @override
  String get catalogButtonColor => 'Button color';

  @override
  String get catalogSaveColors => 'Save colors';

  @override
  String get appearanceQrMenu => 'QR Menu';

  @override
  String get appearanceThemeColors => 'Theme colors';

  @override
  String get appearanceBottomBar => 'Bottom bar';

  @override
  String get appearanceDishCard => 'Dish card';

  @override
  String get appearancePosCard => 'Card color';

  @override
  String get appearancePosPreview => 'POS preview';

  @override
  String get appearanceQrPreview => 'QR menu preview';

  @override
  String get appearanceSavePos => 'Save POS colors';

  @override
  String get appearanceSaveQr => 'Save QR colors';

  @override
  String get appearanceSaved => 'Colors saved.';

  @override
  String get appearanceSaveFailed => 'Couldn\'t save the colors. Try again.';

  @override
  String get appearanceSampleDish => 'Cappuccino';

  @override
  String get appearanceAllDishes => 'All';

  @override
  String get appearanceViewOrder => 'View order';

  @override
  String get appearanceMenu => 'Menu';

  @override
  String get appearanceTableBill => 'Table Bill';

  @override
  String get appearanceContrastHint =>
      'Some QR colors are adjusted for readable text.';

  @override
  String get catalogResetColors => 'Reset to default';

  @override
  String get catalogSystemLanguage => 'System Language';

  @override
  String get catalogSystemLanguageDesc =>
      'Choose the default language for the admin portal and customer digital menus.';

  @override
  String get catalogEnglishUs => 'English (US)';

  @override
  String get catalogLangDefault => 'Default';

  @override
  String get catalogLangRegional => 'Regional';

  @override
  String get catalogSaveLanguage => 'Save Language';

  @override
  String get catalogChangePassword => 'Change Password';

  @override
  String get catalogCurrentPassword => 'Current Password';

  @override
  String get catalogNewPassword => 'New Password';

  @override
  String get catalogPasswordUpdated => 'Password updated.';

  @override
  String get catalogUpdatePassword => 'Update Password';

  @override
  String get catalogCashierStaffAccess => 'Cashier & Staff Access';

  @override
  String get catalogCashierNameHint => 'Enter name';

  @override
  String get catalogCashierName => 'Name';

  @override
  String get catalogStaffRoleLabel => 'Job';

  @override
  String get expensePaidTo => 'Paid to';

  @override
  String get staffRoleCashier => 'Cashier';

  @override
  String get staffRoleChef => 'Chef';

  @override
  String get staffRoleServer => 'Server';

  @override
  String get staffRoleCleaner => 'Cleaner';

  @override
  String get catalogCashierPinLabel => '4-digit secret passcode';

  @override
  String get staffUsesDevice => 'Uses tablet/phone';

  @override
  String get staffUsesDeviceHint =>
      'Signs in on a waiter device with a PIN to take orders. Never sees money.';

  @override
  String get staffDeviceTag => 'Tablet/phone';

  @override
  String get waiterWaitingForPayment => 'Waiting for payment';

  @override
  String get waiterClearTableBody =>
      'Everything on this table is paid. Free it for the next guests?';

  @override
  String get catalogSaveCashier => 'Save Staff Member';

  @override
  String get cashierLanguage => 'Language';

  @override
  String get cashierRole => 'Cashier';

  @override
  String get cashierSoloCashier => 'Solo Cashier';

  @override
  String get cashierAssistanceCalls => 'Assistance Calls';

  @override
  String cashierCallsCount(String count) {
    return '$count Calls';
  }

  @override
  String get cashierNeedsAttend => 'Needs Attend';

  @override
  String get cashierIncomingOrders => 'Incoming Orders';

  @override
  String cashierOrdersCount(String count) {
    return '$count Orders';
  }

  @override
  String get cashierNeedsAccept => 'Needs Accept';

  @override
  String get cashierBillOutRequests => 'Bill Out Requests';

  @override
  String cashierCheckoutsCount(String count) {
    return '$count Checkouts';
  }

  @override
  String get cashierDueNow => 'Due now';

  @override
  String cashierFilterAllAlerts(String count) {
    return 'All Alerts ($count)';
  }

  @override
  String cashierFilterCallStaff(String count) {
    return 'Call Staff ($count)';
  }

  @override
  String cashierFilterNewOrders(String count) {
    return 'New Orders ($count)';
  }

  @override
  String cashierFilterBillRequests(String count) {
    return 'Bill Requests ($count)';
  }

  @override
  String get cashierInstantAlerts => 'Instant Alerts';

  @override
  String get cashierBillRequest => 'Bill Request';

  @override
  String cashierItemsCount(String count) {
    return '$count items';
  }

  @override
  String get cashierSettleBill => 'Settle Bill';

  @override
  String get cashierCallStaff => 'Call Staff';

  @override
  String get cashierAssistanceRequested => 'Assistance requested';

  @override
  String get cashierAttended => 'Attended';

  @override
  String get cashierClearTable => 'Clear table';

  @override
  String cashierClearTableTitle(String number) {
    return 'Clear table $number?';
  }

  @override
  String get cashierClearTableBody =>
      'This cancels every order on this table that is not paid yet, empties its cart and frees the table. Paid sales are not touched. Are you sure?';

  @override
  String get cashierClearTableConfirm => 'Yes, clear table';

  @override
  String get splitBill => 'Split bill';

  @override
  String get splitHint =>
      'Pick what this guest pays now. The rest stays open on the table.';

  @override
  String get splitPaid => 'Part paid. The rest stays open on the table.';

  @override
  String get splitPickDishes => 'Pick at least one dish to pay now.';

  @override
  String get moveTable => 'Move or merge table';

  @override
  String moveTableTitle(String number) {
    return 'Move table $number to…';
  }

  @override
  String get moveTableFree => 'Free: the tab moves here';

  @override
  String get moveTableMerge => 'Has a tab: the dishes join it';

  @override
  String moveTableMoved(String from, String to) {
    return 'Table $from moved to table $to';
  }

  @override
  String moveTableMerged(String from, String to) {
    return 'Table $from merged into table $to';
  }

  @override
  String get moveTableNothing => 'This table has nothing to move.';

  @override
  String get moveTableAcceptFirst =>
      'Accept the new order first, then merge the tables.';

  @override
  String get moveTablePickOther => 'Pick another table of this cafe.';

  @override
  String cashierClearTableDone(String number) {
    return 'Table $number is clear';
  }

  @override
  String get cashierNewOrder => 'New Order';

  @override
  String get cashierAcceptOrder => 'Accept Order';

  @override
  String cashierTableShort(String number) {
    return 'T-$number';
  }

  @override
  String cashierTableNumber(String number) {
    return 'Table $number';
  }

  @override
  String cashierOrderNumber(String id) {
    return 'Order $id';
  }

  @override
  String orderRound(int round) {
    return 'Round $round';
  }

  @override
  String get cashierTotalToCharge => 'Total to Charge';

  @override
  String cashierCustomerPay(String name) {
    return 'Customer wants to pay: $name';
  }

  @override
  String cashierSettleCloseBill(String amount) {
    return 'Settle & Close Bill ($amount)';
  }

  @override
  String get cashierAmount => 'Amount';

  @override
  String get cashierSubtotal => 'Subtotal';

  @override
  String get cashierApplyServiceCharge => 'Apply service charge';

  @override
  String get cashierReadyToServe => 'Ready to Serve';

  @override
  String get cashierMarkServed => 'Mark served';

  @override
  String get cashierWaitingForBill => 'Waiting for Bill';

  @override
  String get cashierPrintReceipt => 'Print Receipt';

  @override
  String get cashierPrintChit => 'Print Chit';

  @override
  String get cashierSettled => 'Settled';

  @override
  String cashierActiveTables(String active, String total) {
    return '$active / $total Active';
  }

  @override
  String cashierServiceCharge(String percent) {
    return 'Service charge ($percent%)';
  }

  @override
  String get cashierBillRequestedBadge => 'BILL REQUESTED';

  @override
  String get cashierDineIn => 'Dine-in';

  @override
  String cashierElapsedMinutes(String minutes) {
    return '${minutes}m';
  }

  @override
  String cashierOrderItemsCount(String count) {
    return 'Order items ($count)';
  }

  @override
  String get cashierTotalPayable => 'Total Payable';

  @override
  String get cashierActionUnavailable =>
      'This action is not available on this register.';

  @override
  String get cashierRefuse => 'Refuse';

  @override
  String get cashierItemRefused => 'Item removed — marked as unavailable';

  @override
  String cashierRefuseTitle(String dish) {
    return 'Refuse $dish?';
  }

  @override
  String get cashierRefuseMessage =>
      'The item is removed from the order and marked as unavailable on the menu.';

  @override
  String get receiptRefunded => 'Refunded';

  @override
  String get receiptNetPaid => 'Net paid';

  @override
  String get cashierCloseNext => 'Next';

  @override
  String get cashierCloseBack => 'Back';

  @override
  String get cashierExpectedCash => 'Expected in drawer';

  @override
  String get cashierCountedCash => 'Counted';

  @override
  String get cashierDifferenceLabel => 'Difference';

  @override
  String errAdminLocked(String minutes) {
    return 'Too many wrong passwords. Try again in $minutes min.';
  }

  @override
  String adminIdleSignedOut(String minutes) {
    return 'Signed out after $minutes minutes without use.';
  }

  @override
  String get cashierWaitingCustomerConfirm =>
      'Waiting for the table to confirm the updated order.';

  @override
  String get cashierSettleAnyway => 'Settle anyway';

  @override
  String get cashierSettleAnywayMessage =>
      'The customer has not confirmed the updated order. Settle anyway?';

  @override
  String get cashierMarkUnavailable => 'Mark unavailable';

  @override
  String get cashierMarkAvailable => 'Mark available';

  @override
  String get cashierColStatus => 'Status';

  @override
  String get cashierColActions => 'Quick Actions';

  @override
  String cashierAvgTicket(String amount) {
    return 'Avg ticket $amount';
  }

  @override
  String cashierFloorAll(String count) {
    return 'All ($count)';
  }

  @override
  String cashierFloorOccupied(String count) {
    return 'Occupied ($count)';
  }

  @override
  String cashierFloorBillDue(String count) {
    return 'Bill Due ($count)';
  }

  @override
  String cashierFloorAvailable(String count) {
    return 'Available ($count)';
  }

  @override
  String get cashierStatusCleanReady => 'Clean & Ready';

  @override
  String get cashierStatusBillRequested => 'Bill Requested';

  @override
  String get cashierStatusStaffCall => 'Staff Call';

  @override
  String get cashierStatusDining => 'Dining';

  @override
  String get cashierAvailable => 'Available';

  @override
  String get cashierTotalShiftGrossSales => 'Total shift sales';

  @override
  String get cashierSettledOrders => 'Receipts';

  @override
  String get cashierActivePendingBalance => 'Active Pending Balance';

  @override
  String get cashierColOrderTable => 'Receipt & Table';

  @override
  String get cashierColTime => 'Time';

  @override
  String get cashierColAmount => 'Amount';

  @override
  String get cashierActualCashCounted => 'Actual Cash Counted';

  @override
  String get cashierCloseRegister => 'Close Register / End Shift';

  @override
  String cashierDifference(String amount) {
    return 'Difference: $amount';
  }

  @override
  String get guestStatusReceived => 'Received';

  @override
  String get guestStatusPreparing => 'Preparing';

  @override
  String get guestStatusReady => 'Ready';

  @override
  String get guestStatusServed => 'Served';

  @override
  String get guestPaid => 'PAID';

  @override
  String get guestTotalDue => 'Total Due';

  @override
  String get navCashierLog => 'Cashier Log & Shift';

  @override
  String get cashierLogScope =>
      'Your transactions. Filter them by table or takeout.';

  @override
  String get salesAllShifts => 'All shifts';

  @override
  String get payTypesTitle => 'Payment types';

  @override
  String get payTypesHint =>
      'Customers choose from the enabled types. Disabling one keeps past sales.';

  @override
  String get payTypeNameEn => 'English name';

  @override
  String get payTypeNameAr => 'Arabic name';

  @override
  String get payTypeAdd => 'Add type';

  @override
  String get cashierWaitingServed => 'Waiting for order to be served';

  @override
  String get cashierSettleAnywayNotServed =>
      'The customer has not confirmed the updated order, and it has not been marked served. Mark it served before settling.';

  @override
  String payChanged(String oldName, String newName, String name, String time) {
    return 'Payment method changed from $oldName to $newName by $name at $time';
  }

  @override
  String get staffOpening => 'Opening...';

  @override
  String get guestRetry => 'Try again';

  @override
  String get serviceTakeout => 'Takeout';

  @override
  String payDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get payDeleteMessage =>
      'Past sales using this method will keep showing it.';

  @override
  String get payTypeSave => 'Save';

  @override
  String get salesLoadMore => 'Load more';

  @override
  String get cafeLocationRequire =>
      'Require guests to be near the cafe to order';

  @override
  String get cafeLocationUseCurrent => 'Use my current location';

  @override
  String get cafeLocationLatitude => 'Latitude';

  @override
  String get cafeLocationLongitude => 'Longitude';

  @override
  String get cafeLocationRadius => 'Radius (meters)';

  @override
  String get cafeLocationSave => 'Save location';

  @override
  String get cafeLocationGpsNote => 'GPS can be off by 20 to 50 m indoors.';

  @override
  String get cafeLocationNeedPoint =>
      'Save a latitude and longitude before turning this on.';

  @override
  String get cafeLocationRadiusRange =>
      'Radius must be between 30 and 500 meters.';

  @override
  String get cafeLocationReadFailed =>
      'Couldn\'t read this device\'s location.';

  @override
  String get cafeLocationSaveFailed => 'Couldn\'t save the cafe location.';

  @override
  String get cafeLocationSaved => 'Cafe location saved.';

  @override
  String get adminAutoPrintReceipt =>
      'Automatically print receipt after payment';

  @override
  String get adminAutoPrintReceiptHint =>
      'Prints when a dine-in or takeout sale is settled: on this till\'s cashier printer when one is picked, otherwise (web, or no printer) the print dialog opens.';

  @override
  String get receiptThankYou => 'Thank you';

  @override
  String get receiptPrintFailed =>
      'The sale was saved, but the receipt could not be printed.';

  @override
  String get receiptReprintFailed =>
      'The receipt could not be printed. Check the cashier printer in Settings.';

  @override
  String get guestLocationRetry => 'Retry';

  @override
  String get cashierAddExpense => 'Add Expense / Cash Out';

  @override
  String get cashierExpenseAmount => 'Amount';

  @override
  String get cashierExpenseDescription => 'Description';

  @override
  String get cashierExpenseAdd => 'Add';

  @override
  String get cashierExpenseInvalid =>
      'Choose who was paid, enter an amount greater than 0, and describe the expense.';

  @override
  String get cashierExpenseSaved => 'Expense recorded.';

  @override
  String get expenseType => 'Type';

  @override
  String get expenseTypeCafe => 'Café Expense';

  @override
  String get expenseTypeWithdrawal => 'Cash Withdrawal';

  @override
  String get expenseCategoriesTitle => 'Expense categories';

  @override
  String get expenseCategoriesHint =>
      'Cashiers pick from the enabled categories when recording a cash-out. Past rows keep the name even if you delete a category.';

  @override
  String get expenseCategoryDeleteMessage =>
      'Past cash-outs using this category will keep showing its name.';

  @override
  String get expenseEdit => 'Edit';

  @override
  String get expenseEdited => 'Edited';

  @override
  String get expenseLogged => 'Logged';

  @override
  String get expenseOriginal => 'Original entry';

  @override
  String get expenseOriginalMissing =>
      'The original entry is no longer on this device.';

  @override
  String get cashierExpenseNotEditable =>
      'Only a cash-out from your open shift can be edited.';

  @override
  String get navWages => 'Wages / Expenses';

  @override
  String get navDashboard => 'Dashboard';

  @override
  String get summaryThisMonth => 'This Month';

  @override
  String get summarySelectedRange => 'Selected Range';

  @override
  String get summaryToday => 'Today';

  @override
  String get summarySales => 'Sales';

  @override
  String get summaryExpenses => 'Expenses';

  @override
  String get summaryNet => 'Net';

  @override
  String get expenseAllEmployees => 'All employees';

  @override
  String get expenseNoEmployee => 'No employee';

  @override
  String get summaryWholeCafe => 'whole cafe';

  @override
  String expenseFilterEmployee(String name) {
    return 'Employee: $name';
  }

  @override
  String get dashboardRecentSales => 'Recent Sales';

  @override
  String get dashboardRecentExpenses => 'Recent Expenses';

  @override
  String get dashboardViewAll => 'View all';

  @override
  String get expenseAllTypes => 'All types';

  @override
  String get expenseColId => 'ID';

  @override
  String get expenseColWhen => 'Date & time';

  @override
  String get expenseColCashier => 'Cashier';

  @override
  String get expenseColType => 'Type';

  @override
  String get expenseColDescription => 'Description';

  @override
  String get expenseColAmount => 'Amount';

  @override
  String get authSetupCode => 'Setup code';

  @override
  String get authSetupCodeHint => 'Code from your provider';

  @override
  String get authDeviceNotLinked =>
      'This device is not linked to a cafe yet. Ask your provider to link it from the developer tools.';

  @override
  String get authSetupCodeInvalid =>
      'The setup code is not valid for this cafe.';

  @override
  String get adminDeleteTableBusy =>
      'This table has an open order. Settle or cancel it before deleting the table.';

  @override
  String get adminRegenerateConfirmTitle => 'Replace QR code?';

  @override
  String get adminRegenerateConfirmMessage =>
      'The QR code already printed for this table will stop working. Print the new one and put it on the table.';

  @override
  String get adminRegenerateAllConfirmMessage =>
      'Every QR code already printed for your tables will stop working. You will need to print and place all the new ones.';

  @override
  String get adminRegenerateConfirm => 'Replace';

  @override
  String get catalogCurrentPasswordWrong =>
      'The current password is not correct.';

  @override
  String get catalogDeleteCashierTitle => 'Remove cashier?';

  @override
  String catalogDeleteCashierMessage(String name) {
    return '$name will no longer be able to sign in. Their past sales stay in the records.';
  }

  @override
  String get catalogDeleteCashierConfirm => 'Remove';

  @override
  String get guestOrderingPaused =>
      'Ordering is paused right now because the cashier is offline. You can still browse the menu.';

  @override
  String offlineWaiting(int count) {
    return 'Offline — $count waiting to upload';
  }

  @override
  String offlineUploading(int count) {
    return 'Uploading $count…';
  }

  @override
  String offlineNeedsReview(int count) {
    return '$count saved item(s) could not be uploaded';
  }

  @override
  String get offlineNoNumbers =>
      'No receipt numbers are reserved on this device. Connect to the internet once to continue selling offline.';

  @override
  String get offlineOnlyTakeout =>
      'You are offline. Table orders, quick takeout and expenses can be saved. Table payments need a connection.';

  @override
  String get offlinePendingNumber => 'Pending';

  @override
  String get offlineUnassigned => 'Offline (no cashier yet)';

  @override
  String get offlineCloseShiftNeedsConnection =>
      'This shift was started offline. It can be closed after the connection returns and a cashier takes it.';

  @override
  String get offlineStartTitle => 'No internet connection';

  @override
  String get offlineStartBody =>
      'You can take table orders, sell quick takeout and record expenses. This device saves them and uploads them when the connection returns.';

  @override
  String get offlineStartButton => 'Use offline';

  @override
  String get offlineNeverOnline =>
      'This device has not been online yet, so it has no saved menu. Connect to the internet once to use offline mode.';

  @override
  String get offlineReconnectTitle => 'The connection is back';

  @override
  String offlineReconnectBody(int count) {
    return '$count receipt(s) and expense(s) were made offline. Which cashier do they belong to?';
  }

  @override
  String get offlineReconnectPin =>
      'That cashier enters their PIN to upload them.';

  @override
  String get offlineReconnectButton => 'Assign and upload';

  @override
  String get offlineReconnectLater => 'Later';

  @override
  String get offlineReconnectBanner =>
      'The connection is back. Choose the cashier for the offline receipts to upload them.';

  @override
  String offlineAssignBanner(int count) {
    return '$count receipt(s) made offline have no cashier yet. Choose who they belong to and they will upload.';
  }

  @override
  String get offlineAssignButton => 'Choose cashier';

  @override
  String offlineSaveFailed(String error) {
    return 'Could not save this on the device ($error). Nothing was recorded; please try again.';
  }

  @override
  String offlineSignInAgain(int count) {
    return 'Sign in again to upload $count saved item(s). Your session expired.';
  }

  @override
  String get offlineSessionExpired =>
      'Your sign-in has expired. Sign in again to keep working and uploading.';

  @override
  String get adminRequireCashierOnline =>
      'Pause guest ordering when no cashier is online';

  @override
  String get adminRequireCashierOnlineHint =>
      'Guests can still read the menu, but cannot order, call staff or ask for the bill while no signed-in cashier device is connected. Turn this on once every till runs the updated app.';

  @override
  String get updateRequiredTitle => 'Update required';

  @override
  String get updateRequiredBody =>
      'This version of the app is no longer accepted. Install the update to keep working.';

  @override
  String updateReady(String version) {
    return 'Update $version is ready';
  }

  @override
  String get updateInstallNow => 'Install now';

  @override
  String get updateInstalling => 'Checking data and installing…';

  @override
  String get updateDownloading => 'Downloading an update…';

  @override
  String updateReadyAfterSignOut(String version) {
    return 'Update $version is ready. It installs from the sign-in screen.';
  }

  @override
  String get updateSafetyNote =>
      'Before installing, every sale is checked with the server and this till\'s data is backed up.';

  @override
  String get updateBlockSignedIn =>
      'Sign out first. Updates install from the sign-in screen.';

  @override
  String get updateBlockOffline =>
      'No connection to the server, so the uploads can\'t be checked. Try again when online.';

  @override
  String get updateBlockPending =>
      'Some sales are still waiting to upload. Sign in so they upload, then sign out and update.';

  @override
  String get updateBlockFailed =>
      'The server refused some uploads. Check them before updating.';

  @override
  String get updateBlockServerMissing =>
      'The server is missing receipts or expenses from this till, so the update did not install.';

  @override
  String get updateBlockDownload =>
      'The update could not be downloaded or failed its safety check. It will try again.';

  @override
  String get updateBlockBackup =>
      'This till\'s data could not be backed up, so the update did not install.';

  @override
  String updateNoticeUpdated(String version) {
    return 'Updated to $version. All sales were checked with the server.';
  }

  @override
  String get updateNoticeNotInstalled =>
      'The update did not install. Nothing was changed.';

  @override
  String get updateNoticeMismatch =>
      'Updated, but the server and this till disagree about some sales. Contact support before closing the shift.';

  @override
  String updateBackupAt(String path) {
    return 'Backup: $path';
  }

  @override
  String get navLogOut => 'Log out';

  @override
  String get syncLiveTitle => 'Live Register Sync';

  @override
  String get syncOnline => 'Online';

  @override
  String get syncOffline => 'Offline';

  @override
  String get cashierViewCart => 'View cart';

  @override
  String cashierCartTitle(String table) {
    return '$table cart';
  }

  @override
  String get cashierConfirmPayment => 'Confirm Payment';

  @override
  String get cashierCustomerPayment => 'Customer\'s payment';

  @override
  String get cashierChosenByCustomer => 'Chosen by the customer at the table';

  @override
  String cashierChangedByCashier(String name) {
    return 'Changed by cashier · customer chose $name';
  }

  @override
  String get cashierChangeMethod => 'Change';

  @override
  String get cashierTapOrderHint => 'Tap an order to see what they ordered.';

  @override
  String dishActiveCount(int active, int total) {
    return '$active of $total active';
  }

  @override
  String salesReceiptsTotal(int count, String total) {
    return '$count receipts · $total';
  }

  @override
  String dashboardSettledReceipts(int count) {
    return '$count settled receipts';
  }

  @override
  String get dashboardExpensesCaption => 'Wages, supplies and cash-outs';

  @override
  String get dashboardNetCaption => 'Sales minus expenses';

  @override
  String get dashboardSalesVsExpenses => 'Sales vs expenses';

  @override
  String dashboardChartBar(String day, String sales, String expenses) {
    return '$day: sales $sales, expenses $expenses';
  }

  @override
  String get catalogActivePromos => 'ACTIVE PROMOS';

  @override
  String get catalogNoActivePromos => 'No promos are running.';

  @override
  String get catalogRemovePromo => 'Remove';

  @override
  String catalogEditDishDiscount(String dish) {
    return 'Discount for $dish';
  }

  @override
  String get layoutNoCategorySelected =>
      'Choose a category on the left to see its dishes.';

  @override
  String get layoutRenameCategory => 'Rename category';

  @override
  String get layoutShowOnMenu => 'Show on the menu';

  @override
  String get layoutMoveEarlier => 'Move earlier';

  @override
  String get layoutMoveLater => 'Move later';

  @override
  String get layoutEditDish => 'Edit dish';

  @override
  String get layoutNewCategoryLabel => 'NEW CATEGORY';

  @override
  String get settingsOrderingTitle => 'Ordering online';

  @override
  String get cafeLocationRequireHint =>
      'Guests outside the radius can still browse the menu.';

  @override
  String get catalogCashierPinMasked => 'PIN ••••';

  @override
  String get commonRemove => 'Remove';

  @override
  String get catalogLogoPlaceholder => 'LOGO';

  @override
  String get catalogPreviewButton => 'Button';

  @override
  String get commonEdit => 'Edit';

  @override
  String get payTypeLabel => 'Payment type';

  @override
  String get cashierCashOut => 'Cash out';

  @override
  String get brandTagline => 'Cafe POS & QR ordering';

  @override
  String get adminSaveQrPng => 'Save QR image';

  @override
  String get devPasswordTitle => 'Developer password';

  @override
  String get commonOk => 'OK';

  @override
  String get errNotConfigured =>
      'The app is not connected to its server. Contact your provider.';

  @override
  String get errNetwork =>
      'Could not reach the server. Check the internet connection and try again.';

  @override
  String get errResetEmailFailed =>
      'The reset email could not be sent. Try again in a minute.';

  @override
  String get errPasswordNotChanged =>
      'The password was not changed. Try again.';

  @override
  String get authConfirmEmailFirst =>
      'Confirm the account from the email we sent, then sign in.';

  @override
  String get catalogPublicMenuUrlReadOnly =>
      'Set by the developer. Table QR codes open this address.';

  @override
  String get catalogPublicMenuUrlDefault =>
      'The default address, until the developer sets one for this cafe. Table QR codes open it.';

  @override
  String get errGeneric => 'Something went wrong. Try again.';

  @override
  String get errSessionExpired => 'Your session ended. Sign in again.';

  @override
  String get errSignInAsCashier => 'Sign in as a cashier first.';

  @override
  String get errLineNotFound => 'That dish is no longer on the order.';

  @override
  String get errCartEmpty => 'The cart is empty.';

  @override
  String get errWaitingForPayment =>
      'Waiting for payment. The table can be cleared once the bill is paid.';

  @override
  String cashierNewOrderToast(String where) {
    return 'New order: $where';
  }

  @override
  String get tableOrderOpen => 'Open table';

  @override
  String get tableOrderAddDishes => 'Add dishes';

  @override
  String get tableOrderSend => 'Add to the table\'s bill';

  @override
  String tableOrderSent(String table) {
    return 'Added to $table.';
  }

  @override
  String get tableOrderEmpty => 'Tap dishes to add them to this table.';

  @override
  String tableOrderOnTab(String count, String total) {
    return 'Already on the bill: $count items, $total';
  }

  @override
  String get tableOrderBack => 'Back to floor';

  @override
  String get dishChoicesTitle => 'INGREDIENTS & EXTRAS';

  @override
  String get dishChoicesHint =>
      'Guests tap the dish to change these. The + button adds it as it comes.';

  @override
  String get dishChoicesAdd => 'Add ingredient or extra';

  @override
  String get dishChoiceIngredient => 'Ingredient';

  @override
  String get dishChoiceTopping => 'Extra';

  @override
  String get dishChoiceInByDefault => 'In the dish by default';

  @override
  String get dishChoiceNameAr => 'Arabic name';

  @override
  String get dishChoiceNameEn => 'English name';

  @override
  String get dishChoicePrice => 'Price when added (0 = free)';

  @override
  String get dishChoiceRemove => 'Remove';

  @override
  String get dishChoicesIngredients => 'Ingredients';

  @override
  String get dishChoicesExtras => 'Extras';

  @override
  String get dishChoicesApply => 'Apply';

  @override
  String get dishChoicesTapLine => 'Tap a line to change its ingredients.';

  @override
  String dishChoiceWithout(String name) {
    return 'No $name';
  }

  @override
  String get dishChoicesHoldCard => 'choose ingredients and extras';

  @override
  String get voidSale => 'Refund sale';

  @override
  String get voidSaleTitle => 'Refund this whole sale?';

  @override
  String get voidSaleMessage =>
      'Use this when the customer left after paying. The sale stays in the log marked REFUNDED and stops counting in sales and the drawer. Give back any cash yourself.';

  @override
  String get voidReasonLabel => 'Reason';

  @override
  String get voidReasonHint => 'e.g. Customer left, food was late';

  @override
  String get voidConfirm => 'Refund sale';

  @override
  String get voidSplitPartOnly => 'Refund this part only';

  @override
  String get voidSplitPartOnlyHint =>
      'The other parts stay paid. Your reason is kept as a note on the bill.';

  @override
  String voidSplitWholeBill(int count) {
    return 'Refund the whole bill ($count parts)';
  }

  @override
  String splitPartLabel(int index, int count) {
    return 'Split · part $index of $count';
  }

  @override
  String reissueAction(String number) {
    return 'Re-ring $number';
  }

  @override
  String reissueBanner(String number) {
    return 'Re-ringing $number: the new receipt keeps this order number.';
  }

  @override
  String get reissueNotAllowed =>
      'This sale can\'t be rung again under its order number.';

  @override
  String get voidDone => 'Sale refunded';

  @override
  String get voidStatus => 'Refunded';

  @override
  String voidReasonLine(String reason) {
    return 'Refund reason: $reason';
  }

  @override
  String get voidNotAllowed =>
      'Only the cashier who took this sale can refund it, while their shift is open.';

  @override
  String get voidAlreadyDone => 'This sale is already refunded.';

  @override
  String get voidReasonRequired => 'Write a reason for the refund.';

  @override
  String get voidWaitForSync =>
      'This sale hasn\'t reached the server yet. Wait until it syncs, then refund it.';

  @override
  String get refundItem => 'Refund a dish';

  @override
  String get refundTitle => 'Refund a dish?';

  @override
  String get refundMessage =>
      'Pick the dish and how many came back. Only that part stops counting in sales; for a cash sale it also leaves the drawer. Give the money back yourself.';

  @override
  String refundLeft(int qty) {
    return '$qty can be refunded';
  }

  @override
  String refundAmount(String amount) {
    return 'Refund: $amount';
  }

  @override
  String get refundConfirm => 'Refund';

  @override
  String get refundDone => 'Refunded';

  @override
  String get refundNotAllowed =>
      'Only the cashier who took this sale can refund it, while their shift is open.';

  @override
  String get refundTooMany =>
      'That is more than is left to refund of this dish.';

  @override
  String get refundWaitForSync =>
      'This sale hasn\'t reached the server yet. Wait until it syncs, then refund it.';

  @override
  String refundedLine(int qty, String name, String amount, String reason) {
    return 'Refunded $qty× $name: $amount ($reason)';
  }

  @override
  String reportRefunds(int count) {
    return 'Refunds ($count)';
  }

  @override
  String get navStock => 'Stock';

  @override
  String get stockHelp =>
      'Turn off \"No limit\" and type how many are left. Every sale lowers the number, and at 0 the dish is sold out.';

  @override
  String get stockNoLimit => 'No limit';

  @override
  String stockLeft(int count) {
    return '$count left';
  }

  @override
  String get stockSoldOut => 'Sold out';

  @override
  String get stockQtyHint => 'How many';

  @override
  String get stockSave => 'Save';

  @override
  String get stockInvalid => 'Type a whole number from 0 to 100000.';

  @override
  String stockSaved(String dish) {
    return 'Stock saved for $dish';
  }

  @override
  String get kitchensTitle => 'Kitchens';

  @override
  String get kitchensHint =>
      'Add a kitchen for each place that cooks (pizza oven, grill, bar) and tick the categories it makes. Each kitchen gets a ticket with only its own dishes. Dishes from unticked categories go to the first kitchen.';

  @override
  String get kitchensAdd => 'Add kitchen';

  @override
  String get kitchensAddTitle => 'New kitchen';

  @override
  String get kitchensEditTitle => 'Edit kitchen';

  @override
  String get kitchensName => 'Kitchen name';

  @override
  String get kitchensCategories => 'Categories it makes';

  @override
  String kitchensNowIn(String kitchen) {
    return 'Now in $kitchen; ticking moves it here';
  }

  @override
  String get kitchensPrinter => 'Printer on this till';

  @override
  String get kitchensPrinterMain => 'Main kitchen printer';

  @override
  String kitchensPrintsOn(String printer) {
    return 'Prints on: $printer';
  }

  @override
  String kitchensFirst(String name) {
    return '$name (first: gets unticked categories)';
  }

  @override
  String get kitchensNoCategories => 'No categories ticked';

  @override
  String get kitchensSave => 'Save';

  @override
  String kitchensDeleteTitle(String name) {
    return 'Delete $name?';
  }

  @override
  String get kitchensDeleteMessage =>
      'Its categories go to the first kitchen. Tickets already printed are not changed.';

  @override
  String get printersKitchensTitle => 'Printers & kitchens';

  @override
  String get settingsScopeThisTill => 'This till · saved on this device only';

  @override
  String get settingsScopeWholeCafe => 'Whole cafe · same on every till';

  @override
  String get printersTitle => 'Printers';

  @override
  String get printersHint =>
      'Pick this till\'s printers. The kitchen printer prints each new order for the kitchen: order number, dishes, how many and toppings, no prices. The cashier printer prints receipts without asking.';

  @override
  String get printersWindowsOnly =>
      'Printers are picked on the Windows till. Open these settings there.';

  @override
  String get printersRefresh => 'Look for printers again';

  @override
  String get printersKitchen => 'Kitchen printer';

  @override
  String get printersKitchenNone => 'None (no kitchen tickets)';

  @override
  String get printersReceipt => 'Cashier printer (receipts)';

  @override
  String get cashDrawerSwitch => 'Open the cash drawer after cash sales';

  @override
  String get cashDrawerHint =>
      'For a drawer plugged into the cashier printer. It opens after each sale paid in cash, on this till only.';

  @override
  String get cashDrawerTest => 'Open the drawer now';

  @override
  String get cashDrawerTestSent =>
      'Sent the open command to the cashier printer.';

  @override
  String get cashDrawerFailed =>
      'The cash drawer did not open. Check the cashier printer, or open it with its key.';

  @override
  String get printersReceiptNone => 'None (ask each time)';

  @override
  String printersMissing(String name) {
    return '$name (not connected)';
  }

  @override
  String get printersTestKitchen => 'Print a test kitchen ticket';

  @override
  String get printersTestSent => 'Test ticket sent to the kitchen printer.';

  @override
  String get kitchenPrintFailed =>
      'The kitchen ticket did not print. Check the kitchen printer in Settings.';

  @override
  String kitchenPrintFailedAt(String kitchens) {
    return 'The ticket for $kitchens did not print. Check its printer in Settings.';
  }

  @override
  String get kitchenTicketTitle => 'KITCHEN';

  @override
  String get kitchenTicketAdded => 'ADDED TO THE ORDER';

  @override
  String get kitchensOnCashierPrinter =>
      'Cashier printer (small slip to hand over)';

  @override
  String kitchenChoiceNo(String name) {
    return 'NO $name';
  }

  @override
  String kitchenChoiceAdd(String name) {
    return '+ ADD $name';
  }

  @override
  String get kitchenTestDish => 'Test dish';

  @override
  String get printersLooking => 'Looking for printers…';

  @override
  String get printersReceiptHint =>
      'Pick this till\'s cashier printer. Receipts then print on it without asking.';

  @override
  String get feedbackTitle => 'Feedback to your provider';

  @override
  String get feedbackHint =>
      'Found a problem or have an idea? Tell us. Every message is read.';

  @override
  String get feedbackKindProblem => 'Problem';

  @override
  String get feedbackKindIdea => 'Idea';

  @override
  String get feedbackKindQuestion => 'Question';

  @override
  String get feedbackKindOther => 'Other';

  @override
  String get feedbackMessageLabel => 'Your message';

  @override
  String get feedbackSend => 'Send';

  @override
  String get feedbackSent => 'Thank you, your message was sent.';

  @override
  String get feedbackEmpty => 'Write a message first.';

  @override
  String get feedbackTooMany =>
      'You have sent the most messages allowed today. Try again tomorrow.';

  @override
  String get feedbackFailed =>
      'Couldn\'t send your message. Check the connection and try again.';

  @override
  String get expenseEmployee => 'Employee (optional)';

  @override
  String get expenseEmployeeNone => 'No employee';

  @override
  String get takeoutScreenTitle => 'Takeout screen';

  @override
  String get takeoutLayoutSave => 'Save';

  @override
  String get takeoutLayoutSaved => 'Takeout screen saved.';

  @override
  String get takeoutLayoutSaveFailed =>
      'Couldn\'t save the takeout screen. Check the connection and try again.';

  @override
  String get takeoutLayoutClassic => 'Classic';

  @override
  String get takeoutLayoutClassicHint =>
      'All dishes at once, with a bar on top to filter by category.';

  @override
  String get takeoutLayoutCards => 'Category cards';

  @override
  String get takeoutLayoutCardsHint =>
      'White cards with a picture for each category; tap one to see its dishes.';

  @override
  String get guestMenuDesignTitle => 'Menu design';

  @override
  String get guestMenuDesignHint =>
      'How guests see the menu after scanning the table QR code.';

  @override
  String get guestMenuDesignList => 'Default';

  @override
  String get guestMenuDesignListHint =>
      'One dish per row with a small photo. Works well without photos.';

  @override
  String get guestMenuDesignGrid => 'Photo grid';

  @override
  String get guestMenuDesignGridHint =>
      'Two big photo cards per row. Best when your dishes have good photos.';

  @override
  String get guestMenuDesignSaved => 'Menu design saved.';

  @override
  String get guestMenuDesignSaveFailed =>
      'Couldn\'t save the menu design. Check the connection and try again.';

  @override
  String get receiptSampleCashier => 'Sara';

  @override
  String get receiptSampleMethod => 'Cash';

  @override
  String receiptCashierLine(String name) {
    return 'Cashier: $name';
  }

  @override
  String get receiptEditorTitle => 'Receipts & printouts';

  @override
  String get receiptEditorHint =>
      'How the printouts look. Each preview is drawn by the same layout the printer gets.';

  @override
  String get receiptShowCafeName => 'Cafe name on receipts';

  @override
  String get receiptShowLogo => 'Logo on receipts';

  @override
  String get receiptNoLogo => 'No logo yet: add one in Cafe info.';

  @override
  String get receiptHeader => 'Header text (under the cafe name)';

  @override
  String get receiptHeaderHint => 'Address, phone…';

  @override
  String get receiptFooter => 'Footer text';

  @override
  String receiptFooterHint(String thanks) {
    return 'Empty: “$thanks”';
  }

  @override
  String get receiptLinesTitle => 'Lines on the receipt';

  @override
  String get receiptLineOrderNumber => 'Order number';

  @override
  String get receiptLineTable => 'Table or takeout';

  @override
  String get receiptLineDate => 'Date and time';

  @override
  String get receiptLineCashier => 'Cashier name';

  @override
  String get receiptLineChoices => 'Dish choices';

  @override
  String get receiptLineDiscount => 'Discount';

  @override
  String get receiptLineService => 'Service charge';

  @override
  String get receiptLineMethod => 'Payment method';

  @override
  String get receiptSave => 'Save receipt settings';

  @override
  String get receiptSaved => 'Receipt settings saved.';

  @override
  String get receiptEditOpen => 'Edit receipts & printouts';

  @override
  String get receiptPreviewYours => 'Your receipts (the settings change these)';

  @override
  String get receiptPreviewOthers => 'Other printouts (fixed layout)';

  @override
  String get receiptUnsaved => 'Unsaved changes';

  @override
  String get receiptDiscardTitle => 'Close without saving your changes?';

  @override
  String get receiptKeepEditing => 'Keep editing';

  @override
  String get receiptDiscard => 'Close without saving';

  @override
  String get commonClose => 'Close';

  @override
  String get receiptPaperTitle => 'Paper width of each printer';

  @override
  String get receiptPaperNone =>
      'No printer is picked on this till yet (Printers & kitchens). Until then the previews show both widths, and printing opens the print dialog.';

  @override
  String get receiptPaperWeb =>
      'Paper width is picked on the Windows till, next to its printers. Here the previews show both widths, and printing opens the print dialog.';

  @override
  String receiptPrinterOf(String role, String printer) {
    return '$role: $printer';
  }

  @override
  String receiptPaperMm(int mm) {
    return '$mm mm';
  }

  @override
  String get receiptPreviewTitle => 'Preview';

  @override
  String get receiptPreviewReceipt => 'Cashier receipt';

  @override
  String get receiptPreviewTakeout => 'Takeout receipt';

  @override
  String get receiptPreviewKitchen => 'Kitchen ticket';

  @override
  String receiptPreviewKitchenOf(String kitchen) {
    return 'Ticket: $kitchen';
  }

  @override
  String get receiptPreviewSalesLog => 'Sales log (A4)';

  @override
  String get receiptPreviewExpenses => 'Expenses (A4)';

  @override
  String receiptPreviewPrinterWidth(int mm) {
    return 'As this till prints it: $mm mm paper.';
  }

  @override
  String get receiptPreviewBothWidths =>
      'This printout has no printer on this till, so both paper widths are shown.';

  @override
  String get receiptPreviewA4 =>
      'A4 page, as the export button makes it (with the latest loaded rows).';

  @override
  String receiptCsvColumns(String columns) {
    return 'The CSV export has no layout. Its columns: $columns';
  }

  @override
  String get receiptKitchenFixed =>
      'Kitchen tickets show dishes and choices only, no prices. The receipt settings do not change them.';

  @override
  String get reportButton => 'Print report';

  @override
  String get reportTitle => 'Sales report';

  @override
  String reportPrintedAt(String when) {
    return 'Printed $when';
  }

  @override
  String get reportEmpty => 'No sales or expenses on these days.';

  @override
  String reportSales(int count) {
    return 'Sales ($count)';
  }

  @override
  String reportCountOf(String name, int count) {
    return '$name ($count)';
  }

  @override
  String get reportNoMethod => 'No payment type';

  @override
  String reportVoids(int count) {
    return 'Refunded sales ($count)';
  }

  @override
  String get reportExpenses => 'Expenses';

  @override
  String get reportByType => 'By type';

  @override
  String get reportByEmployee => 'By employee';

  @override
  String get reportNet => 'Net';

  @override
  String get reportBestSellers => 'Best sellers';

  @override
  String get reportSlowSellers => 'Slow sellers';

  @override
  String reportDishLine(int qty, String name) {
    return '$qty× $name';
  }

  @override
  String reportToday(String day) {
    return 'Today, $day';
  }

  @override
  String reportFromTo(String from, String to) {
    return '$from to $to';
  }

  @override
  String get reportPickDays =>
      'Pick both days, the first one on or before the last.';

  @override
  String reportTooLong(int days) {
    return 'A report covers at most $days days.';
  }

  @override
  String reportFailed(String reason) {
    return 'Could not get the totals: $reason';
  }

  @override
  String get reportPrinted => 'Report sent to the cashier printer.';

  @override
  String get reportPrinterFailed =>
      'The cashier printer did not print the report. Check it and try again.';

  @override
  String get reportRangeToday => 'Today';

  @override
  String get reportRangeMonth => 'A month';

  @override
  String get reportRangeCustom => 'From – to';

  @override
  String get reportTripoliNote =>
      'Days are Tripoli time. Totals come from the server (on a till that works offline, from its own saved sales), not from the sales on screen.';

  @override
  String reportGoesToPrinter(String printer, int mm) {
    return 'Prints on this till\'s cashier printer: $printer ($mm mm).';
  }

  @override
  String get reportGoesToPreview =>
      'No cashier printer here (web, or none picked on this till): the report opens in the print preview.';

  @override
  String get reportWorking => 'Working…';

  @override
  String get reportPrint => 'Print';

  @override
  String get receiptPreviewReport => 'Sales report';

  @override
  String get summaryNeedsServer =>
      'These totals come from the server, which could not be reached. Try again when the connection is back.';

  @override
  String get summaryCardsNote =>
      'Cards: server totals for the dates, type and employee picked. The search box only narrows the list.';

  @override
  String get filtersButton => 'Filters';

  @override
  String filtersButtonActive(int count) {
    return 'Filters ($count)';
  }

  @override
  String pdfTotalExclVoid(String amount) {
    return 'Total (excl. refunded): $amount';
  }

  @override
  String waiterPairAsk(String name) {
    return '$name wants to take orders from this till';
  }

  @override
  String get waiterAllow => 'Allow';

  @override
  String get waiterDeny => 'Deny';

  @override
  String waiterOrderBanner(String table, int count, String total) {
    return 'Waiter order · $table · $count items · $total';
  }

  @override
  String waiterOrderFrom(String name) {
    return 'From $name';
  }

  @override
  String get waiterAccept => 'Accept';

  @override
  String get waiterRefuse => 'Refuse';

  @override
  String waiterAcceptTitle(String table) {
    return 'Waiter order for $table';
  }

  @override
  String waiterOrderAccepted(String table) {
    return '$table: sent to the kitchen.';
  }

  @override
  String get waiterPhones => 'Waiter phones';

  @override
  String get waiterPhonesEmpty =>
      'No phones yet. Open the Tawla Waiter app on a phone on the same Wi-Fi.';

  @override
  String get waiterPhoneRemove => 'Remove';

  @override
  String waiterPhoneLastSeen(String time) {
    return 'Last seen $time';
  }

  @override
  String get waiterClose => 'Close';

  @override
  String get waiterSearching => 'Looking for the cashier…';

  @override
  String get waiterSearchingHint =>
      'Keep this phone on the cafe Wi-Fi. The cashier must be signed in on the till.';

  @override
  String get waiterFoundTitle => 'Choose your cafe';

  @override
  String get waiterSearchAgain => 'Search again';

  @override
  String get waiterEnterAddress => 'Type the till\'s address';

  @override
  String get waiterAddressHint => 'e.g. 192.168.1.20';

  @override
  String get waiterConnect => 'Connect';

  @override
  String get waiterWaitingAllow =>
      'Waiting for the cashier to allow this phone';

  @override
  String get waiterWaitingAllowHint =>
      'Ask the cashier to tap Allow on the till.';

  @override
  String get waiterDenied => 'The cashier did not allow this phone.';

  @override
  String get waiterNoAnswer =>
      'The till did not answer. Check the Wi-Fi and try again.';

  @override
  String get waiterTryAgain => 'Try again';

  @override
  String get waiterTables => 'Tables';

  @override
  String get waiterTableFree => 'Free';

  @override
  String get waiterTableDining => 'Dining';

  @override
  String get waiterTableBill => 'Bill';

  @override
  String waiterTableWaiting(int count) {
    return '$count waiting';
  }

  @override
  String waiterItems(int count) {
    return '$count items';
  }

  @override
  String get waiterReconnecting => 'Reconnecting to the cashier…';

  @override
  String get waiterAllCategories => 'All';

  @override
  String waiterReview(int count, String total) {
    return 'Review $count items · $total';
  }

  @override
  String waiterReviewTitle(String number) {
    return 'Table $number';
  }

  @override
  String get waiterSend => 'Send to cashier';

  @override
  String get waiterSentTitle => 'Sent';

  @override
  String get waiterSentBody => 'Waiting for the cashier to accept.';

  @override
  String get waiterSoldOut => 'Sold out';

  @override
  String get waiterAdd => 'Add';

  @override
  String get waiterSendFailed => 'Not sent. Check the Wi-Fi and try again.';

  @override
  String get waiterUnavailable =>
      'Some dishes are no longer available. The menu was refreshed.';

  @override
  String get serviceChargeTitle => 'Service charge';

  @override
  String get serviceChargeHint =>
      'Added to dine-in bills. The cashier can leave it off a bill. Takeout never pays it.';

  @override
  String get serviceChargePercent => 'Percent';

  @override
  String get serviceChargeSave => 'Save';

  @override
  String get serviceChargeSaved => 'Service charge saved.';

  @override
  String get serviceChargeSaveFailed => 'Not saved. Try again.';

  @override
  String serviceChargeInvalid(String max) {
    return 'Enter a percent from 0 to $max.';
  }

  @override
  String get waiterOrdersPaused =>
      'The cashier has no internet. Table orders are paused, tell the cashier in person.';

  @override
  String get waiterChangeCafe => 'Change till';

  @override
  String get waiterStatusPending => 'Waiting';

  @override
  String get waiterStatusAccepted => 'Accepted';

  @override
  String get waiterStatusRefused => 'Refused';

  @override
  String get waiterMyOrders => 'My orders';

  @override
  String get waiterSearchDish => 'Search a dish';

  @override
  String get waiterTotal => 'Total';

  @override
  String get waiterNoTables =>
      'No tables yet. The admin adds them on the till.';

  @override
  String get waiterYourName => 'Your name (shown to the cashier)';

  @override
  String waiterAlertReady(String number) {
    return 'Table $number: food is ready to serve';
  }

  @override
  String waiterAlertCall(String number) {
    return 'Table $number is calling you';
  }

  @override
  String waiterAlertBill(String number) {
    return 'Table $number wants the bill';
  }

  @override
  String get waiterAlertGo => 'Tap to open the table';

  @override
  String get waiterSoundOn => 'Sound on';

  @override
  String get waiterSoundOff => 'Sound off';

  @override
  String get soundSettingsTitle => 'Alert sounds';

  @override
  String get windowFullScreen => 'Full screen';

  @override
  String get windowExitFullScreen => 'Exit full screen';

  @override
  String get soundSettingsAll => 'Play alert sounds';

  @override
  String get soundSettingsOrders => 'New orders';

  @override
  String get soundSettingsCalls => 'Guest calls';

  @override
  String get soundSettingsBills => 'Bill requests';

  @override
  String get soundSettingsHint => 'Saved on this device only.';

  @override
  String get waiterWatching =>
      'Watching your tables. You will be alerted when food is ready or guests call.';

  @override
  String waiterAlertMore(int count) {
    return '+$count more';
  }

  @override
  String get cashierViewBill => 'View full bill';

  @override
  String get salesAllStatuses => 'All statuses';

  @override
  String get cashierCashInDrawer => 'Cash in drawer';

  @override
  String get dashboardRecentRefunds => 'Recent Refunds';

  @override
  String get authRememberEmail => 'Remember my email';

  @override
  String get settingsSoon => 'Soon';

  @override
  String get settingsSoonHint => 'A new feature is on the way';

  @override
  String get errPinsMismatch => 'The PINs don\'t match.';

  @override
  String errWeakAdminPin(String min) {
    return 'Use at least $min digits.';
  }

  @override
  String get authAdminPin => 'Admin PIN';

  @override
  String get authConfirmPin => 'Confirm PIN';

  @override
  String get authRepeatPin => 'Type the PIN again';

  @override
  String get authNewPin => 'New PIN';

  @override
  String authPinHint(String min) {
    return 'Digits only, at least $min';
  }

  @override
  String get authResetPinTitle => 'Set a New Admin PIN';

  @override
  String get authResetPinBody =>
      'The setup unlocked a one-time PIN reset. Sales, menu and settings stay as they are.';

  @override
  String get catalogChangePin => 'Change PIN';

  @override
  String get catalogCurrentPin => 'Current PIN';

  @override
  String get catalogUpdatePin => 'Update PIN';

  @override
  String whatsNewTitle(String version) {
    return 'What\'s new in $version';
  }

  @override
  String get whatsNewAdded => 'Added';

  @override
  String get whatsNewFixed => 'Fixed';

  @override
  String get whatsNewGotIt => 'Got it';

  @override
  String get errBadAdminPin => 'Wrong PIN.';

  @override
  String get devNeedsOnline =>
      'Could not check the developer password. Connect this device to the internet and try again.';

  @override
  String get devWrongPassword => 'Wrong developer password.';

  @override
  String get contactInfoTitle => 'Contact & social';

  @override
  String get contactInfoHint =>
      'Shown at the bottom of the guest QR menu. Leave a box empty to hide it.';

  @override
  String get contactPhone => 'Phone';

  @override
  String get contactWhatsapp =>
      'WhatsApp number (with country code, e.g. 218…)';

  @override
  String get contactAddress => 'Address';

  @override
  String get contactMapUrl => 'Map link (Google Maps)';

  @override
  String get contactInstagram => 'Instagram';

  @override
  String get contactFacebook => 'Facebook';

  @override
  String get contactTiktok => 'TikTok';

  @override
  String get contactSnapchat => 'Snapchat';

  @override
  String get contactSocialHint => 'A username like @mycafe, or the full link.';

  @override
  String get contactSave => 'Save contact details';

  @override
  String get contactSaved => 'Contact details saved.';

  @override
  String get contactSaveFailed =>
      'Couldn\'t save the contact details. Check the connection and try again.';

  @override
  String get navCosts => 'Stock & Costs';

  @override
  String get costsTabMaterials => 'Materials';

  @override
  String get costsTabCalculator => 'Cost Calculator';

  @override
  String get costsMaterialsHelp =>
      'Add what you buy, then each purchase with its date and what you paid. Each sale uses the price of its time.';

  @override
  String get costsAddMaterial => 'Add material';

  @override
  String get costsEditMaterial => 'Edit material';

  @override
  String get costsMaterialName => 'Name';

  @override
  String get costsPriceUnit => 'Price per';

  @override
  String get costsPackCount => 'Packs';

  @override
  String get costsPackSize => 'Size of one pack';

  @override
  String get costsTotalPaid => 'Total paid';

  @override
  String costsReceived(String amount) {
    return 'Received $amount';
  }

  @override
  String costsPerUnit(String price, String unit) {
    return '$price per $unit';
  }

  @override
  String get costsNoPrice => 'No price';

  @override
  String get costsNoMaterials =>
      'No materials yet. Add your first one, like coffee beans or milk.';

  @override
  String get costsSave => 'Save';

  @override
  String get costsSaved => 'Saved.';

  @override
  String get costsDeleteMaterialTitle => 'Delete material';

  @override
  String costsDeleteMaterialConfirm(String name) {
    return 'Delete $name? It is also removed from every recipe.';
  }

  @override
  String get costsInvalidNumber =>
      'Enter a valid amount without thousands separators. Use a dot for three decimal places.';

  @override
  String get costsPurchaseIncomplete =>
      'Fill in all purchase fields, or leave them all empty.';

  @override
  String get costsNameRequired => 'Enter a name.';

  @override
  String get costsDuplicateName => 'A material with this name already exists.';

  @override
  String get costsUnitG => 'g';

  @override
  String get costsUnitKg => 'kg';

  @override
  String get costsUnitMl => 'mL';

  @override
  String get costsUnitL => 'L';

  @override
  String get costsUnitPiece => 'piece';

  @override
  String get costsCalculatorHelp =>
      'Pick a dish and add the materials one serving uses. Low and high amounts are optional.';

  @override
  String get costsPickDish => 'Dish';

  @override
  String get costsNoDishes => 'Add dishes to the menu first.';

  @override
  String get costsAddToRecipe => 'Add a material';

  @override
  String get costsEditLine => 'Edit amount';

  @override
  String get costsMaterial => 'Material';

  @override
  String get costsUnit => 'Unit';

  @override
  String get costsAmount => 'Usual amount';

  @override
  String get costsLow => 'Low (optional)';

  @override
  String get costsHigh => 'High (optional)';

  @override
  String get costsAmountsOrder =>
      'Low must not be above usual, and usual not above high.';

  @override
  String get costsNeedMaterialsFirst =>
      'Add materials on the Materials tab first.';

  @override
  String get costsAllMaterialsUsed =>
      'Every material is already in this recipe.';

  @override
  String costsPerServing(String amount) {
    return '$amount per serving';
  }

  @override
  String get costsMaterialCost => 'Material cost';

  @override
  String get costsSellingPrice => 'Selling price';

  @override
  String get costsAmountLeft => 'Left after materials';

  @override
  String get costsComplete => 'Complete';

  @override
  String get costsIncomplete => 'Incomplete';

  @override
  String get costsIncompleteNote =>
      'The totals count only the lines that have a cost. Still missing:';

  @override
  String get costsGapNoRecipe => 'No recipe yet for this dish.';

  @override
  String costsGapNoPrice(String name) {
    return '$name: no purchase price';
  }

  @override
  String costsGapNoAmount(String name) {
    return '$name: no amount per serving';
  }

  @override
  String get costsGapNoMaterial => 'A material in this recipe was deleted';

  @override
  String costsGapUnitMismatch(String name) {
    return '$name: the recipe unit does not match the material\'s unit';
  }

  @override
  String get costsPriceBasis =>
      'Prices come from each material\'s latest purchase. Wages, rent and other costs are in the Profit report.';

  @override
  String get costsUnitInUse =>
      'This material has purchases or is in a recipe, so it can\'t switch between weight, volume and pieces.';

  @override
  String get costsTabMonthly => 'Monthly costs';

  @override
  String get costsTabReport => 'Profit report';

  @override
  String get costsEstimatedNote =>
      'Some prices come from a purchase dated after this day.';

  @override
  String costsLastBought(String date) {
    return 'Last bought $date';
  }

  @override
  String costsPurchaseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count purchases',
      one: '1 purchase',
    );
    return '$_temp0';
  }

  @override
  String get costsAddPurchase => 'Add purchase';

  @override
  String costsAddPurchaseOf(String name) {
    return 'Add purchase: $name';
  }

  @override
  String get costsEditPurchase => 'Edit purchase';

  @override
  String costsPurchasesOf(String name) {
    return 'Purchases: $name';
  }

  @override
  String get costsNoPurchases =>
      'No purchases yet. Add one to give this material a price.';

  @override
  String get costsPurchaseDate => 'Bought on';

  @override
  String get costsFirstPurchase => 'First purchase (optional)';

  @override
  String get costsDeletePurchaseTitle => 'Delete purchase';

  @override
  String get costsDeletePurchaseConfirm =>
      'Delete this purchase? Sales after it will use the purchase before it.';

  @override
  String get costsFixedHelp =>
      'Rent, electricity, wages, your Tawla subscription and anything else you pay every month outside the till. Don\'t add what you already pay from the till: those expenses are counted below.';

  @override
  String get costsAddFixed => 'Add monthly cost';

  @override
  String get costsEditFixed => 'Edit monthly cost';

  @override
  String get costsNoFixed => 'No monthly costs yet.';

  @override
  String get costsDeleteFixedTitle => 'Delete monthly cost';

  @override
  String costsDeleteFixedConfirm(String name) {
    return 'Delete $name? It leaves every month of the Profit report.';
  }

  @override
  String get costsFixedKind => 'Type';

  @override
  String get costsFixedName => 'Name';

  @override
  String get costsMonthlyAmount => 'Amount each month';

  @override
  String get costsFromMonth => 'From';

  @override
  String get costsUntilMonth => 'Until';

  @override
  String get costsStillPaid => 'Still paid every month';

  @override
  String costsFixedSince(String month) {
    return 'since $month';
  }

  @override
  String costsFixedBetween(String from, String to) {
    return '$from – $to';
  }

  @override
  String costsPerMonth(String amount) {
    return '$amount a month';
  }

  @override
  String get costsChangeAmount => 'Change amount';

  @override
  String costsChangeAmountOf(String name) {
    return 'Change amount: $name';
  }

  @override
  String costsNowPaying(String amount) {
    return 'Now: $amount a month';
  }

  @override
  String get costsNewMonthlyAmount => 'New amount each month';

  @override
  String get costsChangeAmountNote => 'Months before keep the old amount.';

  @override
  String get costsInvalidAmount =>
      'Enter zero or more without thousands separators. Use a dot for three decimal places.';

  @override
  String get costsEndsBeforeStart =>
      'The last month can\'t be before the first.';

  @override
  String get costsKindRent => 'Rent';

  @override
  String get costsKindElectricity => 'Electricity';

  @override
  String get costsKindWages => 'Wages';

  @override
  String get costsKindTawla => 'Tawla subscription';

  @override
  String get costsKindOther => 'Other';

  @override
  String get costsTillExpensesTitle => 'Till expenses in the Profit report';

  @override
  String get costsTillExpensesHelp =>
      'Only tick operating expenses. For ingredients paid from the drawer, use a separate Ingredients / Stock Purchases expense category and untick it here. The purchase still reduces drawer cash, but profit only deducts ingredients used. Leave owner withdrawals unticked.';

  @override
  String get costsSetupStockPurchases => 'Set up Stock Purchases category';

  @override
  String get costsNoExpenseTypes => 'No expense types yet.';

  @override
  String get costsReportHelp =>
      'Sales less material costs at the price of their time, till expenses and monthly costs. Up to 12 months.';

  @override
  String get costsReportFrom => 'From';

  @override
  String get costsReportTo => 'To';

  @override
  String get costsReportRefresh => 'Refresh';

  @override
  String get costsReportFailed =>
      'Could not load the sales for this report. Check the connection and try again.';

  @override
  String get costsReportByMonth => 'By month';

  @override
  String get costsReportByItem => 'By item';

  @override
  String get costsReportNoSales => 'No dishes sold in these months.';

  @override
  String get costsReportSales => 'Sales';

  @override
  String get costsReportMaterials => 'Materials';

  @override
  String get costsReportTillCosts => 'Till expenses';

  @override
  String get costsReportFixedCosts => 'Monthly costs';

  @override
  String get costsReportLeft => 'Left';

  @override
  String get costsReportProfitEstimate => 'Estimated profit';

  @override
  String get costsReportTotal => 'Total';

  @override
  String get costsReportMonth => 'Month';

  @override
  String get costsReportItemsSold => 'Items sold';

  @override
  String get costsReportBreakEven => 'Items to cover costs';

  @override
  String get costsReportItem => 'Item';

  @override
  String get costsReportSold => 'Sold';

  @override
  String get costsReportPriceEach => 'Price each';

  @override
  String get costsReportMaterialEach => 'Materials each';

  @override
  String get costsReportShareEach => 'Costs share each';

  @override
  String get costsReportFullCostEach => 'Full cost each';

  @override
  String get costsReportLeftEach => 'Left each';

  @override
  String get costsReportLeftTotal => 'Left in all';

  @override
  String get costsReportIncompleteRecipe =>
      'The recipe is missing a price or an amount.';

  @override
  String costsReportCoverage(String percent) {
    return 'Recipes with every price cover $percent of dish sales; the rest count only the materials that have a price.';
  }

  @override
  String costsReportNoRecipe(String names) {
    return 'No recipe: $names.';
  }

  @override
  String costsReportIncomplete(String names) {
    return 'Recipe missing a price or an amount: $names.';
  }

  @override
  String costsReportEstimated(String names) {
    return 'Bought after some sales, so the first purchase stands in before it: $names.';
  }

  @override
  String costsReportUnshared(String amount) {
    return '$amount of costs fell in months with no sales: in the totals, in no item\'s share.';
  }

  @override
  String get costsReportPartMonth =>
      'This month is not over: its monthly costs count in full.';

  @override
  String get costsReportBasis =>
      'Uses today\'s recipes and usual amounts for every sale. An item\'s share of costs is that month\'s till expenses and monthly costs shared by each item\'s part of that month\'s sales money. Waste is not included.';

  @override
  String get costsWagesTitle => 'Wages in the Profit report';

  @override
  String get costsWagesHelp =>
      'Choose where the Profit report takes wages from, so they are counted once. The choice applies to every month in the report range you pick. Drawer cash, receipts and the Wages ledger don\'t change.';

  @override
  String get costsWagesCategory => 'Cashier wage expense type';

  @override
  String get costsWagesCategoryGone =>
      'This expense type was deleted. Pick the one the cashier uses for wages.';

  @override
  String get costsWagesAutomatic => 'Automatic';

  @override
  String get costsWagesAutomaticHelp =>
      'Uses wages recorded at the cashier under this expense type. Wages rows in Monthly costs are left out of profit.';

  @override
  String get costsWagesManual => 'Manual';

  @override
  String get costsWagesManualHelp =>
      'Uses your Wages rows in Monthly costs. This cashier expense type is left out of profit.';

  @override
  String get costsWagesPickCategory =>
      'Pick the cashier\'s wage expense type, then Automatic or Manual. Until then the report works as before.';

  @override
  String get costsWagesNotChosen =>
      'Not chosen yet: the report works as before.';

  @override
  String get costsWagesRange =>
      'Applies to every month in the Profit report range.';

  @override
  String costsWagesSetByChoice(String source) {
    return 'Set by Wages: $source';
  }

  @override
  String costsReportWages(String source) {
    return 'Wages: $source. This applies to every month in this range.';
  }

  @override
  String get costsReportWagesNotChosen =>
      'Wages: not chosen yet, so wage expenses and Wages monthly costs both count, as before. Choose Automatic or Manual in Monthly costs.';

  @override
  String get navPresto => 'Presto';

  @override
  String prestoCutBadge(String percent) {
    return 'Presto $percent%';
  }

  @override
  String get prestoTitle => 'Presto delivery';

  @override
  String get prestoHint =>
      'On, the cashier gets a Presto section with the Presto prices. Presto sales are paid by Presto and stay out of the cash drawer. The percent is what Presto keeps; each sale keeps the percent it was sold at.';

  @override
  String get prestoNotReady =>
      'Presto needs a database update first. Ask the seller to apply it.';

  @override
  String get prestoPercent => 'Presto cut';

  @override
  String get prestoSaved => 'Presto saved.';

  @override
  String get prestoSaveFailed => 'Not saved. Try again.';

  @override
  String prestoInvalid(String max) {
    return 'Enter a percent from 0 to $max.';
  }

  @override
  String get prestoPriceLabel => 'PRESTO PRICE';

  @override
  String get prestoPriceHint => 'Empty: same as the price';

  @override
  String get prestoPriceInvalid => 'Enter a Presto price, or leave it empty.';

  @override
  String prestoDashboardCaption(String total, String cut) {
    return 'Sales $total, Presto kept $cut';
  }

  @override
  String get dashboardNetCaptionPresto =>
      'Sales minus expenses and Presto’s cut';

  @override
  String reportPrestoSales(int count) {
    return 'Presto sales ($count)';
  }

  @override
  String get reportPrestoCut => 'Presto kept';

  @override
  String get reportPrestoPayout => 'You get from Presto';

  @override
  String get errPrestoOff =>
      'Presto is off. The admin turns it on in Settings.';

  @override
  String get errPrestoSale =>
      'A Presto sale is paid by Presto; its method can’t be changed.';

  @override
  String get costsTabDishes => 'Dishes';

  @override
  String get costsLossPercent => 'Loss %';

  @override
  String get costsLowAt => 'Warn when below';

  @override
  String get costsLossHelp =>
      'Loss % adds a little to each sale for spills and waste. Below the warning amount the material shows in red.';

  @override
  String get costsStockNotCounted => 'Stock not counted';

  @override
  String costsStockLeft(String amount) {
    return '$amount left';
  }

  @override
  String get costsStockLow => 'Low';

  @override
  String costsLossShort(String percent) {
    return 'Loss $percent%';
  }

  @override
  String get costsCountStock => 'Count stock';

  @override
  String get costsStockHistory => 'Stock history';

  @override
  String costsCountTitle(String name) {
    return 'Count $name';
  }

  @override
  String get costsCountHelp =>
      'Weigh or count what is there now and type it. Sales and purchases go on from this amount.';

  @override
  String costsCountExpected(String stock) {
    return 'The app expects: $stock';
  }

  @override
  String get costsCountAmount => 'How much is there now';

  @override
  String get costsStockStop => 'Stop counting';

  @override
  String get costsStockStopped => 'This material’s stock is no longer counted.';

  @override
  String get costsCountMatches => 'Counted. It matches what the app expected.';

  @override
  String costsCountDifference(
    String expected,
    String counted,
    String gap,
    String direction,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'less': 'less',
      'other': 'more',
    });
    return 'Expected $expected, counted $counted: $gap $_temp0.';
  }

  @override
  String costsMovesTitle(String name) {
    return '$name: stock history';
  }

  @override
  String get costsNoMoves =>
      'No stock changes yet. Count the material to start.';

  @override
  String get costsMoveSale => 'Sold';

  @override
  String get costsMoveSplit => 'Split bill (given back)';

  @override
  String get costsMovePurchase => 'Purchase';

  @override
  String get costsMoveCount => 'Count';

  @override
  String costsLossSuggestion(String suggested, String current) {
    return 'Your counts suggest a loss of $suggested% (now $current%).';
  }

  @override
  String get costsLossUse => 'Use it';
}
