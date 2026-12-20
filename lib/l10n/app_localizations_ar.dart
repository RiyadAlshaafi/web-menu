// ignore: unused_import
import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get cafeMoveTitle => 'جارٍ نقل المقهى إلى خادم آخر';

  @override
  String get cafeMovePreparingBody =>
      'اترك هذا الجهاز مفتوحاً ومتصلاً بالإنترنت حتى يكتمل رفع الإيصالات المحفوظة. البيع الجديد متوقف مؤقتاً.';

  @override
  String get cafeMoveFrozenBody =>
      'المقهى متوقف مؤقتاً أثناء نقل السجلات والصور. أبقِ هذا الجهاز متصلاً وانتظر اكتمال النقل من المورّد.';

  @override
  String get cafeMoveRestartTitle => 'أعد تشغيل طاولة للاتصال مجدداً';

  @override
  String get cafeMoveRestartBody =>
      'تغيّر خادم المقهى. أغلق طاولة وافتحه مجدداً ثم سجّل الدخول. تبقى العمليات المحفوظة على هذا الجهاز.';

  @override
  String get cafeMoveReviewTitle => 'هذا الجهاز يحتاج إلى مراجعة';

  @override
  String get cafeMoveReviewBody =>
      'يجب التحقق من خادم المقهى أو العمليات المحفوظة. أوقف البيع على هذا الجهاز وتواصل مع المورّد. لم تُحذف أي إيصالات محفوظة.';

  @override
  String get cafeMoveCheckAgain => 'تحقق مجدداً';

  @override
  String get cafeMoveClearDraft => 'مسح الطلب غير المرسل';

  @override
  String get cafeMoveClearDraftBody =>
      'هل تريد مسح الطلب المفتوح الذي لم يُحفظ أو يُدفع حتى يصبح الجهاز جاهزاً للنقل؟ ستبقى الإيصالات المحفوظة.';

  @override
  String cafeMoveUploads(int pending, int failed) {
    return 'عمليات تنتظر الرفع: $pending · عمليات تحتاج إلى مراجعة: $failed';
  }

  @override
  String get noTables => 'لم يتم إنشاء طاولات بعد.';

  @override
  String get noOrders => 'لا توجد طلبات نشطة.';

  @override
  String get noCashiers => 'لم يتم إنشاء صناديق بعد.';

  @override
  String get noTransactions => 'لا توجد معاملات بعد.';

  @override
  String get insufficientCash => 'النقد غير كافٍ.';

  @override
  String get createCategoryFirst => 'أنشئ تصنيفاً أولاً.';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonDelete => 'حذف';

  @override
  String get navMenuCatalogLabel => 'كتالوج القائمة\nوالتخطيط';

  @override
  String get navMenuCatalog => 'كتالوج القائمة والتخطيط';

  @override
  String get navDiscounts => 'الخصومات';

  @override
  String get navTablesQr => 'الطاولات ورموز QR';

  @override
  String get navSettings => 'الإعدادات';

  @override
  String get navSalesLog => 'سجل المبيعات';

  @override
  String get navDishAvailability => 'توفر الأطباق';

  @override
  String get dishSearchHint => 'ابحث عن طبق';

  @override
  String get dishFilterAll => 'الكل';

  @override
  String get dishFilterActive => 'نشط';

  @override
  String get dishFilterInactive => 'غير نشط';

  @override
  String get dishAllCategories => 'كل الفئات';

  @override
  String get dishInactive => 'غير نشط';

  @override
  String get dishActivateAll => 'تفعيل الكل';

  @override
  String get dishDeactivateAll => 'إيقاف الكل';

  @override
  String get dishBulkTitle => 'تحديث هذه الفئة؟';

  @override
  String dishBulkMessage(String category) {
    return 'سيغيّر هذا كل أطباق $category.';
  }

  @override
  String get salesSearchHint => 'ابحث بالطاولة أو الكاشير أو رقم العملية';

  @override
  String get salesDateFrom => 'من';

  @override
  String get salesDateTo => 'إلى';

  @override
  String get datePickerClearDate => 'مسح التاريخ';

  @override
  String get datePickerBackToCalendar => 'العودة إلى التقويم';

  @override
  String get datePickerSelectMonth => 'اختر الشهر';

  @override
  String get salesAllCashiers => 'كل الكاشيرية';

  @override
  String get salesAllTables => 'كل الطاولات';

  @override
  String get salesAllMethods => 'كل طرق الدفع';

  @override
  String get salesExportCsv => 'تصدير CSV';

  @override
  String get salesExportPdf => 'تصدير PDF';

  @override
  String get salesReceiptNo => 'رقم الإيصال';

  @override
  String get salesOrderNo => 'رقم الطلب';

  @override
  String salesReceiptLine(String number) {
    return 'رقم الإيصال $number';
  }

  @override
  String get salesColWhen => 'التاريخ والوقت';

  @override
  String get salesColTable => 'الطاولة';

  @override
  String get salesColCashier => 'الكاشير';

  @override
  String get salesColItems => 'الأصناف';

  @override
  String get salesColSubtotal => 'المجموع';

  @override
  String get salesColDiscount => 'الخصم';

  @override
  String get salesColTotal => 'الإجمالي';

  @override
  String get salesColMethod => 'الدفع';

  @override
  String get salesColStatus => 'الحالة';

  @override
  String get salesPaid => 'مدفوع';

  @override
  String get salesEmpty => 'لا توجد مبيعات مطابقة.';

  @override
  String salesPage(int page, int pages) {
    return 'صفحة $page من $pages';
  }

  @override
  String get navQuickTakeout => 'طلب سفري سريع';

  @override
  String get quickTakeoutSearch => 'ابحث عن طبق';

  @override
  String get quickTakeoutAll => 'الكل';

  @override
  String get quickTakeoutEmpty => 'اضغط طبقاً لبدء التذكرة.';

  @override
  String get quickTakeoutPay => 'تحصيل الدفع';

  @override
  String quickTakeoutPayAmount(String amount) {
    return 'تحصيل الدفع · $amount';
  }

  @override
  String get quickTakeoutBusy => 'هذا الإيصال قيد الحفظ.';

  @override
  String get quickTakeoutPaid => 'تم دفع طلب السفري.';

  @override
  String get navLiveAlerts => 'التنبيهات والطابور المباشر';

  @override
  String get navFloorOverview => 'نظرة عامة على الصالة';

  @override
  String get navShiftSales => 'مبيعات وسجلات الوردية';

  @override
  String get errAdminExists => 'حساب المدير موجود بالفعل.';

  @override
  String get errInvalidEmail => 'أدخل بريداً إلكترونياً صالحاً.';

  @override
  String get errPasswordsMismatch => 'يجب أن تتطابق كلمتا المرور تماماً.';

  @override
  String get errWeakPassword =>
      'يجب أن تحتوي كلمة المرور على 8 أحرف على الأقل وحرف كبير ورقم ورمز خاص.';

  @override
  String get errNoAdmin => 'لا يوجد حساب مدير بعد.';

  @override
  String get errNoAdminForCafe => 'لا يوجد مسؤول لهذا المقهى.';

  @override
  String get errBadCredentials => 'البريد الإلكتروني أو كلمة المرور غير صحيحة.';

  @override
  String get errBadCode => 'الرمز غير صالح أو منتهي الصلاحية.';

  @override
  String get errVerifyCodeFirst => 'تحقق من رمز الأمان أولاً.';

  @override
  String get errSelectCashier => 'اختر ملف أمين الصندوق.';

  @override
  String get errEnterPin => 'أدخل رمز PIN المكوّن من 4 أرقام.';

  @override
  String errPinMismatch(String name) {
    return 'رمز PIN لا يطابق $name.';
  }

  @override
  String errPinLocked(String name, int minutes) {
    return 'محاولات PIN خاطئة كثيرة لـ $name. حاول مرة أخرى بعد $minutes دقيقة.';
  }

  @override
  String get errCashierSignInFirst => 'سجّل الدخول كأمين صندوق أولاً.';

  @override
  String get errNoOpenBill => 'لا توجد فاتورة مفتوحة لهذه الطاولة.';

  @override
  String get errNoOpenShift => 'لا توجد وردية مفتوحة.';

  @override
  String get errUnpaidOrdersOpen =>
      'لا تزال هناك طاولات بطلبات غير مدفوعة. قم بتسويتها قبل إغلاق الوردية.';

  @override
  String get authGuestCashier => 'كاشير ضيف';

  @override
  String get authPosTerminalSubtitle => 'نقطة البيع\nالطرفية';

  @override
  String get authSwitchToAdminSignIn => 'التبديل إلى دخول المسؤول';

  @override
  String get authCashierSignInTitle => 'دخول الكاشير';

  @override
  String get authOwnerDeviceSetup =>
      'استخدم جهازًا يتيح دخول المالك لإعداد حساب المالك أو تسجيل الدخول إليه.';

  @override
  String get authCashierSignInSubtitle =>
      'اختر ملف الكاشير وأدخل رمز PIN المكوّن من 4 أرقام';

  @override
  String get authAuthenticatingAs => 'جارٍ التحقق باسم ';

  @override
  String get authSignIn => 'تسجيل الدخول';

  @override
  String authPosFooter(String cafe) {
    return '$cafe  •  نظام طاولة لنقاط البيع';
  }

  @override
  String get authPinClear => 'مسح';

  @override
  String get authStaffPos => 'نقطة بيع الموظفين  ←';

  @override
  String get authCreateAdminAccess => 'إنشاء حساب المسؤول';

  @override
  String get authAdminSignIn => 'دخول المسؤول';

  @override
  String get authManagerEmail => 'البريد الإلكتروني للمدير';

  @override
  String get authPassword => 'كلمة المرور';

  @override
  String get authForgotPasswordLink => 'نسيت كلمة المرور؟';

  @override
  String get authCreateStrongPassword => 'أنشئ كلمة مرور قوية';

  @override
  String get authConfirmPassword => 'تأكيد كلمة المرور';

  @override
  String get authRepeatPassword => 'أعد إدخال كلمة المرور';

  @override
  String get authKeepSignedIn => 'إبقائي مسجلاً للدخول';

  @override
  String get authCreateAccessCta => 'إنشاء الحساب  ←';

  @override
  String get authSignInCta => 'تسجيل الدخول  ←';

  @override
  String get authHaveAccountSignIn => 'لديك حساب بالفعل؟ سجّل الدخول';

  @override
  String get authResetTitle => 'تعيين كلمة مرور جديدة للمدير';

  @override
  String authResetBody(String email) {
    return 'فتح برنامج الإعداد إعادة تعيين كلمة المرور لمرة واحدة للحساب $email. تبقى المبيعات والقائمة والإعدادات كما هي.';
  }

  @override
  String get authResetNewPassword => 'كلمة المرور الجديدة';

  @override
  String get authResetCta => 'حفظ كلمة المرور الجديدة  ←';

  @override
  String get authResetUnavailable =>
      'انتهت صلاحية إعادة التعيين هذه أو استُخدمت من قبل. شغّل برنامج الإعداد مرة أخرى للحصول على واحدة جديدة.';

  @override
  String get authResetReady => 'يمكن الآن إعادة تعيين كلمة مرور المدير.';

  @override
  String get authResetOpen => 'تعيين كلمة المرور';

  @override
  String get authForgotPasswordTitle => 'نسيت كلمة المرور';

  @override
  String get authForgotPasswordSubtitle =>
      'أدخل رمز الأمان لتتمكن من تغيير كلمة المرور';

  @override
  String get authSafeCodeSent =>
      'تم إرسال رمز أمان إلى جهاز المدير المسجل أو بريده الإلكتروني.';

  @override
  String get authDidntReceive => 'لم يصلك الرمز؟  ';

  @override
  String authResendCodeIn(String time) {
    return 'إعادة إرسال رمز الأمان ($time)';
  }

  @override
  String get authResendCode => 'إعادة إرسال رمز الأمان';

  @override
  String get authVerifyCodeCta => 'تحقق من الرمز وتابع  ←';

  @override
  String get authBackToSignIn => '→  العودة إلى تسجيل الدخول';

  @override
  String get authForgotFooter => 'المحطة #POS-01   •   خزنة مشفرة 256 بت';

  @override
  String get authHospitalityCoreAdmin => 'منصة الضيافة • المسؤول';

  @override
  String get authSetNewPasswordTitle => 'تعيين كلمة مرور جديدة';

  @override
  String get authSetNewPasswordSubtitle =>
      'أدخل كلمة المرور الجديدة لاستعادة الوصول إلى حساب المسؤول ولوحة الإدارة.';

  @override
  String get authNewPassword => 'كلمة المرور الجديدة';

  @override
  String get authConfirmNewPassword => 'تأكيد كلمة المرور الجديدة';

  @override
  String get authPasswordsMustMatch => 'يجب أن تتطابق كلمتا المرور تماماً';

  @override
  String get authPasswordRequirements => 'متطلبات كلمة المرور';

  @override
  String get authReqMinLength => '8 أحرف أو أكثر';

  @override
  String get authReqNumber => 'رقم واحد على الأقل';

  @override
  String get authReqCapital => 'حرف كبير';

  @override
  String get authReqSymbol => 'رمز خاص';

  @override
  String get authUpdatePasswordCta => 'تحديث كلمة المرور والمتابعة  ←';

  @override
  String get authReturnToStaffSignIn => '→  العودة إلى دخول الموظفين';

  @override
  String authChangePasswordFooter(String cafe, String version) {
    return '$cafe  •  طاولة $version';
  }

  @override
  String get adminConsoleLabel => 'لوحة الإدارة';

  @override
  String get adminDefaultName => 'المدير';

  @override
  String get adminGeneralManager => 'المدير العام';

  @override
  String get adminCustomerView => 'واجهة العميل';

  @override
  String get adminSearchTableHint => 'ابحث عن طاولة أو منطقة...';

  @override
  String get adminAddTableButton => '+ إضافة طاولة';

  @override
  String get adminRegenerateQr => 'إعادة إنشاء رمز QR';

  @override
  String get adminRegenerateAllQr => 'إعادة إنشاء كل رموز QR';

  @override
  String adminTableNumber(String number) {
    return 'طاولة $number';
  }

  @override
  String get adminTableAvailable => 'متاحة';

  @override
  String get adminTableOccupied => 'مشغولة';

  @override
  String get adminScanToOrderPay => 'امسح الرمز للطلب والدفع';

  @override
  String get adminNoAppInstall => 'لا حاجة لتثبيت أي تطبيق';

  @override
  String get adminPrintStandCard => 'طباعة بطاقة الطاولة (PDF)';

  @override
  String get adminAddTableTitle => 'إضافة طاولة';

  @override
  String get adminTableNumberLabel => 'رقم الطاولة / اسمها';

  @override
  String get adminCreate => 'إنشاء';

  @override
  String get adminDeleteTableTitle => 'حذف الطاولة؟';

  @override
  String get adminDeleteTableMessage =>
      'هل تريد حذف هذه الطاولة؟ ستُزال من مخطط الصالة ورموز QR والطلبات، وتبقى إيصالاتها وسجل مبيعاتها السابق محفوظة.';

  @override
  String get adminDeleteTableConfirm => 'حذف الطاولة';

  @override
  String get layoutTitle => 'محرر تخطيط القائمة وطريقة العرض';

  @override
  String get layoutSavedSnack => 'تم حفظ تخطيط القائمة.';

  @override
  String get layoutSaveMenu => 'حفظ تخطيط القائمة';

  @override
  String get layoutSequencingHeading => 'ترتيب الفئات وشجرة الأطباق';

  @override
  String get layoutReorderHint => 'استخدم الأسهم لإعادة الترتيب';

  @override
  String get layoutCategoryNameHint =>
      'أدخل اسم الفئة (مثل: المشروبات، الحلويات)';

  @override
  String get layoutCreateCategory => 'إنشاء فئة';

  @override
  String get layoutSpotlight => 'مميّزة';

  @override
  String get layoutOneDish => 'طبق واحد';

  @override
  String layoutDishCount(String count) {
    return '$count أطباق';
  }

  @override
  String get layoutCurrentlyInspecting => 'قيد المعاينة حاليًا';

  @override
  String get layoutAddDish => 'إضافة طبق';

  @override
  String layoutDishesInCategory(String category, String count) {
    return 'الأطباق في $category ($count نشطة)';
  }

  @override
  String get layoutDeleteCategoryTitle => 'حذف الفئة؟';

  @override
  String get layoutDeleteCategoryMessage =>
      'هل تريد حذف هذه الفئة؟ لا يمكن التراجع عن هذا الإجراء، وسيتم حذفها نهائيًا مع جميع العناصر المرتبطة بها من نظام القائمة.';

  @override
  String get layoutDeleteCategoryConfirm => 'حذف الفئة';

  @override
  String get layoutHeroCard => 'بطاقة رئيسية';

  @override
  String get layoutActive => 'نشط';

  @override
  String get layoutHero => 'رئيسية';

  @override
  String get layoutList => 'قائمة';

  @override
  String get layoutDeleteDishTitle => 'حذف الطبق؟';

  @override
  String layoutDeleteDishMessage(String name) {
    return 'هل تريد إزالة $name من القائمة الرقمية؟';
  }

  @override
  String get layoutAddNewDish => 'إضافة طبق جديد';

  @override
  String get layoutAddDishSubtitle =>
      'أدخل تفاصيل الطبق لإضافته إلى كتالوج القائمة الرقمية.';

  @override
  String get layoutDishNameAr => 'الاسم بالعربية *';

  @override
  String get layoutDishNameArHint => 'اسم الطبق بالعربية';

  @override
  String get layoutDishNameEn => 'الاسم بالإنجليزية *';

  @override
  String get layoutDishNameEnHint => 'مثال: Truffle tagliolini';

  @override
  String get layoutPriceLabel => 'السعر (د.ل) *';

  @override
  String get layoutDishPictureLabel => 'صورة الطبق';

  @override
  String get layoutAddCategoryPhoto => 'إضافة صورة للقسم';

  @override
  String get layoutChangeCategoryPhoto => 'تغيير صورة القسم';

  @override
  String get layoutImageTooLarge => 'يجب ألا يتجاوز حجم الصورة 10 ميغابايت.';

  @override
  String get layoutUploadPrompt => 'انقر أو اسحب الصورة لرفعها';

  @override
  String get layoutUploadHint => 'اختياري · JPG أو PNG بحجم أقصى 10 ميغابايت';

  @override
  String get layoutEnterDishName => 'أدخل اسم الطبق.';

  @override
  String get layoutSaveAndAddDish => 'حفظ وإضافة الطبق';

  @override
  String get layoutSaveDish => 'حفظ الطبق';

  @override
  String layoutSaveDishError(String error) {
    return 'تعذّر حفظ الطبق: $error';
  }

  @override
  String get catalogNewDiscount => 'خصم جديد';

  @override
  String catalogAllCategoriesCount(String count) {
    return 'جميع الفئات ($count)';
  }

  @override
  String get catalogSearchDishesHint => 'ابحث عن الأطباق...';

  @override
  String get catalogNoDishesHint =>
      'لا توجد أطباق بعد. أضف الأطباق من تخطيط القائمة، ثم طبّق الخصومات هنا.';

  @override
  String get catalogApplyDiscountPromo => 'تطبيق عرض خصم';

  @override
  String get catalogTargetCategory => 'الفئة المستهدفة';

  @override
  String get catalogAllCategories => 'جميع الفئات';

  @override
  String get catalogDiscountRate => 'نسبة الخصم (%)';

  @override
  String get catalogPromoLabel => 'اسم العرض / الوصف (اختياري)';

  @override
  String get catalogPromoLabelHint => 'مثال: عرض ساعة السعادة';

  @override
  String get catalogActivateImmediately => 'التفعيل فورًا';

  @override
  String get catalogActivateImmediatelyDesc =>
      'مزامنة فورية مع الطاولات النشطة وقائمة الطلبات الرقمية';

  @override
  String get catalogApplyDiscount => 'تطبيق الخصم';

  @override
  String catalogPercentOff(String percent) {
    return 'خصم $percent%';
  }

  @override
  String get catalogNoPromo => 'لا يوجد عرض';

  @override
  String get catalogDiscount => 'الخصم';

  @override
  String get catalogApply => 'تطبيق';

  @override
  String get catalogCompanyInfo => 'معلومات المقهى';

  @override
  String get catalogCafeName => 'اسم المقهى';

  @override
  String get catalogPublicMenuUrl =>
      'عنوان قائمة الزبائن (يُستخدم في رموز QR للطاولات)';

  @override
  String get catalogPublicMenuUrlHint => 'https://menu.your-cafe.ly';

  @override
  String get catalogChooseLogo => 'اختيار الشعار';

  @override
  String get catalogRemoveLogo => 'إزالة الشعار';

  @override
  String get catalogSaveCompany => 'حفظ معلومات المقهى';

  @override
  String get catalogAppearance => 'المظهر / ألوان السمة';

  @override
  String get catalogHeaderColor => 'لون الترويسة';

  @override
  String get catalogSidebarColor => 'لون الشريط الجانبي';

  @override
  String get catalogBackgroundColor => 'لون الخلفية';

  @override
  String get catalogButtonColor => 'لون الأزرار';

  @override
  String get catalogSaveColors => 'حفظ الألوان';

  @override
  String get appearanceQrMenu => 'قائمة QR';

  @override
  String get appearanceThemeColors => 'ألوان السمة';

  @override
  String get appearanceBottomBar => 'الشريط السفلي';

  @override
  String get appearanceDishCard => 'بطاقة الصنف';

  @override
  String get appearancePosCard => 'لون البطاقات';

  @override
  String get appearancePosPreview => 'معاينة نقطة البيع';

  @override
  String get appearanceQrPreview => 'معاينة قائمة QR';

  @override
  String get appearanceSavePos => 'حفظ ألوان نقطة البيع';

  @override
  String get appearanceSaveQr => 'حفظ ألوان قائمة QR';

  @override
  String get appearanceSaved => 'تم حفظ الألوان.';

  @override
  String get appearanceSaveFailed => 'تعذّر حفظ الألوان. حاول مرة أخرى.';

  @override
  String get appearanceSampleDish => 'كابتشينو';

  @override
  String get appearanceAllDishes => 'الكل';

  @override
  String get appearanceViewOrder => 'عرض الطلب';

  @override
  String get appearanceMenu => 'القائمة';

  @override
  String get appearanceTableBill => 'فاتورة الطاولة';

  @override
  String get appearanceContrastHint =>
      'تُعدّل بعض ألوان قائمة QR لتسهيل قراءة النص.';

  @override
  String get catalogResetColors => 'إعادة الضبط';

  @override
  String get catalogSystemLanguage => 'لغة النظام';

  @override
  String get catalogSystemLanguageDesc =>
      'اختر اللغة الافتراضية لبوابة الإدارة وقوائم العملاء الرقمية.';

  @override
  String get catalogEnglishUs => 'English (US)';

  @override
  String get catalogLangDefault => 'افتراضية';

  @override
  String get catalogLangRegional => 'إقليمية';

  @override
  String get catalogSaveLanguage => 'حفظ اللغة';

  @override
  String get catalogChangePassword => 'تغيير كلمة المرور';

  @override
  String get catalogCurrentPassword => 'كلمة المرور الحالية';

  @override
  String get catalogNewPassword => 'كلمة المرور الجديدة';

  @override
  String get catalogPasswordUpdated => 'تم تحديث كلمة المرور.';

  @override
  String get catalogUpdatePassword => 'تحديث كلمة المرور';

  @override
  String get catalogCashierStaffAccess => 'صلاحيات الكاشير والموظفين';

  @override
  String get catalogCashierNameHint => 'أدخل الاسم';

  @override
  String get catalogCashierName => 'الاسم';

  @override
  String get catalogStaffRoleLabel => 'الوظيفة';

  @override
  String get expensePaidTo => 'المدفوع إلى';

  @override
  String get staffRoleCashier => 'كاشير';

  @override
  String get staffRoleChef => 'طباخ';

  @override
  String get staffRoleServer => 'نادل';

  @override
  String get staffRoleCleaner => 'عامل نظافة';

  @override
  String get catalogCashierPinLabel => 'رمز PIN سري من 4 أرقام';

  @override
  String get staffUsesDevice => 'يستخدم جهازاً لوحياً/هاتفاً';

  @override
  String get staffUsesDeviceHint =>
      'يسجّل الدخول على جهاز النادل برمز PIN لأخذ الطلبات. لا يرى أي مبالغ.';

  @override
  String get staffDeviceTag => 'جهاز لوحي/هاتف';

  @override
  String get waiterWaitingForPayment => 'بانتظار الدفع';

  @override
  String get waiterClearTableBody =>
      'كل ما على هذه الطاولة مدفوع. هل تريد إخلاءها للزبائن التاليين؟';

  @override
  String get catalogSaveCashier => 'حفظ الموظف';

  @override
  String get cashierLanguage => 'اللغة';

  @override
  String get cashierRole => 'أمين الصندوق';

  @override
  String get cashierSoloCashier => 'أمين صندوق منفرد';

  @override
  String get cashierAssistanceCalls => 'طلبات المساعدة';

  @override
  String cashierCallsCount(String count) {
    return '$count طلبات';
  }

  @override
  String get cashierNeedsAttend => 'بحاجة إلى متابعة';

  @override
  String get cashierIncomingOrders => 'الطلبات الواردة';

  @override
  String cashierOrdersCount(String count) {
    return '$count طلبات';
  }

  @override
  String get cashierNeedsAccept => 'بانتظار القبول';

  @override
  String get cashierBillOutRequests => 'طلبات الفاتورة';

  @override
  String cashierCheckoutsCount(String count) {
    return '$count عمليات دفع';
  }

  @override
  String get cashierDueNow => 'مستحق الآن';

  @override
  String cashierFilterAllAlerts(String count) {
    return 'كل التنبيهات ($count)';
  }

  @override
  String cashierFilterCallStaff(String count) {
    return 'استدعاء الموظف ($count)';
  }

  @override
  String cashierFilterNewOrders(String count) {
    return 'طلبات جديدة ($count)';
  }

  @override
  String cashierFilterBillRequests(String count) {
    return 'طلبات الفاتورة ($count)';
  }

  @override
  String get cashierInstantAlerts => 'تنبيهات فورية';

  @override
  String get cashierBillRequest => 'طلب الفاتورة';

  @override
  String cashierItemsCount(String count) {
    return '$count أصناف';
  }

  @override
  String get cashierSettleBill => 'تسوية الفاتورة';

  @override
  String get cashierCallStaff => 'استدعاء الموظف';

  @override
  String get cashierAssistanceRequested => 'طُلبت المساعدة';

  @override
  String get cashierAttended => 'تمت المتابعة';

  @override
  String get cashierClearTable => 'إفراغ الطاولة';

  @override
  String cashierClearTableTitle(String number) {
    return 'إفراغ الطاولة $number؟';
  }

  @override
  String get cashierClearTableBody =>
      'سيتم إلغاء كل طلب على هذه الطاولة لم يُدفع بعد، وإفراغ سلتها وتحرير الطاولة. المبيعات المدفوعة لا تتأثر. هل أنت متأكد؟';

  @override
  String get cashierClearTableConfirm => 'نعم، أفرغ الطاولة';

  @override
  String get splitBill => 'تقسيم الفاتورة';

  @override
  String get splitHint =>
      'اختر ما يدفعه هذا الضيف الآن. يبقى الباقي مفتوحاً على الطاولة.';

  @override
  String get splitPaid => 'تم دفع جزء. يبقى الباقي مفتوحاً على الطاولة.';

  @override
  String get splitPickDishes => 'اختر صنفاً واحداً على الأقل للدفع الآن.';

  @override
  String get moveTable => 'نقل أو دمج الطاولة';

  @override
  String moveTableTitle(String number) {
    return 'نقل الطاولة $number إلى…';
  }

  @override
  String get moveTableFree => 'فارغة: تنتقل الفاتورة إليها';

  @override
  String get moveTableMerge => 'لديها فاتورة: تنضم الأصناف إليها';

  @override
  String moveTableMoved(String from, String to) {
    return 'نُقلت الطاولة $from إلى الطاولة $to';
  }

  @override
  String moveTableMerged(String from, String to) {
    return 'دُمجت الطاولة $from في الطاولة $to';
  }

  @override
  String get moveTableNothing => 'لا يوجد ما يُنقل من هذه الطاولة.';

  @override
  String get moveTableAcceptFirst =>
      'اقبل الطلب الجديد أولاً ثم ادمج الطاولات.';

  @override
  String get moveTablePickOther => 'اختر طاولة أخرى من هذا المقهى.';

  @override
  String cashierClearTableDone(String number) {
    return 'تم إفراغ الطاولة $number';
  }

  @override
  String get cashierNewOrder => 'طلب جديد';

  @override
  String get cashierAcceptOrder => 'قبول الطلب';

  @override
  String cashierTableShort(String number) {
    return 'T-$number';
  }

  @override
  String cashierTableNumber(String number) {
    return 'طاولة $number';
  }

  @override
  String cashierOrderNumber(String id) {
    return 'الطلب $id';
  }

  @override
  String orderRound(int round) {
    return 'الجولة $round';
  }

  @override
  String get cashierTotalToCharge => 'المبلغ المطلوب تحصيله';

  @override
  String cashierCustomerPay(String name) {
    return 'يريد الزبون الدفع: $name';
  }

  @override
  String cashierSettleCloseBill(String amount) {
    return 'تسوية وإغلاق الفاتورة ($amount)';
  }

  @override
  String get cashierAmount => 'المبلغ';

  @override
  String get cashierSubtotal => 'المجموع الفرعي';

  @override
  String get cashierApplyServiceCharge => 'تطبيق رسم الخدمة';

  @override
  String get cashierReadyToServe => 'جاهز للتقديم';

  @override
  String get cashierMarkServed => 'تم التقديم';

  @override
  String get cashierWaitingForBill => 'بانتظار الفاتورة';

  @override
  String get cashierPrintReceipt => 'طباعة الإيصال';

  @override
  String get cashierPrintChit => 'طباعة القسيمة';

  @override
  String get cashierSettled => 'مسوّاة';

  @override
  String cashierActiveTables(String active, String total) {
    return '$active / $total نشطة';
  }

  @override
  String cashierServiceCharge(String percent) {
    return 'رسم الخدمة ($percent%)';
  }

  @override
  String get cashierBillRequestedBadge => 'طلب الفاتورة';

  @override
  String get cashierDineIn => 'تناول في المطعم';

  @override
  String cashierElapsedMinutes(String minutes) {
    return '$minutes د';
  }

  @override
  String cashierOrderItemsCount(String count) {
    return 'أصناف الطلب ($count)';
  }

  @override
  String get cashierTotalPayable => 'الإجمالي المستحق الدفع';

  @override
  String get cashierActionUnavailable => 'هذا الإجراء غير متاح في هذا الصندوق.';

  @override
  String get cashierRefuse => 'رفض';

  @override
  String get cashierItemRefused => 'تمت إزالة الصنف وتمييزه كغير متاح';

  @override
  String cashierRefuseTitle(String dish) {
    return 'رفض $dish؟';
  }

  @override
  String get cashierRefuseMessage =>
      'ستتم إزالة الصنف من الطلب وتمييزه كغير متاح في القائمة.';

  @override
  String get receiptRefunded => 'مسترد';

  @override
  String get receiptNetPaid => 'صافي المدفوع';

  @override
  String get cashierCloseNext => 'التالي';

  @override
  String get cashierCloseBack => 'رجوع';

  @override
  String get cashierExpectedCash => 'المتوقع في الدرج';

  @override
  String get cashierCountedCash => 'المعدود';

  @override
  String get cashierDifferenceLabel => 'الفرق';

  @override
  String errAdminLocked(String minutes) {
    return 'محاولات خاطئة كثيرة. حاول مرة أخرى بعد $minutes دقيقة.';
  }

  @override
  String adminIdleSignedOut(String minutes) {
    return 'تم تسجيل الخروج بعد $minutes دقيقة دون استخدام.';
  }

  @override
  String get cashierWaitingCustomerConfirm =>
      'بانتظار تأكيد الطاولة للطلب المحدّث.';

  @override
  String get cashierSettleAnyway => 'تسوية على أي حال';

  @override
  String get cashierSettleAnywayMessage =>
      'لم يؤكد الزبون الطلب المحدّث. هل تريد التسوية على أي حال؟';

  @override
  String get cashierMarkUnavailable => 'تمييز كغير متاح';

  @override
  String get cashierMarkAvailable => 'إتاحة الصنف';

  @override
  String get cashierColStatus => 'الحالة';

  @override
  String get cashierColActions => 'إجراءات سريعة';

  @override
  String cashierAvgTicket(String amount) {
    return 'متوسط التذكرة $amount';
  }

  @override
  String cashierFloorAll(String count) {
    return 'الكل ($count)';
  }

  @override
  String cashierFloorOccupied(String count) {
    return 'مشغولة ($count)';
  }

  @override
  String cashierFloorBillDue(String count) {
    return 'فاتورة مستحقة ($count)';
  }

  @override
  String cashierFloorAvailable(String count) {
    return 'متاحة ($count)';
  }

  @override
  String get cashierStatusCleanReady => 'نظيفة وجاهزة';

  @override
  String get cashierStatusBillRequested => 'طُلبت الفاتورة';

  @override
  String get cashierStatusStaffCall => 'استدعاء موظف';

  @override
  String get cashierStatusDining => 'قيد تناول الطعام';

  @override
  String get cashierAvailable => 'متاحة';

  @override
  String get cashierTotalShiftGrossSales => 'إجمالي مبيعات الوردية';

  @override
  String get cashierSettledOrders => 'الإيصالات';

  @override
  String get cashierActivePendingBalance => 'الرصيد المعلّق الحالي';

  @override
  String get cashierColOrderTable => 'الإيصال والطاولة';

  @override
  String get cashierColTime => 'الوقت';

  @override
  String get cashierColAmount => 'المبلغ';

  @override
  String get cashierActualCashCounted => 'النقد الفعلي المعدود';

  @override
  String get cashierCloseRegister => 'إغلاق الصندوق / إنهاء الوردية';

  @override
  String cashierDifference(String amount) {
    return 'الفرق: $amount';
  }

  @override
  String get guestStatusReceived => 'تم الاستلام';

  @override
  String get guestStatusPreparing => 'قيد التحضير';

  @override
  String get guestStatusReady => 'جاهز';

  @override
  String get guestStatusServed => 'تم التقديم';

  @override
  String get guestPaid => 'مدفوع';

  @override
  String get guestTotalDue => 'الإجمالي المستحق';

  @override
  String get navCashierLog => 'سجل الكاشير والوردية';

  @override
  String get cashierLogScope =>
      'معاملاتك فقط. يمكن تصفيتها حسب الطاولة أو السفري.';

  @override
  String get salesAllShifts => 'كل الورديات';

  @override
  String get payTypesTitle => 'طرق الدفع';

  @override
  String get payTypesHint =>
      'يختار الزبون من الطرق المفعّلة. إيقاف طريقة لا يغيّر المبيعات السابقة.';

  @override
  String get payTypeNameEn => 'الاسم بالإنجليزية';

  @override
  String get payTypeNameAr => 'الاسم بالعربية';

  @override
  String get payTypeAdd => 'إضافة طريقة';

  @override
  String get cashierWaitingServed => 'بانتظار تعليم الطلب كمقدَّم';

  @override
  String get cashierSettleAnywayNotServed =>
      'لم يؤكد الزبون الطلب المعدّل، ولم يُعلَّم كمقدَّم. علّمه كمقدَّم قبل التسوية.';

  @override
  String payChanged(String oldName, String newName, String name, String time) {
    return 'تغيّرت طريقة الدفع من $oldName إلى $newName بواسطة $name في $time';
  }

  @override
  String get staffOpening => 'جاري الفتح...';

  @override
  String get guestRetry => 'حاول مرة أخرى';

  @override
  String get serviceTakeout => 'سفري';

  @override
  String payDeleteTitle(String name) {
    return 'حذف $name؟';
  }

  @override
  String get payDeleteMessage =>
      'المبيعات السابقة التي استخدمت هذه الطريقة ستبقى كما هي.';

  @override
  String get payTypeSave => 'حفظ';

  @override
  String get salesLoadMore => 'تحميل المزيد';

  @override
  String get cafeLocationRequire =>
      'اطلب من الضيوف أن يكونوا قرب المقهى ليتمكنوا من الطلب';

  @override
  String get cafeLocationUseCurrent => 'استخدم موقعي الحالي';

  @override
  String get cafeLocationLatitude => 'خط العرض';

  @override
  String get cafeLocationLongitude => 'خط الطول';

  @override
  String get cafeLocationRadius => 'النطاق (متر)';

  @override
  String get cafeLocationSave => 'حفظ الموقع';

  @override
  String get cafeLocationGpsNote =>
      'قد يخطئ GPS بمقدار 20 إلى 50 متراً داخل المباني.';

  @override
  String get cafeLocationNeedPoint =>
      'احفظ خط العرض وخط الطول قبل تفعيل هذا الخيار.';

  @override
  String get cafeLocationRadiusRange => 'النطاق يجب أن يكون بين 30 و 500 متر.';

  @override
  String get cafeLocationReadFailed => 'تعذر قراءة موقع هذا الجهاز.';

  @override
  String get cafeLocationSaveFailed => 'تعذر حفظ موقع المقهى.';

  @override
  String get cafeLocationSaved => 'تم حفظ موقع المقهى.';

  @override
  String get adminAutoPrintReceipt => 'طباعة الإيصال تلقائياً بعد الدفع';

  @override
  String get adminAutoPrintReceiptHint =>
      'يطبع عند تسوية طلب داخلي أو سفري: على طابعة الكاشير في هذا الجهاز إن اختيرت، وإلا (على الويب أو بدون طابعة) تفتح نافذة الطباعة.';

  @override
  String get receiptThankYou => 'شكراً لكم';

  @override
  String get receiptPrintFailed => 'تم حفظ البيع، لكن تعذرت طباعة الإيصال.';

  @override
  String get receiptReprintFailed =>
      'تعذرت طباعة الإيصال. تحقق من طابعة الكاشير في الإعدادات.';

  @override
  String get guestLocationRetry => 'إعادة المحاولة';

  @override
  String get cashierAddExpense => 'إضافة مصروف / صرف نقدي';

  @override
  String get cashierExpenseAmount => 'المبلغ';

  @override
  String get cashierExpenseDescription => 'الوصف';

  @override
  String get cashierExpenseAdd => 'إضافة';

  @override
  String get cashierExpenseInvalid =>
      'اختر من استلم المبلغ، وأدخل مبلغاً أكبر من صفر، واكتب وصف المصروف.';

  @override
  String get cashierExpenseSaved => 'تم تسجيل المصروف.';

  @override
  String get expenseType => 'النوع';

  @override
  String get expenseTypeCafe => 'مصروف المقهى';

  @override
  String get expenseTypeWithdrawal => 'سحب نقدي';

  @override
  String get expenseCategoriesTitle => 'فئات المصروفات';

  @override
  String get expenseCategoriesHint =>
      'يختار أمين الصندوق من الفئات المفعّلة عند تسجيل السحب. تبقى الأسماء ظاهرة على السجلات السابقة حتى بعد الحذف.';

  @override
  String get expenseCategoryDeleteMessage =>
      'ستبقى عمليات السحب السابقة التي استخدمت هذه الفئة تعرض اسمها.';

  @override
  String get expenseEdit => 'تعديل';

  @override
  String get expenseEdited => 'معدّل';

  @override
  String get expenseLogged => 'مسجّل';

  @override
  String get expenseOriginal => 'القيد الأصلي';

  @override
  String get expenseOriginalMissing => 'القيد الأصلي غير موجود على هذا الجهاز.';

  @override
  String get cashierExpenseNotEditable =>
      'يمكن تعديل المصروف من ورديتك المفتوحة فقط.';

  @override
  String get navWages => 'الأجور / المصروفات';

  @override
  String get navDashboard => 'لوحة المتابعة';

  @override
  String get summaryThisMonth => 'هذا الشهر';

  @override
  String get summarySelectedRange => 'النطاق المحدد';

  @override
  String get summaryToday => 'اليوم';

  @override
  String get summarySales => 'المبيعات';

  @override
  String get summaryExpenses => 'المصروفات';

  @override
  String get summaryNet => 'الصافي';

  @override
  String get expenseAllEmployees => 'كل الموظفين';

  @override
  String get expenseNoEmployee => 'بدون موظف';

  @override
  String get summaryWholeCafe => 'المقهى كله';

  @override
  String expenseFilterEmployee(String name) {
    return 'الموظف: $name';
  }

  @override
  String get dashboardRecentSales => 'آخر المبيعات';

  @override
  String get dashboardRecentExpenses => 'آخر المصروفات';

  @override
  String get dashboardViewAll => 'عرض الكل';

  @override
  String get expenseAllTypes => 'كل الأنواع';

  @override
  String get expenseColId => 'الرقم';

  @override
  String get expenseColWhen => 'التاريخ والوقت';

  @override
  String get expenseColCashier => 'الكاشير';

  @override
  String get expenseColType => 'النوع';

  @override
  String get expenseColDescription => 'الوصف';

  @override
  String get expenseColAmount => 'المبلغ';

  @override
  String get authSetupCode => 'رمز الإعداد';

  @override
  String get authSetupCodeHint => 'الرمز المقدَّم من المزوّد';

  @override
  String get authDeviceNotLinked =>
      'هذا الجهاز غير مرتبط بمقهى بعد. اطلب من المزوّد ربطه من أدوات المطوّر.';

  @override
  String get authSetupCodeInvalid => 'رمز الإعداد غير صالح لهذا المقهى.';

  @override
  String get adminDeleteTableBusy =>
      'هذه الطاولة عليها طلب مفتوح. أغلقه أو ألغه قبل حذف الطاولة.';

  @override
  String get adminRegenerateConfirmTitle => 'استبدال رمز QR؟';

  @override
  String get adminRegenerateConfirmMessage =>
      'رمز QR المطبوع لهذه الطاولة سيتوقف عن العمل. اطبع الرمز الجديد وضعه على الطاولة.';

  @override
  String get adminRegenerateAllConfirmMessage =>
      'جميع رموز QR المطبوعة لطاولاتك ستتوقف عن العمل. ستحتاج إلى طباعة الرموز الجديدة ووضعها كلها.';

  @override
  String get adminRegenerateConfirm => 'استبدال';

  @override
  String get catalogCurrentPasswordWrong => 'كلمة المرور الحالية غير صحيحة.';

  @override
  String get catalogDeleteCashierTitle => 'إزالة الكاشير؟';

  @override
  String catalogDeleteCashierMessage(String name) {
    return 'لن يتمكن $name من تسجيل الدخول بعد الآن. تبقى مبيعاته السابقة محفوظة في السجلات.';
  }

  @override
  String get catalogDeleteCashierConfirm => 'إزالة';

  @override
  String get guestOrderingPaused =>
      'الطلب متوقف حالياً لأن الكاشير غير متصل. يمكنك تصفح القائمة.';

  @override
  String offlineWaiting(int count) {
    return 'غير متصل — $count بانتظار الرفع';
  }

  @override
  String offlineUploading(int count) {
    return 'جارٍ رفع $count…';
  }

  @override
  String offlineNeedsReview(int count) {
    return 'تعذر رفع $count من العناصر المحفوظة';
  }

  @override
  String get offlineNoNumbers =>
      'لا توجد أرقام إيصالات محجوزة على هذا الجهاز. اتصل بالإنترنت مرة واحدة لمتابعة البيع دون اتصال.';

  @override
  String get offlineOnlyTakeout =>
      'أنت غير متصل. يمكنك حفظ طلبات الطاولات والتيك أواي السريع والمصروفات. دفع فواتير الطاولات يحتاج إلى اتصال.';

  @override
  String get offlinePendingNumber => 'قيد الانتظار';

  @override
  String get offlineUnassigned => 'دون اتصال (بلا كاشير بعد)';

  @override
  String get offlineCloseShiftNeedsConnection =>
      'بدأت هذه الوردية دون اتصال. يمكن إغلاقها بعد عودة الاتصال واستلام كاشير لها.';

  @override
  String get offlineStartTitle => 'لا يوجد اتصال بالإنترنت';

  @override
  String get offlineStartBody =>
      'يمكنك تسجيل طلبات الطاولات وبيع التيك أواي السريع وتسجيل المصروفات. يحفظها هذا الجهاز ويرفعها عند عودة الاتصال.';

  @override
  String get offlineStartButton => 'العمل دون اتصال';

  @override
  String get offlineNeverOnline =>
      'لم يتصل هذا الجهاز بالإنترنت من قبل، لذا لا توجد قائمة محفوظة. اتصل بالإنترنت مرة واحدة لاستخدام وضع عدم الاتصال.';

  @override
  String get offlineReconnectTitle => 'عاد الاتصال';

  @override
  String offlineReconnectBody(int count) {
    return 'تم إنشاء $count من الإيصالات والمصروفات دون اتصال. لأي كاشير تعود؟';
  }

  @override
  String get offlineReconnectPin => 'يدخل ذلك الكاشير رمزه السري لرفعها.';

  @override
  String get offlineReconnectButton => 'تعيين ورفع';

  @override
  String get offlineReconnectLater => 'لاحقاً';

  @override
  String get offlineReconnectBanner =>
      'عاد الاتصال. اختر الكاشير لإيصالات وضع عدم الاتصال لرفعها.';

  @override
  String offlineAssignBanner(int count) {
    return '$count من الإيصالات أُنشئت دون اتصال وليس لها كاشير بعد. اختر لمن تعود وسيتم رفعها.';
  }

  @override
  String get offlineAssignButton => 'اختر الكاشير';

  @override
  String offlineSaveFailed(String error) {
    return 'تعذر الحفظ على الجهاز ($error). لم يُسجَّل شيء، حاول مرة أخرى.';
  }

  @override
  String offlineSignInAgain(int count) {
    return 'سجّل الدخول مجدداً لرفع $count من العناصر المحفوظة. انتهت جلستك.';
  }

  @override
  String get offlineSessionExpired =>
      'انتهت جلسة تسجيل الدخول. سجّل الدخول مجدداً لمتابعة العمل والرفع.';

  @override
  String get adminRequireCashierOnline =>
      'إيقاف طلبات الزبائن عند عدم اتصال أي كاشير';

  @override
  String get adminRequireCashierOnlineHint =>
      'يبقى بإمكان الزبائن تصفح القائمة، لكن لا يمكنهم الطلب أو استدعاء الموظف أو طلب الفاتورة ما دام لا يوجد جهاز كاشير مسجَّل الدخول ومتصل. فعّل هذا الخيار بعد تحديث تطبيق كل الكاشيرات.';

  @override
  String get updateRequiredTitle => 'يجب تحديث البرنامج';

  @override
  String get updateRequiredBody =>
      'هذا الإصدار من البرنامج لم يعد مقبولاً. ثبّت التحديث لتتابع العمل.';

  @override
  String updateReady(String version) {
    return 'التحديث $version جاهز';
  }

  @override
  String get updateInstallNow => 'ثبّت الآن';

  @override
  String get updateInstalling => 'جارٍ فحص البيانات والتثبيت…';

  @override
  String get updateDownloading => 'جارٍ تنزيل تحديث…';

  @override
  String updateReadyAfterSignOut(String version) {
    return 'التحديث $version جاهز، ويُثبَّت من شاشة تسجيل الدخول.';
  }

  @override
  String get updateSafetyNote =>
      'قبل التثبيت تُطابَق كل المبيعات مع السيرفر وتُحفظ نسخة احتياطية من بيانات هذا الجهاز.';

  @override
  String get updateBlockSignedIn =>
      'سجّل الخروج أولاً. التحديث يُثبَّت من شاشة تسجيل الدخول.';

  @override
  String get updateBlockOffline =>
      'لا يوجد اتصال بالسيرفر، فلا يمكن مطابقة المبيعات. حاول مرة أخرى عند الاتصال.';

  @override
  String get updateBlockPending =>
      'توجد مبيعات لم تُرفع بعد. سجّل الدخول لتُرفع، ثم سجّل الخروج وحدّث.';

  @override
  String get updateBlockFailed =>
      'رفض السيرفر بعض المبيعات. راجعها قبل التحديث.';

  @override
  String get updateBlockServerMissing =>
      'تنقص السيرفرَ إيصالات أو مصاريف من هذا الجهاز، لذلك لم يُثبَّت التحديث.';

  @override
  String get updateBlockDownload =>
      'تعذّر تنزيل التحديث أو لم يجتز فحص الأمان. ستُعاد المحاولة.';

  @override
  String get updateBlockBackup =>
      'تعذّر حفظ نسخة احتياطية من بيانات هذا الجهاز، لذلك لم يُثبَّت التحديث.';

  @override
  String updateNoticeUpdated(String version) {
    return 'تم التحديث إلى $version. طُوبقت كل المبيعات مع السيرفر.';
  }

  @override
  String get updateNoticeNotInstalled =>
      'لم يُثبَّت التحديث. لم يتغيّر أي شيء.';

  @override
  String get updateNoticeMismatch =>
      'تم التحديث، لكن السيرفر وهذا الجهاز مختلفان في بعض المبيعات. تواصل مع الدعم قبل إغلاق المناوبة.';

  @override
  String updateBackupAt(String path) {
    return 'النسخة الاحتياطية: $path';
  }

  @override
  String get navLogOut => 'تسجيل الخروج';

  @override
  String get syncLiveTitle => 'مزامنة الصندوق المباشرة';

  @override
  String get syncOnline => 'متصل';

  @override
  String get syncOffline => 'غير متصل';

  @override
  String get cashierViewCart => 'عرض السلة';

  @override
  String cashierCartTitle(String table) {
    return 'سلة $table';
  }

  @override
  String get cashierConfirmPayment => 'تأكيد الدفع';

  @override
  String get cashierCustomerPayment => 'طريقة دفع الزبون';

  @override
  String get cashierChosenByCustomer => 'اختارها الزبون من الطاولة';

  @override
  String cashierChangedByCashier(String name) {
    return 'غيّرها الكاشير · الزبون اختار $name';
  }

  @override
  String get cashierChangeMethod => 'تغيير';

  @override
  String get cashierTapOrderHint => 'اضغط على طلب لترى ما طلبه الزبون.';

  @override
  String dishActiveCount(int active, int total) {
    return '$active من $total نشط';
  }

  @override
  String salesReceiptsTotal(int count, String total) {
    return '$count إيصال · $total';
  }

  @override
  String dashboardSettledReceipts(int count) {
    return '$count إيصال مدفوع';
  }

  @override
  String get dashboardExpensesCaption => 'الأجور والمشتريات والسحوبات';

  @override
  String get dashboardNetCaption => 'المبيعات ناقص المصروفات';

  @override
  String get dashboardSalesVsExpenses => 'المبيعات مقابل المصروفات';

  @override
  String dashboardChartBar(String day, String sales, String expenses) {
    return '$day: مبيعات $sales، مصروفات $expenses';
  }

  @override
  String get catalogActivePromos => 'العروض النشطة';

  @override
  String get catalogNoActivePromos => 'لا توجد عروض نشطة.';

  @override
  String get catalogRemovePromo => 'إزالة';

  @override
  String catalogEditDishDiscount(String dish) {
    return 'خصم $dish';
  }

  @override
  String get layoutNoCategorySelected => 'اختر فئة من اليسار لعرض أطباقها.';

  @override
  String get layoutRenameCategory => 'إعادة تسمية الفئة';

  @override
  String get layoutShowOnMenu => 'إظهار في القائمة';

  @override
  String get layoutMoveEarlier => 'نقل للأمام';

  @override
  String get layoutMoveLater => 'نقل للخلف';

  @override
  String get layoutEditDish => 'تعديل الطبق';

  @override
  String get layoutNewCategoryLabel => 'فئة جديدة';

  @override
  String get settingsOrderingTitle => 'الطلب عبر الإنترنت';

  @override
  String get cafeLocationRequireHint =>
      'يستطيع الضيوف خارج النطاق تصفح القائمة.';

  @override
  String get catalogCashierPinMasked => 'رمز ••••';

  @override
  String get commonRemove => 'إزالة';

  @override
  String get catalogLogoPlaceholder => 'الشعار';

  @override
  String get catalogPreviewButton => 'زر';

  @override
  String get commonEdit => 'تعديل';

  @override
  String get payTypeLabel => 'نوع الدفع';

  @override
  String get cashierCashOut => 'صرف نقدي';

  @override
  String get brandTagline => 'نقاط بيع وطلبات QR للمقاهي';

  @override
  String get adminSaveQrPng => 'حفظ صورة رمز QR';

  @override
  String get devPasswordTitle => 'كلمة مرور المطوّر';

  @override
  String get commonOk => 'موافق';

  @override
  String get errNotConfigured =>
      'التطبيق غير متصل بالخادم. تواصل مع مزوّد الخدمة.';

  @override
  String get errNetwork =>
      'تعذّر الوصول إلى الخادم. تحقّق من اتصال الإنترنت وحاول مجددًا.';

  @override
  String get errResetEmailFailed =>
      'تعذّر إرسال بريد إعادة التعيين. حاول بعد دقيقة.';

  @override
  String get errPasswordNotChanged => 'لم يتم تغيير كلمة المرور. حاول مجددًا.';

  @override
  String get authConfirmEmailFirst =>
      'أكّد الحساب من البريد الذي أرسلناه، ثم سجّل الدخول.';

  @override
  String get catalogPublicMenuUrlReadOnly =>
      'يضبطه المطوّر. رموز QR للطاولات تفتح هذا العنوان.';

  @override
  String get catalogPublicMenuUrlDefault =>
      'العنوان الافتراضي، إلى أن يضبط المطوّر عنواناً لهذا المقهى. رموز QR للطاولات تفتحه.';

  @override
  String get errGeneric => 'حدث خطأ. حاول مجددًا.';

  @override
  String get errSessionExpired => 'انتهت الجلسة. سجّل الدخول مجددًا.';

  @override
  String get errSignInAsCashier => 'سجّل الدخول كأمين صندوق أولًا.';

  @override
  String get errLineNotFound => 'هذا الطبق لم يعد في الطلب.';

  @override
  String get errCartEmpty => 'السلة فارغة.';

  @override
  String get errWaitingForPayment =>
      'بانتظار الدفع. يمكن إخلاء الطاولة بعد دفع الفاتورة.';

  @override
  String cashierNewOrderToast(String where) {
    return 'طلب جديد: $where';
  }

  @override
  String get tableOrderOpen => 'فتح الطاولة';

  @override
  String get tableOrderAddDishes => 'إضافة أطباق';

  @override
  String get tableOrderSend => 'إضافة إلى فاتورة الطاولة';

  @override
  String tableOrderSent(String table) {
    return 'أُضيفت إلى $table.';
  }

  @override
  String get tableOrderEmpty => 'اضغط على الأطباق لإضافتها إلى هذه الطاولة.';

  @override
  String tableOrderOnTab(String count, String total) {
    return 'على الفاتورة: $count صنف، $total';
  }

  @override
  String get tableOrderBack => 'العودة إلى الصالة';

  @override
  String get dishChoicesTitle => 'المكونات والإضافات';

  @override
  String get dishChoicesHint =>
      'يضغط الزبون على الطبق لتغييرها. زر + يضيف الطبق كما هو.';

  @override
  String get dishChoicesAdd => 'إضافة مكوّن أو إضافة';

  @override
  String get dishChoiceIngredient => 'مكوّن';

  @override
  String get dishChoiceTopping => 'إضافة';

  @override
  String get dishChoiceInByDefault => 'موجود في الطبق افتراضياً';

  @override
  String get dishChoiceNameAr => 'الاسم بالعربية';

  @override
  String get dishChoiceNameEn => 'الاسم بالإنجليزية';

  @override
  String get dishChoicePrice => 'السعر عند الإضافة (0 = مجاناً)';

  @override
  String get dishChoiceRemove => 'حذف';

  @override
  String get dishChoicesIngredients => 'المكونات';

  @override
  String get dishChoicesExtras => 'الإضافات';

  @override
  String get dishChoicesApply => 'تطبيق';

  @override
  String get dishChoicesTapLine => 'اضغط على السطر لتغيير مكوناته.';

  @override
  String dishChoiceWithout(String name) {
    return 'بدون $name';
  }

  @override
  String get dishChoicesHoldCard => 'اختيار المكونات والإضافات';

  @override
  String get voidSale => 'استرجاع البيع';

  @override
  String get voidSaleTitle => 'استرجاع هذا البيع بالكامل؟';

  @override
  String get voidSaleMessage =>
      'استخدم هذا عندما يغادر الزبون بعد الدفع. يبقى البيع في السجل بعلامة مسترد ولا يُحسب في المبيعات أو الدرج. أعد النقود بنفسك إن وُجدت.';

  @override
  String get voidReasonLabel => 'السبب';

  @override
  String get voidReasonHint => 'مثلاً: غادر الزبون، تأخر الطعام';

  @override
  String get voidConfirm => 'استرجاع البيع';

  @override
  String get voidSplitPartOnly => 'استرجاع هذا الجزء فقط';

  @override
  String get voidSplitPartOnlyHint =>
      'تبقى الأجزاء الأخرى مدفوعة، ويُحفظ السبب كملاحظة على الفاتورة.';

  @override
  String voidSplitWholeBill(int count) {
    return 'استرجاع الفاتورة كاملة ($count أجزاء)';
  }

  @override
  String splitPartLabel(int index, int count) {
    return 'فاتورة مقسّمة · جزء $index من $count';
  }

  @override
  String reissueAction(String number) {
    return 'إعادة الطلب $number';
  }

  @override
  String reissueBanner(String number) {
    return 'إعادة الطلب $number: الإيصال الجديد يحتفظ برقم الطلب نفسه.';
  }

  @override
  String get reissueNotAllowed => 'لا يمكن إعادة هذا البيع برقم الطلب نفسه.';

  @override
  String get voidDone => 'تم استرجاع البيع';

  @override
  String get voidStatus => 'مسترد';

  @override
  String voidReasonLine(String reason) {
    return 'سبب الاسترجاع: $reason';
  }

  @override
  String get voidNotAllowed =>
      'فقط الكاشير الذي سجّل هذا البيع يمكنه استرجاعه، وورديته مفتوحة.';

  @override
  String get voidAlreadyDone => 'هذا البيع مسترد بالفعل.';

  @override
  String get voidReasonRequired => 'اكتب سبب الاسترجاع.';

  @override
  String get voidWaitForSync =>
      'لم يصل هذا البيع إلى الخادم بعد. انتظر حتى تتم المزامنة ثم استرجعه.';

  @override
  String get refundItem => 'استرجاع صنف';

  @override
  String get refundTitle => 'استرجاع صنف؟';

  @override
  String get refundMessage =>
      'اختر الصنف وعدد ما أُعيد. هذا الجزء فقط لا يُحسب في المبيعات، ويخرج من الدرج إن كان البيع نقداً. أعد المال بنفسك.';

  @override
  String refundLeft(int qty) {
    return 'يمكن استرجاع $qty';
  }

  @override
  String refundAmount(String amount) {
    return 'المبلغ المسترجع: $amount';
  }

  @override
  String get refundConfirm => 'استرجاع';

  @override
  String get refundDone => 'تم الاسترجاع';

  @override
  String get refundNotAllowed =>
      'فقط الكاشير الذي أخذ هذا البيع يمكنه الاسترجاع، أثناء فتح ورديته.';

  @override
  String get refundTooMany => 'هذا أكثر مما تبقى للاسترجاع من هذا الصنف.';

  @override
  String get refundWaitForSync =>
      'لم يصل هذا البيع إلى الخادم بعد. انتظر حتى تتم المزامنة ثم استرجعه.';

  @override
  String refundedLine(int qty, String name, String amount, String reason) {
    return 'مسترجع $qty× $name: $amount ($reason)';
  }

  @override
  String reportRefunds(int count) {
    return 'المسترجعات ($count)';
  }

  @override
  String get navStock => 'المخزون';

  @override
  String get stockHelp =>
      'أوقف \"بدون حد\" واكتب الكمية المتبقية. كل بيع ينقص العدد، وعند 0 يصبح الطبق نافدًا.';

  @override
  String get stockNoLimit => 'بدون حد';

  @override
  String stockLeft(int count) {
    return 'متبقي $count';
  }

  @override
  String get stockSoldOut => 'نفد';

  @override
  String get stockQtyHint => 'الكمية';

  @override
  String get stockSave => 'حفظ';

  @override
  String get stockInvalid => 'اكتب رقمًا صحيحًا من 0 إلى 100000.';

  @override
  String stockSaved(String dish) {
    return 'تم حفظ مخزون $dish';
  }

  @override
  String get kitchensTitle => 'المطابخ';

  @override
  String get kitchensHint =>
      'أضف مطبخاً لكل مكان يطبخ (فرن البيتزا، الشواية، البار) وحدد الأقسام التي يحضّرها. كل مطبخ يستلم تذكرة بأطباقه فقط. أطباق الأقسام غير المحددة تذهب إلى المطبخ الأول.';

  @override
  String get kitchensAdd => 'إضافة مطبخ';

  @override
  String get kitchensAddTitle => 'مطبخ جديد';

  @override
  String get kitchensEditTitle => 'تعديل المطبخ';

  @override
  String get kitchensName => 'اسم المطبخ';

  @override
  String get kitchensCategories => 'الأقسام التي يحضّرها';

  @override
  String kitchensNowIn(String kitchen) {
    return 'الآن في $kitchen؛ التحديد ينقله إلى هنا';
  }

  @override
  String get kitchensPrinter => 'الطابعة على هذا الجهاز';

  @override
  String get kitchensPrinterMain => 'طابعة المطبخ الرئيسية';

  @override
  String kitchensPrintsOn(String printer) {
    return 'يطبع على: $printer';
  }

  @override
  String kitchensFirst(String name) {
    return '$name (الأول: يستلم الأقسام غير المحددة)';
  }

  @override
  String get kitchensNoCategories => 'لا توجد أقسام محددة';

  @override
  String get kitchensSave => 'حفظ';

  @override
  String kitchensDeleteTitle(String name) {
    return 'حذف $name؟';
  }

  @override
  String get kitchensDeleteMessage =>
      'تنتقل أقسامه إلى المطبخ الأول. التذاكر المطبوعة لا تتغير.';

  @override
  String get printersKitchensTitle => 'الطابعات والمطابخ';

  @override
  String get settingsScopeThisTill => 'هذا الجهاز · يُحفظ على هذا الجهاز فقط';

  @override
  String get settingsScopeWholeCafe =>
      'المقهى كله · نفس الإعداد على كل الأجهزة';

  @override
  String get printersTitle => 'الطابعات';

  @override
  String get printersHint =>
      'اختر طابعات هذا الجهاز. طابعة المطبخ تطبع كل طلب جديد للمطبخ: رقم الطلب والأطباق وعددها والإضافات، بدون أسعار. طابعة الكاشير تطبع الإيصالات بدون سؤال.';

  @override
  String get printersWindowsOnly =>
      'تُختار الطابعات على جهاز الكاشير (ويندوز). افتح هذه الإعدادات هناك.';

  @override
  String get printersRefresh => 'ابحث عن الطابعات مرة أخرى';

  @override
  String get printersKitchen => 'طابعة المطبخ';

  @override
  String get printersKitchenNone => 'لا شيء (بدون تذاكر مطبخ)';

  @override
  String get printersReceipt => 'طابعة الكاشير (الإيصالات)';

  @override
  String get cashDrawerSwitch => 'فتح درج النقود بعد البيع النقدي';

  @override
  String get cashDrawerHint =>
      'للدرج الموصول بطابعة الكاشير. يُفتح بعد كل بيع مدفوع نقداً، على هذا الجهاز فقط.';

  @override
  String get cashDrawerTest => 'افتح الدرج الآن';

  @override
  String get cashDrawerTestSent => 'تم إرسال أمر الفتح إلى طابعة الكاشير.';

  @override
  String get cashDrawerFailed =>
      'لم يُفتح درج النقود. تحقق من طابعة الكاشير، أو افتحه بمفتاحه.';

  @override
  String get printersReceiptNone => 'لا شيء (اسأل كل مرة)';

  @override
  String printersMissing(String name) {
    return '$name (غير متصلة)';
  }

  @override
  String get printersTestKitchen => 'اطبع تذكرة مطبخ تجريبية';

  @override
  String get printersTestSent => 'أُرسلت التذكرة التجريبية إلى طابعة المطبخ.';

  @override
  String get kitchenPrintFailed =>
      'لم تُطبع تذكرة المطبخ. تحقق من طابعة المطبخ في الإعدادات.';

  @override
  String kitchenPrintFailedAt(String kitchens) {
    return 'لم تُطبع تذكرة $kitchens. تحقق من طابعتها في الإعدادات.';
  }

  @override
  String get kitchenTicketTitle => 'المطبخ';

  @override
  String get kitchenTicketAdded => 'إضافة على الطلب';

  @override
  String get kitchensOnCashierPrinter =>
      'طابعة الكاشير (إيصال صغير يُسلَّم للمطبخ)';

  @override
  String kitchenChoiceNo(String name) {
    return 'بدون $name';
  }

  @override
  String kitchenChoiceAdd(String name) {
    return '+ إضافة $name';
  }

  @override
  String get kitchenTestDish => 'طبق تجريبي';

  @override
  String get printersLooking => 'جارٍ البحث عن الطابعات…';

  @override
  String get printersReceiptHint =>
      'اختر طابعة الكاشير لهذا الجهاز. تُطبع الإيصالات عليها بدون سؤال.';

  @override
  String get feedbackTitle => 'ملاحظات إلى مزوّد الخدمة';

  @override
  String get feedbackHint => 'وجدت مشكلة أو لديك فكرة؟ أخبرنا. نقرأ كل رسالة.';

  @override
  String get feedbackKindProblem => 'مشكلة';

  @override
  String get feedbackKindIdea => 'فكرة';

  @override
  String get feedbackKindQuestion => 'سؤال';

  @override
  String get feedbackKindOther => 'أخرى';

  @override
  String get feedbackMessageLabel => 'رسالتك';

  @override
  String get feedbackSend => 'إرسال';

  @override
  String get feedbackSent => 'شكراً، تم إرسال رسالتك.';

  @override
  String get feedbackEmpty => 'اكتب رسالة أولاً.';

  @override
  String get feedbackTooMany =>
      'وصلت إلى الحد الأقصى للرسائل اليوم. حاول مرة أخرى غداً.';

  @override
  String get feedbackFailed =>
      'تعذر إرسال رسالتك. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get expenseEmployee => 'الموظف (اختياري)';

  @override
  String get expenseEmployeeNone => 'بدون موظف';

  @override
  String get takeoutScreenTitle => 'شاشة السفري';

  @override
  String get takeoutLayoutSave => 'حفظ';

  @override
  String get takeoutLayoutSaved => 'تم حفظ شاشة السفري.';

  @override
  String get takeoutLayoutSaveFailed =>
      'تعذر حفظ شاشة السفري. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get takeoutLayoutClassic => 'الكلاسيكية';

  @override
  String get takeoutLayoutClassicHint =>
      'كل الأطباق معاً، مع شريط في الأعلى لتصفية الأصناف.';

  @override
  String get takeoutLayoutCards => 'بطاقات الأصناف';

  @override
  String get takeoutLayoutCardsHint =>
      'بطاقات بيضاء بصورة لكل صنف؛ اضغط على صنف لعرض أطباقه.';

  @override
  String get guestMenuDesignTitle => 'تصميم القائمة';

  @override
  String get guestMenuDesignHint =>
      'كيف يرى الزبائن القائمة بعد مسح رمز QR على الطاولة.';

  @override
  String get guestMenuDesignList => 'الافتراضي';

  @override
  String get guestMenuDesignListHint =>
      'طبق في كل سطر مع صورة صغيرة. مناسب حتى بدون صور.';

  @override
  String get guestMenuDesignGrid => 'شبكة الصور';

  @override
  String get guestMenuDesignGridHint =>
      'بطاقتان كبيرتان بالصور في كل سطر. الأفضل عندما تكون لأطباقك صور جيدة.';

  @override
  String get guestMenuDesignSaved => 'تم حفظ تصميم القائمة.';

  @override
  String get guestMenuDesignSaveFailed =>
      'تعذر حفظ تصميم القائمة. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get receiptSampleCashier => 'سارة';

  @override
  String get receiptSampleMethod => 'نقداً';

  @override
  String receiptCashierLine(String name) {
    return 'الكاشير: $name';
  }

  @override
  String get receiptEditorTitle => 'الإيصالات والمطبوعات';

  @override
  String get receiptEditorHint =>
      'شكل المطبوعات. كل معاينة تُرسم بنفس التصميم الذي يصل إلى الطابعة.';

  @override
  String get receiptShowCafeName => 'اسم المقهى على الإيصالات';

  @override
  String get receiptShowLogo => 'الشعار على الإيصالات';

  @override
  String get receiptNoLogo => 'لا يوجد شعار بعد: أضفه في معلومات المقهى.';

  @override
  String get receiptHeader => 'نص الرأس (تحت اسم المقهى)';

  @override
  String get receiptHeaderHint => 'العنوان، الهاتف…';

  @override
  String get receiptFooter => 'نص التذييل';

  @override
  String receiptFooterHint(String thanks) {
    return 'فارغ: «$thanks»';
  }

  @override
  String get receiptLinesTitle => 'الأسطر على الإيصال';

  @override
  String get receiptLineOrderNumber => 'رقم الطلب';

  @override
  String get receiptLineTable => 'الطاولة أو سفري';

  @override
  String get receiptLineDate => 'التاريخ والوقت';

  @override
  String get receiptLineCashier => 'اسم الكاشير';

  @override
  String get receiptLineChoices => 'خيارات الأطباق';

  @override
  String get receiptLineDiscount => 'الخصم';

  @override
  String get receiptLineService => 'رسوم الخدمة';

  @override
  String get receiptLineMethod => 'طريقة الدفع';

  @override
  String get receiptSave => 'حفظ إعدادات الإيصال';

  @override
  String get receiptSaved => 'تم حفظ إعدادات الإيصال.';

  @override
  String get receiptEditOpen => 'تعديل الإيصالات والمطبوعات';

  @override
  String get receiptPreviewYours => 'إيصالاتك (تتغير بالإعدادات)';

  @override
  String get receiptPreviewOthers => 'مطبوعات أخرى (تصميم ثابت)';

  @override
  String get receiptUnsaved => 'تغييرات غير محفوظة';

  @override
  String get receiptDiscardTitle => 'الإغلاق دون حفظ التغييرات؟';

  @override
  String get receiptKeepEditing => 'متابعة التعديل';

  @override
  String get receiptDiscard => 'إغلاق دون حفظ';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get receiptPaperTitle => 'عرض الورق لكل طابعة';

  @override
  String get receiptPaperNone =>
      'لم تُختر طابعة على هذا الجهاز بعد (الطابعات والمطابخ). حتى ذلك الحين تعرض المعاينة العرضين، وتفتح الطباعة نافذة الطباعة.';

  @override
  String get receiptPaperWeb =>
      'يُختار عرض الورق على جهاز الكاشير (ويندوز) بجانب طابعاته. هنا تعرض المعاينة العرضين، وتفتح الطباعة نافذة الطباعة.';

  @override
  String receiptPrinterOf(String role, String printer) {
    return '$role: $printer';
  }

  @override
  String receiptPaperMm(int mm) {
    return '$mm مم';
  }

  @override
  String get receiptPreviewTitle => 'معاينة';

  @override
  String get receiptPreviewReceipt => 'إيصال الكاشير';

  @override
  String get receiptPreviewTakeout => 'إيصال السفري';

  @override
  String get receiptPreviewKitchen => 'تذكرة المطبخ';

  @override
  String receiptPreviewKitchenOf(String kitchen) {
    return 'تذكرة: $kitchen';
  }

  @override
  String get receiptPreviewSalesLog => 'سجل المبيعات (A4)';

  @override
  String get receiptPreviewExpenses => 'المصروفات (A4)';

  @override
  String receiptPreviewPrinterWidth(int mm) {
    return 'كما يطبعها هذا الجهاز: ورق $mm مم.';
  }

  @override
  String get receiptPreviewBothWidths =>
      'لا توجد طابعة لهذه المطبوعة على هذا الجهاز، لذلك يظهر عرضا الورق.';

  @override
  String get receiptPreviewA4 =>
      'صفحة A4 كما يصنعها زر التصدير (بآخر الصفوف المحمّلة).';

  @override
  String receiptCsvColumns(String columns) {
    return 'تصدير CSV بلا تصميم. أعمدته: $columns';
  }

  @override
  String get receiptKitchenFixed =>
      'تذاكر المطبخ تعرض الأطباق والخيارات فقط، بدون أسعار. إعدادات الإيصال لا تغيّرها.';

  @override
  String get reportButton => 'طباعة تقرير';

  @override
  String get reportTitle => 'تقرير المبيعات';

  @override
  String reportPrintedAt(String when) {
    return 'طُبع $when';
  }

  @override
  String get reportEmpty => 'لا مبيعات ولا مصروفات في هذه الأيام.';

  @override
  String reportSales(int count) {
    return 'المبيعات ($count)';
  }

  @override
  String reportCountOf(String name, int count) {
    return '$name ($count)';
  }

  @override
  String get reportNoMethod => 'بدون طريقة دفع';

  @override
  String reportVoids(int count) {
    return 'المبيعات المستردة ($count)';
  }

  @override
  String get reportExpenses => 'المصروفات';

  @override
  String get reportByType => 'حسب النوع';

  @override
  String get reportByEmployee => 'حسب الموظف';

  @override
  String get reportNet => 'الصافي';

  @override
  String get reportBestSellers => 'الأكثر مبيعاً';

  @override
  String get reportSlowSellers => 'الأقل مبيعاً';

  @override
  String reportDishLine(int qty, String name) {
    return '$qty× $name';
  }

  @override
  String reportToday(String day) {
    return 'اليوم، $day';
  }

  @override
  String reportFromTo(String from, String to) {
    return 'من $from إلى $to';
  }

  @override
  String get reportPickDays =>
      'اختر اليومين، ويكون الأول قبل الأخير أو في نفس اليوم.';

  @override
  String reportTooLong(int days) {
    return 'يغطي التقرير $days يوماً على الأكثر.';
  }

  @override
  String reportFailed(String reason) {
    return 'تعذّر جلب المجاميع: $reason';
  }

  @override
  String get reportPrinted => 'أُرسل التقرير إلى طابعة الكاشير.';

  @override
  String get reportPrinterFailed =>
      'لم تطبع طابعة الكاشير التقرير. افحصها وحاول مرة أخرى.';

  @override
  String get reportRangeToday => 'اليوم';

  @override
  String get reportRangeMonth => 'شهر';

  @override
  String get reportRangeCustom => 'من – إلى';

  @override
  String get reportTripoliNote =>
      'الأيام بتوقيت طرابلس. المجاميع من الخادم (وعلى جهاز يعمل بدون إنترنت من مبيعاته المحفوظة)، لا من المبيعات المعروضة على الشاشة.';

  @override
  String reportGoesToPrinter(String printer, int mm) {
    return 'يُطبع على طابعة الكاشير في هذا الجهاز: $printer ($mm مم).';
  }

  @override
  String get reportGoesToPreview =>
      'لا توجد طابعة كاشير هنا (ويب، أو لم تُختر على هذا الجهاز): يُفتح التقرير في معاينة الطباعة.';

  @override
  String get reportWorking => 'جارٍ العمل…';

  @override
  String get reportPrint => 'طباعة';

  @override
  String get receiptPreviewReport => 'تقرير المبيعات';

  @override
  String get summaryNeedsServer =>
      'هذه المجاميع من الخادم، وتعذّر الوصول إليه. حاول مرة أخرى عند عودة الاتصال.';

  @override
  String get summaryCardsNote =>
      'البطاقات: مجاميع الخادم للتواريخ والنوع والموظف المختارة. مربع البحث يضيّق القائمة فقط.';

  @override
  String get filtersButton => 'تصفية';

  @override
  String filtersButtonActive(int count) {
    return 'تصفية ($count)';
  }

  @override
  String pdfTotalExclVoid(String amount) {
    return 'الإجمالي (بدون المستردة): $amount';
  }

  @override
  String waiterPairAsk(String name) {
    return 'يريد $name إرسال الطلبات إلى هذه الخزينة';
  }

  @override
  String get waiterAllow => 'سماح';

  @override
  String get waiterDeny => 'رفض';

  @override
  String waiterOrderBanner(String table, int count, String total) {
    return 'طلب نادل · $table · $count أصناف · $total';
  }

  @override
  String waiterOrderFrom(String name) {
    return 'من $name';
  }

  @override
  String get waiterAccept => 'قبول';

  @override
  String get waiterRefuse => 'رفض';

  @override
  String waiterAcceptTitle(String table) {
    return 'طلب نادل لـ $table';
  }

  @override
  String waiterOrderAccepted(String table) {
    return '$table: أُرسل إلى المطبخ.';
  }

  @override
  String get waiterPhones => 'هواتف النُدُل';

  @override
  String get waiterPhonesEmpty =>
      'لا توجد هواتف بعد. افتح تطبيق Tawla Waiter على هاتف متصل بنفس شبكة الواي فاي.';

  @override
  String get waiterPhoneRemove => 'إزالة';

  @override
  String waiterPhoneLastSeen(String time) {
    return 'آخر ظهور $time';
  }

  @override
  String get waiterClose => 'إغلاق';

  @override
  String get waiterSearching => 'جارٍ البحث عن الخزينة…';

  @override
  String get waiterSearchingHint =>
      'أبقِ الهاتف على واي فاي المقهى. يجب أن يكون الكاشير مسجّلاً على الخزينة.';

  @override
  String get waiterFoundTitle => 'اختر المقهى';

  @override
  String get waiterSearchAgain => 'ابحث مجدداً';

  @override
  String get waiterEnterAddress => 'اكتب عنوان الخزينة';

  @override
  String get waiterAddressHint => 'مثال: 192.168.1.20';

  @override
  String get waiterConnect => 'اتصال';

  @override
  String get waiterWaitingAllow => 'بانتظار سماح الكاشير لهذا الهاتف';

  @override
  String get waiterWaitingAllowHint =>
      'اطلب من الكاشير الضغط على «سماح» في الخزينة.';

  @override
  String get waiterDenied => 'لم يسمح الكاشير لهذا الهاتف.';

  @override
  String get waiterNoAnswer =>
      'لم تُجب الخزينة. تحقق من الواي فاي وحاول مجدداً.';

  @override
  String get waiterTryAgain => 'حاول مجدداً';

  @override
  String get waiterTables => 'الطاولات';

  @override
  String get waiterTableFree => 'متاحة';

  @override
  String get waiterTableDining => 'مشغولة';

  @override
  String get waiterTableBill => 'الحساب';

  @override
  String waiterTableWaiting(int count) {
    return '$count بالانتظار';
  }

  @override
  String waiterItems(int count) {
    return '$count أصناف';
  }

  @override
  String get waiterReconnecting => 'جارٍ إعادة الاتصال بالخزينة…';

  @override
  String get waiterAllCategories => 'الكل';

  @override
  String waiterReview(int count, String total) {
    return 'مراجعة $count أصناف · $total';
  }

  @override
  String waiterReviewTitle(String number) {
    return 'طاولة $number';
  }

  @override
  String get waiterSend => 'إرسال إلى الكاشير';

  @override
  String get waiterSentTitle => 'تم الإرسال';

  @override
  String get waiterSentBody => 'بانتظار قبول الكاشير.';

  @override
  String get waiterSoldOut => 'نفدت الكمية';

  @override
  String get waiterAdd => 'إضافة';

  @override
  String get waiterSendFailed => 'لم يُرسل. تحقق من الواي فاي وحاول مجدداً.';

  @override
  String get waiterUnavailable => 'بعض الأصناف لم تعد متاحة. تم تحديث القائمة.';

  @override
  String get serviceChargeTitle => 'رسوم الخدمة';

  @override
  String get serviceChargeHint =>
      'تُضاف إلى فواتير الطاولات. يمكن للكاشير إلغاؤها من الفاتورة. الطلبات الخارجية لا تدفعها.';

  @override
  String get serviceChargePercent => 'النسبة';

  @override
  String get serviceChargeSave => 'حفظ';

  @override
  String get serviceChargeSaved => 'تم حفظ رسوم الخدمة.';

  @override
  String get serviceChargeSaveFailed => 'لم يتم الحفظ. حاول مجدداً.';

  @override
  String serviceChargeInvalid(String max) {
    return 'أدخل نسبة من 0 إلى $max.';
  }

  @override
  String get waiterOrdersPaused =>
      'لا يوجد إنترنت لدى الكاشير. طلبات الطاولات متوقفة مؤقتاً، أبلغ الكاشير مباشرة.';

  @override
  String get waiterChangeCafe => 'تغيير الخزينة';

  @override
  String get waiterStatusPending => 'بالانتظار';

  @override
  String get waiterStatusAccepted => 'مقبول';

  @override
  String get waiterStatusRefused => 'مرفوض';

  @override
  String get waiterMyOrders => 'طلباتي';

  @override
  String get waiterSearchDish => 'ابحث عن صنف';

  @override
  String get waiterTotal => 'الإجمالي';

  @override
  String get waiterNoTables => 'لا توجد طاولات بعد. يضيفها المدير من الخزينة.';

  @override
  String get waiterYourName => 'اسمك (يظهر للكاشير)';

  @override
  String waiterAlertReady(String number) {
    return 'الطاولة $number: الطلب جاهز للتقديم';
  }

  @override
  String waiterAlertCall(String number) {
    return 'الطاولة $number تناديك';
  }

  @override
  String waiterAlertBill(String number) {
    return 'الطاولة $number تطلب الحساب';
  }

  @override
  String get waiterAlertGo => 'اضغط لفتح الطاولة';

  @override
  String get waiterSoundOn => 'الصوت يعمل';

  @override
  String get waiterSoundOff => 'الصوت متوقف';

  @override
  String get soundSettingsTitle => 'أصوات التنبيه';

  @override
  String get windowFullScreen => 'ملء الشاشة';

  @override
  String get windowExitFullScreen => 'الخروج من ملء الشاشة';

  @override
  String get soundSettingsAll => 'تشغيل أصوات التنبيه';

  @override
  String get soundSettingsOrders => 'الطلبات الجديدة';

  @override
  String get soundSettingsCalls => 'نداءات الزبائن';

  @override
  String get soundSettingsBills => 'طلبات الحساب';

  @override
  String get soundSettingsHint => 'تُحفظ على هذا الجهاز فقط.';

  @override
  String get waiterWatching =>
      'نراقب طاولاتك. سيصلك تنبيه عند جاهزية الطلب أو نداء الزبائن.';

  @override
  String waiterAlertMore(int count) {
    return '+$count أخرى';
  }

  @override
  String get cashierViewBill => 'عرض الفاتورة كاملة';

  @override
  String get salesAllStatuses => 'كل الحالات';

  @override
  String get cashierCashInDrawer => 'النقد في الدرج';

  @override
  String get dashboardRecentRefunds => 'أحدث المستردات';

  @override
  String get authRememberEmail => 'تذكّر بريدي الإلكتروني';

  @override
  String get settingsSoon => 'قريباً';

  @override
  String get settingsSoonHint => 'ميزة جديدة في الطريق';

  @override
  String get errPinsMismatch => 'الرمزان غير متطابقين.';

  @override
  String errWeakAdminPin(String min) {
    return 'استخدم $min أرقام على الأقل.';
  }

  @override
  String get authAdminPin => 'رمز المدير';

  @override
  String get authConfirmPin => 'تأكيد الرمز';

  @override
  String get authRepeatPin => 'اكتب الرمز مرة أخرى';

  @override
  String get authNewPin => 'الرمز الجديد';

  @override
  String authPinHint(String min) {
    return 'أرقام فقط، $min على الأقل';
  }

  @override
  String get authResetPinTitle => 'تعيين رمز جديد للمدير';

  @override
  String get authResetPinBody =>
      'فتح الإعداد إعادة تعيين الرمز لمرة واحدة. تبقى المبيعات والقائمة والإعدادات كما هي.';

  @override
  String get catalogChangePin => 'تغيير الرمز';

  @override
  String get catalogCurrentPin => 'الرمز الحالي';

  @override
  String get catalogUpdatePin => 'تحديث الرمز';

  @override
  String whatsNewTitle(String version) {
    return 'الجديد في $version';
  }

  @override
  String get whatsNewAdded => 'أُضيف';

  @override
  String get whatsNewFixed => 'أُصلح';

  @override
  String get whatsNewGotIt => 'حسناً';

  @override
  String get errBadAdminPin => 'الرمز غير صحيح.';

  @override
  String get devNeedsOnline =>
      'تعذر التحقق من كلمة مرور المطور. صِل هذا الجهاز بالإنترنت وحاول مرة أخرى.';

  @override
  String get devWrongPassword => 'كلمة مرور المطور غير صحيحة.';

  @override
  String get contactInfoTitle => 'التواصل والحسابات';

  @override
  String get contactInfoHint =>
      'تظهر أسفل قائمة الطلب بالـ QR. اترك الخانة فارغة لإخفائها.';

  @override
  String get contactPhone => 'الهاتف';

  @override
  String get contactWhatsapp => 'رقم واتساب (مع رمز الدولة، مثل 218…)';

  @override
  String get contactAddress => 'العنوان';

  @override
  String get contactMapUrl => 'رابط الخريطة (خرائط Google)';

  @override
  String get contactInstagram => 'إنستغرام';

  @override
  String get contactFacebook => 'فيسبوك';

  @override
  String get contactTiktok => 'تيك توك';

  @override
  String get contactSnapchat => 'سناب شات';

  @override
  String get contactSocialHint => 'اسم مستخدم مثل ‎@mycafe‎ أو الرابط كاملاً.';

  @override
  String get contactSave => 'حفظ بيانات التواصل';

  @override
  String get contactSaved => 'تم حفظ بيانات التواصل.';

  @override
  String get contactSaveFailed =>
      'تعذر حفظ بيانات التواصل. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get navCosts => 'المخزون والتكاليف';

  @override
  String get costsTabMaterials => 'المواد';

  @override
  String get costsTabCalculator => 'حاسبة التكلفة';

  @override
  String get costsMaterialsHelp =>
      'أضف ما تشتريه، ثم كل عملية شراء بتاريخها وما دفعته. كل بيع يُحسب بسعر وقته.';

  @override
  String get costsAddMaterial => 'إضافة مادة';

  @override
  String get costsEditMaterial => 'تعديل المادة';

  @override
  String get costsMaterialName => 'الاسم';

  @override
  String get costsPriceUnit => 'السعر لكل';

  @override
  String get costsPackCount => 'عدد العبوات';

  @override
  String get costsPackSize => 'حجم العبوة الواحدة';

  @override
  String get costsTotalPaid => 'المبلغ المدفوع';

  @override
  String costsReceived(String amount) {
    return 'المستلم $amount';
  }

  @override
  String costsPerUnit(String price, String unit) {
    return '$price لكل $unit';
  }

  @override
  String get costsNoPrice => 'بدون سعر';

  @override
  String get costsNoMaterials =>
      'لا توجد مواد بعد. أضف أول مادة، مثل البن أو الحليب.';

  @override
  String get costsSave => 'حفظ';

  @override
  String get costsSaved => 'تم الحفظ.';

  @override
  String get costsDeleteMaterialTitle => 'حذف المادة';

  @override
  String costsDeleteMaterialConfirm(String name) {
    return 'حذف $name؟ ستُزال أيضاً من كل الوصفات.';
  }

  @override
  String get costsInvalidNumber =>
      'أدخل رقماً صالحاً من غير فواصل آلاف. استخدم النقطة أو الفاصلة العشرية العربية لثلاث خانات عشرية.';

  @override
  String get costsPurchaseIncomplete =>
      'املأ كل حقول الشراء أو اتركها كلها فارغة.';

  @override
  String get costsNameRequired => 'أدخل اسماً.';

  @override
  String get costsDuplicateName => 'توجد مادة بهذا الاسم من قبل.';

  @override
  String get costsUnitG => 'غ';

  @override
  String get costsUnitKg => 'كغ';

  @override
  String get costsUnitMl => 'مل';

  @override
  String get costsUnitL => 'لتر';

  @override
  String get costsUnitPiece => 'قطعة';

  @override
  String get costsCalculatorHelp =>
      'اختر صنفاً وأضف المواد التي تستهلكها الحصة الواحدة. الكمية الدنيا والعليا اختياريتان.';

  @override
  String get costsPickDish => 'الصنف';

  @override
  String get costsNoDishes => 'أضف أصنافاً إلى القائمة أولاً.';

  @override
  String get costsAddToRecipe => 'إضافة مادة';

  @override
  String get costsEditLine => 'تعديل الكمية';

  @override
  String get costsMaterial => 'المادة';

  @override
  String get costsUnit => 'الوحدة';

  @override
  String get costsAmount => 'الكمية المعتادة';

  @override
  String get costsLow => 'الدنيا (اختياري)';

  @override
  String get costsHigh => 'العليا (اختياري)';

  @override
  String get costsAmountsOrder =>
      'يجب ألا تزيد الدنيا عن المعتادة، ولا المعتادة عن العليا.';

  @override
  String get costsNeedMaterialsFirst => 'أضف المواد من تبويب المواد أولاً.';

  @override
  String get costsAllMaterialsUsed => 'كل المواد موجودة في هذه الوصفة.';

  @override
  String costsPerServing(String amount) {
    return '$amount للحصة';
  }

  @override
  String get costsMaterialCost => 'تكلفة المواد';

  @override
  String get costsSellingPrice => 'سعر البيع';

  @override
  String get costsAmountLeft => 'المتبقي بعد المواد';

  @override
  String get costsComplete => 'مكتمل';

  @override
  String get costsIncomplete => 'غير مكتمل';

  @override
  String get costsIncompleteNote =>
      'المجاميع تشمل فقط الأسطر التي لها تكلفة. ما زال ناقصاً:';

  @override
  String get costsGapNoRecipe => 'لا توجد وصفة لهذا الصنف بعد.';

  @override
  String costsGapNoPrice(String name) {
    return '$name: لا يوجد سعر شراء';
  }

  @override
  String costsGapNoAmount(String name) {
    return '$name: لا توجد كمية للحصة';
  }

  @override
  String get costsGapNoMaterial => 'حُذفت مادة من هذه الوصفة';

  @override
  String costsGapUnitMismatch(String name) {
    return '$name: وحدة الوصفة لا تطابق وحدة المادة';
  }

  @override
  String get costsPriceBasis =>
      'الأسعار من آخر شراء لكل مادة. الأجور والإيجار والتكاليف الأخرى في تقرير الربح.';

  @override
  String get costsUnitInUse =>
      'لهذه المادة مشتريات أو هي في وصفة، فلا يمكن تحويلها بين الوزن والحجم والقطع.';

  @override
  String get costsTabMonthly => 'التكاليف الشهرية';

  @override
  String get costsTabReport => 'تقرير الربح';

  @override
  String get costsEstimatedNote => 'بعض الأسعار من شراء بتاريخ بعد هذا اليوم.';

  @override
  String costsLastBought(String date) {
    return 'آخر شراء $date';
  }

  @override
  String costsPurchaseCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count عملية شراء',
      few: '$count عمليات شراء',
      two: 'عمليتا شراء',
      one: 'عملية شراء واحدة',
    );
    return '$_temp0';
  }

  @override
  String get costsAddPurchase => 'إضافة شراء';

  @override
  String costsAddPurchaseOf(String name) {
    return 'إضافة شراء: $name';
  }

  @override
  String get costsEditPurchase => 'تعديل الشراء';

  @override
  String costsPurchasesOf(String name) {
    return 'المشتريات: $name';
  }

  @override
  String get costsNoPurchases =>
      'لا مشتريات بعد. أضف شراءً ليكون لهذه المادة سعر.';

  @override
  String get costsPurchaseDate => 'تاريخ الشراء';

  @override
  String get costsFirstPurchase => 'أول شراء (اختياري)';

  @override
  String get costsDeletePurchaseTitle => 'حذف الشراء';

  @override
  String get costsDeletePurchaseConfirm =>
      'حذف هذا الشراء؟ المبيعات بعده ستستخدم الشراء الذي قبله.';

  @override
  String get costsFixedHelp =>
      'الإيجار والكهرباء والأجور واشتراك طاولة وأي شيء تدفعه كل شهر من خارج الخزينة. لا تضف ما تدفعه من الخزينة: تلك المصروفات محسوبة في الأسفل.';

  @override
  String get costsAddFixed => 'إضافة تكلفة شهرية';

  @override
  String get costsEditFixed => 'تعديل التكلفة الشهرية';

  @override
  String get costsNoFixed => 'لا تكاليف شهرية بعد.';

  @override
  String get costsDeleteFixedTitle => 'حذف التكلفة الشهرية';

  @override
  String costsDeleteFixedConfirm(String name) {
    return 'حذف $name؟ ستُزال من كل أشهر تقرير الربح.';
  }

  @override
  String get costsFixedKind => 'النوع';

  @override
  String get costsFixedName => 'الاسم';

  @override
  String get costsMonthlyAmount => 'المبلغ كل شهر';

  @override
  String get costsFromMonth => 'من';

  @override
  String get costsUntilMonth => 'حتى';

  @override
  String get costsStillPaid => 'ما زالت تُدفع كل شهر';

  @override
  String costsFixedSince(String month) {
    return 'منذ $month';
  }

  @override
  String costsFixedBetween(String from, String to) {
    return '$from – $to';
  }

  @override
  String costsPerMonth(String amount) {
    return '$amount شهرياً';
  }

  @override
  String get costsChangeAmount => 'تغيير المبلغ';

  @override
  String costsChangeAmountOf(String name) {
    return 'تغيير المبلغ: $name';
  }

  @override
  String costsNowPaying(String amount) {
    return 'الآن: $amount شهرياً';
  }

  @override
  String get costsNewMonthlyAmount => 'المبلغ الجديد كل شهر';

  @override
  String get costsChangeAmountNote => 'الأشهر السابقة تبقى بالمبلغ القديم.';

  @override
  String get costsInvalidAmount =>
      'أدخل مبلغاً صفراً أو أكثر من غير فواصل آلاف. استخدم النقطة أو الفاصلة العشرية العربية لثلاث خانات عشرية.';

  @override
  String get costsEndsBeforeStart => 'لا يمكن أن يكون الشهر الأخير قبل الأول.';

  @override
  String get costsKindRent => 'إيجار';

  @override
  String get costsKindElectricity => 'كهرباء';

  @override
  String get costsKindWages => 'أجور';

  @override
  String get costsKindTawla => 'اشتراك طاولة';

  @override
  String get costsKindOther => 'أخرى';

  @override
  String get costsTillExpensesTitle => 'مصروفات الخزينة في تقرير الربح';

  @override
  String get costsTillExpensesHelp =>
      'أشّر فقط على مصاريف التشغيل. لو شريت مواد من الدرج، سجّلها تحت فئة مستقلة مثل «مشتريات المواد» وأزل تأشيرها هنا. المبلغ ينقص من الدرج، لكن الربح يخصم تكلفة المواد المستخدمة فقط. خلّي سحوبات المالك بدون تأشير.';

  @override
  String get costsSetupStockPurchases => 'جهّز فئة مشتريات المواد';

  @override
  String get costsNoExpenseTypes => 'لا أنواع مصروفات بعد.';

  @override
  String get costsReportHelp =>
      'المبيعات ناقص تكلفة المواد بسعر وقتها، ومصروفات الخزينة والتكاليف الشهرية. حتى 12 شهراً.';

  @override
  String get costsReportFrom => 'من';

  @override
  String get costsReportTo => 'إلى';

  @override
  String get costsReportRefresh => 'تحديث';

  @override
  String get costsReportFailed =>
      'تعذّر تحميل المبيعات لهذا التقرير. تحقق من الاتصال وحاول مجدداً.';

  @override
  String get costsReportByMonth => 'حسب الشهر';

  @override
  String get costsReportByItem => 'حسب الصنف';

  @override
  String get costsReportNoSales => 'لم يُبع أي صنف في هذه الأشهر.';

  @override
  String get costsReportSales => 'المبيعات';

  @override
  String get costsReportMaterials => 'المواد';

  @override
  String get costsReportTillCosts => 'مصروفات الخزينة';

  @override
  String get costsReportFixedCosts => 'التكاليف الشهرية';

  @override
  String get costsReportLeft => 'المتبقي';

  @override
  String get costsReportProfitEstimate => 'الربح التقديري';

  @override
  String get costsReportTotal => 'الإجمالي';

  @override
  String get costsReportMonth => 'الشهر';

  @override
  String get costsReportItemsSold => 'الأصناف المباعة';

  @override
  String get costsReportBreakEven => 'أصناف لتغطية التكاليف';

  @override
  String get costsReportItem => 'الصنف';

  @override
  String get costsReportSold => 'المباع';

  @override
  String get costsReportPriceEach => 'سعر الواحد';

  @override
  String get costsReportMaterialEach => 'مواد الواحد';

  @override
  String get costsReportShareEach => 'حصة التكاليف للواحد';

  @override
  String get costsReportFullCostEach => 'التكلفة الكاملة للواحد';

  @override
  String get costsReportLeftEach => 'المتبقي من الواحد';

  @override
  String get costsReportLeftTotal => 'المتبقي الكلي';

  @override
  String get costsReportIncompleteRecipe => 'الوصفة ينقصها سعر أو كمية.';

  @override
  String costsReportCoverage(String percent) {
    return 'الوصفات المكتملة الأسعار تغطي $percent من مبيعات الأصناف؛ الباقي يُحسب بالمواد التي لها سعر فقط.';
  }

  @override
  String costsReportNoRecipe(String names) {
    return 'بلا وصفة: $names.';
  }

  @override
  String costsReportIncomplete(String names) {
    return 'وصفة ينقصها سعر أو كمية: $names.';
  }

  @override
  String costsReportEstimated(String names) {
    return 'اشتُريت بعد بعض المبيعات، فيُستخدم أول شراء لما قبله: $names.';
  }

  @override
  String costsReportUnshared(String amount) {
    return '$amount من التكاليف في أشهر بلا مبيعات: داخلة في الإجماليات، وليست في حصة أي صنف.';
  }

  @override
  String get costsReportPartMonth =>
      'هذا الشهر لم ينتهِ: تكاليفه الشهرية محسوبة كاملة.';

  @override
  String get costsReportBasis =>
      'تُستخدم وصفات اليوم والكميات المعتادة لكل بيع. حصة الصنف من التكاليف = مصروفات الخزينة والتكاليف الشهرية لذلك الشهر موزعة حسب نصيب الصنف من مبيعات ذلك الشهر بالمال. الهدر غير محسوب.';

  @override
  String get costsWagesTitle => 'الأجور في تقرير الربح';

  @override
  String get costsWagesHelp =>
      'اختر من أين يأخذ تقرير الربح الأجور حتى تُحسب مرة واحدة. ينطبق الاختيار على كل أشهر الفترة التي تختارها في التقرير. لا يتغير نقد الدرج ولا الإيصالات ولا سجل الأجور.';

  @override
  String get costsWagesCategory => 'نوع مصروف الأجور في الكاشير';

  @override
  String get costsWagesCategoryGone =>
      'تم حذف نوع المصروف هذا. اختر النوع الذي يسجّل به الكاشير الأجور.';

  @override
  String get costsWagesAutomatic => 'تلقائي';

  @override
  String get costsWagesAutomaticHelp =>
      'يستخدم الأجور المسجّلة في الكاشير تحت نوع المصروف هذا. لا تُحسب بنود الأجور في التكاليف الشهرية في الربح.';

  @override
  String get costsWagesManual => 'يدوي';

  @override
  String get costsWagesManualHelp =>
      'يستخدم بنود الأجور التي تُدخلها في التكاليف الشهرية. لا يُحسب نوع مصروف الكاشير هذا في الربح.';

  @override
  String get costsWagesPickCategory =>
      'اختر نوع مصروف الأجور في الكاشير، ثم تلقائي أو يدوي. حتى ذلك الحين يعمل التقرير كما كان.';

  @override
  String get costsWagesNotChosen =>
      'لم يتم الاختيار بعد: يعمل التقرير كما كان.';

  @override
  String get costsWagesRange => 'ينطبق على كل أشهر فترة تقرير الربح.';

  @override
  String costsWagesSetByChoice(String source) {
    return 'يحدّده خيار الأجور: $source';
  }

  @override
  String costsReportWages(String source) {
    return 'الأجور: $source. ينطبق ذلك على كل أشهر هذه الفترة.';
  }

  @override
  String get costsReportWagesNotChosen =>
      'الأجور: لم يتم الاختيار بعد، لذا تُحسب مصروفات الأجور وبنود الأجور الشهرية معًا كما كان. اختر تلقائي أو يدوي في التكاليف الشهرية.';

  @override
  String get navPresto => 'بريستو';

  @override
  String prestoCutBadge(String percent) {
    return 'بريستو $percent%';
  }

  @override
  String get prestoTitle => 'توصيل بريستو';

  @override
  String get prestoHint =>
      'عند التشغيل يظهر للكاشير قسم بريستو بأسعار بريستو. مبيعات بريستو تدفعها بريستو ولا تدخل درج النقود. النسبة هي ما تأخذه بريستو، وكل بيع يحتفظ بالنسبة التي بيع بها.';

  @override
  String get prestoNotReady =>
      'بريستو يحتاج تحديث قاعدة البيانات أولاً. اطلب من البائع تطبيقه.';

  @override
  String get prestoPercent => 'نسبة بريستو';

  @override
  String get prestoSaved => 'تم حفظ بريستو.';

  @override
  String get prestoSaveFailed => 'لم يتم الحفظ. حاول مرة أخرى.';

  @override
  String prestoInvalid(String max) {
    return 'أدخل نسبة من 0 إلى $max.';
  }

  @override
  String get prestoPriceLabel => 'سعر بريستو';

  @override
  String get prestoPriceHint => 'فارغ: نفس السعر';

  @override
  String get prestoPriceInvalid => 'أدخل سعر بريستو أو اتركه فارغاً.';

  @override
  String prestoDashboardCaption(String total, String cut) {
    return 'المبيعات $total، أخذت بريستو $cut';
  }

  @override
  String get dashboardNetCaptionPresto =>
      'المبيعات ناقص المصروفات ونسبة بريستو';

  @override
  String reportPrestoSales(int count) {
    return 'مبيعات بريستو ($count)';
  }

  @override
  String get reportPrestoCut => 'نسبة بريستو';

  @override
  String get reportPrestoPayout => 'المستحق من بريستو';

  @override
  String get errPrestoOff => 'بريستو متوقف. يشغّله المدير من الإعدادات.';

  @override
  String get errPrestoSale =>
      'بيع بريستو تدفعه بريستو؛ لا يمكن تغيير طريقة دفعه.';

  @override
  String get costsTabDishes => 'الأطباق';

  @override
  String get costsLossPercent => 'نسبة الهدر %';

  @override
  String get costsLowAt => 'نبّه عند أقل من';

  @override
  String get costsLossHelp =>
      'نسبة الهدر تضيف قليلًا لكل بيع مقابل الانسكاب والتلف. تحت كمية التنبيه تظهر المادة بالأحمر.';

  @override
  String get costsStockNotCounted => 'المخزون غير محسوب';

  @override
  String costsStockLeft(String amount) {
    return 'متبقٍ $amount';
  }

  @override
  String get costsStockLow => 'منخفض';

  @override
  String costsLossShort(String percent) {
    return 'هدر $percent%';
  }

  @override
  String get costsCountStock => 'عدّ المخزون';

  @override
  String get costsStockHistory => 'سجل المخزون';

  @override
  String costsCountTitle(String name) {
    return 'عدّ $name';
  }

  @override
  String get costsCountHelp =>
      'زِن أو عُدّ الموجود الآن واكتبه. البيع والشراء يكملان من هذه الكمية.';

  @override
  String costsCountExpected(String stock) {
    return 'المتوقع في التطبيق: $stock';
  }

  @override
  String get costsCountAmount => 'الكمية الموجودة الآن';

  @override
  String get costsStockStop => 'إيقاف العدّ';

  @override
  String get costsStockStopped => 'لم يعد مخزون هذه المادة محسوبًا.';

  @override
  String get costsCountMatches => 'تم العدّ. الكمية مطابقة لما توقعه التطبيق.';

  @override
  String costsCountDifference(
    String expected,
    String counted,
    String gap,
    String direction,
  ) {
    String _temp0 = intl.Intl.selectLogic(direction, {
      'less': 'أقل',
      'other': 'أكثر',
    });
    return 'المتوقع $expected، المعدود $counted: $_temp0 بـ $gap.';
  }

  @override
  String costsMovesTitle(String name) {
    return '$name: سجل المخزون';
  }

  @override
  String get costsNoMoves =>
      'لا توجد تغييرات في المخزون بعد. عُدّ المادة للبدء.';

  @override
  String get costsMoveSale => 'بيع';

  @override
  String get costsMoveSplit => 'تقسيم فاتورة (مُرجَع)';

  @override
  String get costsMovePurchase => 'شراء';

  @override
  String get costsMoveCount => 'عدّ';

  @override
  String costsLossSuggestion(String suggested, String current) {
    return 'عدّاتك تقترح هدرًا بنسبة $suggested% (الآن $current%).';
  }

  @override
  String get costsLossUse => 'استخدمها';
}
