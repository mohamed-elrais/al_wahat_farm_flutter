import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

/// The translations for Arabic (`ar`).
class AppLocalizationsAr extends AppLocalizations {
  AppLocalizationsAr([String locale = 'ar']) : super(locale);

  @override
  String get appTitle => 'عمليات مزرعة الواحة';

  @override
  String get brandName => 'الواحة';

  @override
  String get navHome => 'الرئيسية';

  @override
  String get navMap => 'الخريطة';

  @override
  String get navScan => 'مسح';

  @override
  String get navTasks => 'المهام';

  @override
  String get navMore => 'المزيد';

  @override
  String get notifications => 'الإشعارات';

  @override
  String get commonRetry => 'إعادة المحاولة';

  @override
  String get commonCancel => 'إلغاء';

  @override
  String get commonSave => 'حفظ';

  @override
  String get commonClose => 'إغلاق';

  @override
  String get commonBack => 'رجوع';

  @override
  String get commonLoading => 'جارٍ التحميل…';

  @override
  String get commonAll => 'الكل';

  @override
  String get commonClear => 'مسح';

  @override
  String get commonApply => 'تطبيق';

  @override
  String routeUnavailable(String path) {
    return 'المسار غير متاح: $path';
  }

  @override
  String get routeUnavailableHome => 'الذهاب إلى الرئيسية';

  @override
  String get commonCamera => 'الكاميرا';

  @override
  String get commonGallery => 'المعرض';

  @override
  String get commonRemove => 'إزالة';

  @override
  String get offlineBanner => 'غير متصل · عرض بيانات المزرعة والمهام المخزّنة';

  @override
  String get offlineBannerSemantics => 'أنت غير متصل. يتم عرض بيانات المزرعة والمهام المخزّنة.';

  @override
  String get languageLabel => 'اللغة';

  @override
  String get languageSystem => 'الإعداد الافتراضي للنظام';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get loginWelcomeTitle => 'مرحبًا بك في\nالواحة.';

  @override
  String get loginEyebrow => 'عمليات المزرعة';

  @override
  String get loginSignInTitle => 'تسجيل الدخول';

  @override
  String get loginSignInSubtitle => 'استخدم حساب عمليات المزرعة الخاص بك.';

  @override
  String get loginEmailLabel => 'البريد الإلكتروني';

  @override
  String get loginPasswordLabel => 'كلمة المرور';

  @override
  String get loginSignInButton => 'تسجيل الدخول';

  @override
  String get loginNotConfigured => 'لم يتم إعداد Supabase. شغّل التطبيق باستخدام --dart-define-from-file=config.json.';

  @override
  String get loginInvalidEmail => 'أدخل عنوان بريد إلكتروني صالحًا';

  @override
  String get loginInvalidPassword => 'كلمة المرور مطلوبة';

  @override
  String get loginFailed => 'تعذّر تسجيل الدخول. تحقق من اتصالك.';

  @override
  String homeDateEyebrow(String weekday, String date) {
    return '$weekday · $date';
  }

  @override
  String get homeHeroTitle => 'مزرعتك.\nشجرةً شجرة.';

  @override
  String get homeHeroLede => 'عمليات ميدانية قائمة على كل شجرة ومنطقة ري مُدرجة على الخريطة.';

  @override
  String get homeScanTreeQr => 'مسح رمز QR للشجرة';

  @override
  String get homeLiveMapData => 'بيانات الخريطة المباشرة';

  @override
  String get homeFarmOverview => 'نظرة عامة على مزرعة الواحة';

  @override
  String get homeMappedTrees => 'الأشجار المُدرجة على الخريطة';

  @override
  String get homeSections => 'الأقسام';

  @override
  String get homeIrrigationZones => 'مناطق الري';

  @override
  String get homePlantingPits => 'حفر الزراعة';

  @override
  String get homeOpenMap => 'فتح خريطة الإحداثيات';

  @override
  String get homeTodaysTasks => 'مهام اليوم';

  @override
  String get homeNoTasksToday => 'لا توجد مهام مجدولة لهذا اليوم.';

  @override
  String get homeViewAllTasks => 'عرض جميع المهام';

  @override
  String get homeWorkspaceUnavailable => 'مساحة عمل المهام غير متاحة.';

  @override
  String get moreEyebrow => 'الحساب والمزامنة';

  @override
  String get moreTitle => 'المزيد';

  @override
  String get moreFarmMember => 'عضو المزرعة';

  @override
  String get moreRoleResolves => 'يُحدَّد الدور من عضوية المزرعة النشطة';

  @override
  String moreSignedInAs(String name) {
    return 'تم تسجيل الدخول باسم $name';
  }

  @override
  String get syncOnline => 'متصل';

  @override
  String get syncOffline => 'غير متصل';

  @override
  String get syncOnlineSubtitle => 'متصل · بيانات المزرعة محدّثة';

  @override
  String get syncOfflineSubtitle => 'غير متصل · عرض بيانات المزرعة والمهام المخزّنة';

  @override
  String get syncStatusOnlineSemantics => 'حالة المزامنة: متصل';

  @override
  String get syncStatusOfflineSemantics => 'حالة المزامنة: غير متصل';

  @override
  String get syncDefaultSubtitle => 'تُحدَّث بيانات المزرعة عند الاتصال بالإنترنت';

  @override
  String get logout => 'تسجيل الخروج';

  @override
  String get logoutUnsentTitle => 'تغييرات لم تُرفع بعد';

  @override
  String logoutUnsentBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يوجد $count تغيير على هذا الجهاز لم يُرفع بعد.',
      many: 'يوجد $count تغييرًا على هذا الجهاز لم يُرفع بعد.',
      few: 'يوجد $count تغييرات على هذا الجهاز لم تُرفع بعد.',
      two: 'يوجد تغييران على هذا الجهاز لم يُرفعا بعد.',
      one: 'يوجد تغيير واحد على هذا الجهاز لم يُرفع بعد.',
    );
    return '$_temp0 تسجيل الخروج يحذفها. اتصل بالإنترنت وانتظر حتى تتم مزامنتها أولًا.';
  }

  @override
  String get logoutAnyway => 'تسجيل الخروج على أي حال';

  @override
  String get syncTitle => 'المزامنة';

  @override
  String get syncStatusAllSynced => 'تمت مزامنة جميع التغييرات';

  @override
  String syncStatusPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count تغييرات بانتظار المزامنة',
      one: 'تغيير واحد بانتظار المزامنة',
    );
    return '$_temp0';
  }

  @override
  String syncStatusFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'فشلت مزامنة $count تغييرات',
      one: 'فشلت مزامنة تغيير واحد',
    );
    return '$_temp0';
  }

  @override
  String get syncSyncing => 'جارٍ المزامنة…';

  @override
  String get syncNow => 'المزامنة الآن';

  @override
  String get syncRetryFailed => 'إعادة محاولة التغييرات الفاشلة';

  @override
  String get syncPendingBadge => 'بانتظار المزامنة';

  @override
  String get syncReviewFailed => 'مراجعة التغييرات الفاشلة';

  @override
  String get failedOpsEyebrow => 'المزامنة';

  @override
  String get failedOpsTitle => 'التغييرات الفاشلة';

  @override
  String get failedOpsIntro => 'تعذّرت مزامنة هذه التغييرات مع المزرعة. أعد المحاولة، أو تجاهل ما لم تعد بحاجة إليه.';

  @override
  String get failedOpsUnavailable => 'المزامنة غير متاحة حالياً.';

  @override
  String get failedOpsEmptyTitle => 'لا توجد تغييرات فاشلة';

  @override
  String get failedOpsEmptyMessage => 'تمت مزامنة كل شيء أو أنه لا يزال بانتظار المزامنة.';

  @override
  String get failedOpsRetryAll => 'إعادة محاولة الكل';

  @override
  String get failedOpsRetry => 'إعادة المحاولة';

  @override
  String get failedOpsDiscard => 'تجاهل';

  @override
  String get failedOpsDiscardConfirmTitle => 'تجاهل هذا التغيير؟';

  @override
  String get failedOpsDiscardConfirmMessage => 'سيُحذف هذا التغيير ولن يُرسل إلى المزرعة. لا يمكن التراجع عن ذلك.';

  @override
  String get failedOpsKindStartTask => 'بدء المهمة';

  @override
  String get failedOpsKindCompleteTask => 'إكمال المهمة';

  @override
  String get failedOpsKindSetAssignments => 'تحديث الإسنادات';

  @override
  String get failedOpsKindAddTaskPhoto => 'صورة إثبات المهمة';

  @override
  String get failedOpsKindCreateTask => 'إنشاء مهمة';

  @override
  String get failedOpsKindReportIssue => 'الإبلاغ عن مشكلة شجرة';

  @override
  String get failedOpsKindReviewTask => 'قرار المراجعة';

  @override
  String get gateAccessUnavailableTitle => 'الوصول إلى المزرعة غير متاح';

  @override
  String get gateProfileMissing => 'لم يتم إعداد ملف حسابك الشخصي.';

  @override
  String get gateProfileInactive => 'حسابك غير نشط.';

  @override
  String get gateNoMembership => 'لم يتم تعيين عضوية تشغيلية نشطة في المزرعة.';

  @override
  String get gateLoadFailedTitle => 'تعذّر تحميل صلاحية الوصول إلى المزرعة';

  @override
  String get gateLoadFailedMessage => 'تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get hierarchyFailedTitle => 'تعذّر تحميل بيانات المزرعة';

  @override
  String get hierarchyFailedMessage => 'تحقق من اتصالك ومن صلاحية وصولك إلى المزرعة، ثم حاول مرة أخرى.';

  @override
  String get roleOwner => 'المالك';

  @override
  String get roleAgriculturalEngineer => 'مهندس زراعي';

  @override
  String get roleWorker => 'عامل';

  @override
  String get roleAccountant => 'محاسب';

  @override
  String get roleObserverOwner => 'مالك (مشاهدة فقط)';

  @override
  String get taskStatusDraft => 'مسودة';

  @override
  String get taskStatusAssigned => 'مُسندة';

  @override
  String get taskStatusInProgress => 'قيد التنفيذ';

  @override
  String get taskStatusCompleted => 'مكتملة';

  @override
  String get taskStatusNeedsReview => 'بحاجة إلى مراجعة';

  @override
  String get taskStatusApproved => 'معتمدة';

  @override
  String get taskStatusReturned => 'مُعادة';

  @override
  String get taskStatusCancelled => 'ملغاة';

  @override
  String get taskTypeIrrigation => 'الري';

  @override
  String get taskTypeFertilization => 'التسميد';

  @override
  String get taskTypeHarmfulWeedControl => 'مكافحة الأعشاب الضارة';

  @override
  String get taskTypePestControl => 'مكافحة الحشرات';

  @override
  String get taskTypeDiseaseControl => 'مكافحة الأمراض الفطرية';

  @override
  String get taskTypeDripperMaintenance => 'صيانة النقّاطات';

  @override
  String get taskTypeTreeInspection => 'فحص الأشجار';

  @override
  String get taskTypeEngineerReview => 'مراجعة المهندس الزراعي';

  @override
  String get taskTypeGeneral => 'عمل ميداني عام';

  @override
  String get priorityLow => 'منخفضة';

  @override
  String get priorityMedium => 'متوسطة';

  @override
  String get priorityHigh => 'عالية';

  @override
  String get priorityUrgent => 'عاجلة';

  @override
  String get activityCreated => 'تم إنشاء المهمة';

  @override
  String get activityAssigned => 'تم تحديث الإسنادات';

  @override
  String get activityUnassigned => 'تم مسح الإسنادات';

  @override
  String get activityStarted => 'بدأ العمل';

  @override
  String get activityCompleted => 'اكتمل العمل';

  @override
  String get activityFlaggedForReview => 'أُرسلت لمراجعة المهندس الزراعي';

  @override
  String get activityReviewedApproved => 'تم اعتماد العمل';

  @override
  String get activityReviewedReturned => 'أُعيدت للتصحيح';

  @override
  String get activityCommented => 'تمت إضافة تعليق';

  @override
  String get activityCancelled => 'تم إلغاء المهمة';

  @override
  String get activityPhotoAdded => 'تمت إضافة دليل';

  @override
  String get photoTypeBefore => 'قبل العمل';

  @override
  String get photoTypeAfter => 'بعد العمل';

  @override
  String get photoTypeEvidence => 'دليل';

  @override
  String get photoTypeIssue => 'مشكلة';

  @override
  String get photoTypeReview => 'مراجعة';

  @override
  String get issueTypeInsufficientIrrigation => 'ري غير كافٍ';

  @override
  String get issueTypeExcessIrrigation => 'مياه زائدة';

  @override
  String get issueTypeDripperProblem => 'مشكلة في النقّاط';

  @override
  String get issueTypeHarmfulWeed => 'أعشاب ضارة';

  @override
  String get issueTypePestOrDisease => 'آفة أو مرض';

  @override
  String get issueTypeTreeDamage => 'تلف في الشجرة';

  @override
  String get issueTypePalmWeevil => 'سوسة النخيل';

  @override
  String get issueTypeDwarfism => 'تقزّم';

  @override
  String get issueTypeYellowLeaves => 'اصفرار الأوراق';

  @override
  String get issueTypeOther => 'أخرى';

  @override
  String get reviewDecisionApproved => 'معتمدة';

  @override
  String get reviewDecisionReturned => 'أُعيدت للتصحيح';

  @override
  String get reviewDecisionFollowUp => 'تتطلب متابعة';

  @override
  String get reviewActionApprove => 'اعتماد';

  @override
  String get reviewActionReturn => 'إعادة للتصحيح';

  @override
  String get reviewActionFollowUp => 'طلب متابعة';

  @override
  String get tasksEyebrow => 'عمليات المزرعة';

  @override
  String get tasksTitle => 'مهام المزرعة';

  @override
  String get tasksCreate => 'إنشاء';

  @override
  String get tasksFilterToday => 'اليوم';

  @override
  String tasksFilterAll(int count) {
    return 'الكل ($count)';
  }

  @override
  String get tasksViewList => 'القائمة';

  @override
  String get tasksViewCalendar => 'التقويم';

  @override
  String get tasksCalendarPreviousMonth => 'الشهر السابق';

  @override
  String get tasksCalendarNextMonth => 'الشهر التالي';

  @override
  String get tasksCalendarToday => 'اليوم';

  @override
  String tasksCalendarTasksForDate(String date) {
    return 'مهام $date';
  }

  @override
  String tasksCalendarTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة',
      many: '$count مهمة',
      few: '$count مهام',
      two: 'مهمتان',
      one: 'مهمة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get tasksCalendarNoTasksTitle => 'لا توجد مهام في هذا التاريخ';

  @override
  String get tasksCalendarNoTasksManager => 'اختر تاريخًا آخر أو أنشئ مهمة جديدة.';

  @override
  String get tasksCalendarNoTasksWorker => 'اختر تاريخًا آخر لعرض المهام المسندة إليك.';

  @override
  String get tasksCalendarNoTasksObserver => 'اختر تاريخًا آخر.';

  @override
  String get tasksLoadingTitle => 'جارٍ تحميل مهام المزرعة';

  @override
  String get tasksLoadingMessage => 'جارٍ التحقق من قائمة مهامك المصفّاة حسب دورك…';

  @override
  String get tasksLoadFailedTitle => 'تعذّر تحميل المهام';

  @override
  String get tasksFailureDefault => 'تعذّر تحميل مهام المزرعة. تحقق من اتصالك وحاول مرة أخرى.';

  @override
  String get tasksEmptyTodayTitle => 'لا توجد مهام مجدولة اليوم';

  @override
  String get tasksEmptyAllTitle => 'لا توجد مهام مرئية';

  @override
  String get tasksEmptyManager => 'أنشئ مهمة، أو اختر يومًا أو تصفية أخرى.';

  @override
  String get tasksEmptyWorker => 'تظهر هنا فقط المهام النشطة المُسندة إليك.';

  @override
  String get tasksEmptyObserver => 'اختر يومًا أو تصفية أخرى.';

  @override
  String get reviewQueueEntryTitle => 'قائمة انتظار المراجعة';

  @override
  String get reviewQueueEntryNone => 'لا توجد مهام بانتظار المراجعة';

  @override
  String reviewQueueEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهام بانتظار المراجعة',
      one: 'مهمة واحدة بانتظار المراجعة',
    );
    return '$_temp0';
  }

  @override
  String targetTree(String code) {
    return 'الشجرة $code';
  }

  @override
  String get targetTreeGeneric => 'شجرة';

  @override
  String targetZone(String code) {
    return 'المنطقة $code';
  }

  @override
  String get targetZoneGeneric => 'منطقة ري';

  @override
  String targetSection(String code) {
    return 'القسم $code';
  }

  @override
  String get targetSectionGeneric => 'قسم من المزرعة';

  @override
  String get targetWholeFarm => 'المزرعة بأكملها';

  @override
  String get scheduleNotScheduled => 'غير مجدولة';

  @override
  String scheduleDue(String value) {
    return 'الاستحقاق $value';
  }

  @override
  String get taskDetailEyebrow => 'تفاصيل المهمة';

  @override
  String get backToTasks => 'العودة إلى المهام';

  @override
  String get detailType => 'النوع';

  @override
  String get detailTarget => 'المكان';

  @override
  String get detailSchedule => 'الموعد';

  @override
  String get detailPriority => 'الأولوية';

  @override
  String get detailPlannedDuration => 'المدة المخطط لها';

  @override
  String durationMinutes(int minutes) {
    return '$minutes دقيقة';
  }

  @override
  String get detailDescription => 'الوصف';

  @override
  String get detailInstructions => 'التعليمات';

  @override
  String get assignmentsTitle => 'الإسنادات';

  @override
  String get editAction => 'تعديل';

  @override
  String get noActiveAssignees => 'لا يوجد مكلّفون نشطون.';

  @override
  String assignedAt(String value) {
    return 'تم الإسناد $value';
  }

  @override
  String get assignedFarmMember => 'عضو المزرعة المُكلّف';

  @override
  String get actionsTitle => 'الإجراءات';

  @override
  String get startTask => 'بدء المهمة';

  @override
  String get completeAction => 'إكمال';

  @override
  String get addEvidence => 'إضافة دليل';

  @override
  String evidenceCount(int count) {
    return 'الأدلة ($count)';
  }

  @override
  String get noEvidence => 'لم يتم تسجيل أي دليل للمهمة.';

  @override
  String get activityTitle => 'النشاط';

  @override
  String get noActivity => 'لا يوجد نشاط مرئي للمهمة.';

  @override
  String get editAssignments => 'تعديل الإسنادات';

  @override
  String get noOperationalMembers => 'لا يوجد أعضاء تشغيليون نشطون متاحون.';

  @override
  String get saveAssignments => 'حفظ الإسنادات';

  @override
  String get completeTaskTitle => 'إكمال المهمة';

  @override
  String get completionNote => 'ملاحظة الإكمال';

  @override
  String get sendForReview => 'إرسال لمراجعة المهندس الزراعي';

  @override
  String get optionalCompletionEvidence => 'دليل إكمال اختياري';

  @override
  String selectedFile(String file) {
    return 'المحدد: $file';
  }

  @override
  String get evidenceTypeLabel => 'نوع الدليل';

  @override
  String get evidenceCaptionLabel => 'تعليق الدليل';

  @override
  String get confirmCompletion => 'تأكيد الإكمال';

  @override
  String get addTaskEvidenceTitle => 'إضافة دليل للمهمة';

  @override
  String get choosePhotoToContinue => 'اختر صورة للمتابعة.';

  @override
  String get captionLabel => 'التعليق';

  @override
  String get saveEvidence => 'حفظ الدليل';

  @override
  String get unableToLoadTask => 'تعذّر تحميل هذه المهمة.';

  @override
  String get taskWorkspaceUnavailable => 'مساحة عمل المهام غير متاحة.';

  @override
  String get stageReady => 'جاهز';

  @override
  String get stageStarting => 'جارٍ بدء المهمة…';

  @override
  String get stageAssigning => 'جارٍ حفظ الإسنادات…';

  @override
  String get stagePickingEvidence => 'جارٍ تجهيز الدليل…';

  @override
  String get stageUploadingEvidence => 'جارٍ رفع الدليل الخاص…';

  @override
  String get stageRegisteringEvidence => 'جارٍ تسجيل الدليل…';

  @override
  String get stageCompleting => 'جارٍ إكمال المهمة…';

  @override
  String get msgTaskStarted => 'بدأت المهمة.';

  @override
  String get msgAssignmentsUpdated => 'تم تحديث الإسنادات.';

  @override
  String get msgTaskEvidenceSaved => 'تم حفظ دليل المهمة.';

  @override
  String get msgEvidenceQueuedOffline => 'تم حفظ الدليل دون اتصال. سيُرفع عند عودة الاتصال بالإنترنت.';

  @override
  String get msgTaskCompleted => 'اكتملت المهمة.';

  @override
  String get msgTaskCompletedReview => 'اكتملت المهمة وأُرسلت لمراجعة المهندس الزراعي.';

  @override
  String get errTaskStart => 'تعذّر بدء المهمة.';

  @override
  String get errAssignmentsUpdate => 'تعذّر تحديث الإسنادات.';

  @override
  String get errEvidencePrepare => 'تعذّر تجهيز صورة الدليل تلك.';

  @override
  String get errEvidenceRegister => 'لم يتم تأكيد تسجيل الدليل. يمكنك إعادة المحاولة بأمان.';

  @override
  String get errTaskComplete => 'تعذّر إكمال المهمة.';

  @override
  String get errCompletionUnconfirmed => 'تم حفظ الدليل، لكن لم يتم تأكيد إكمال المهمة. أعد محاولة الإكمال دون الرفع مرة أخرى.';

  @override
  String get createEyebrow => 'التخطيط للعمل الميداني';

  @override
  String get createTitle => 'إنشاء مهمة';

  @override
  String get taskTitleField => 'عنوان المهمة *';

  @override
  String get enterTaskTitle => 'أدخل عنوانًا للمهمة';

  @override
  String get taskTypeField => 'نوع المهمة';

  @override
  String get descriptionField => 'الوصف';

  @override
  String get workerInstructionsField => 'تعليمات العامل';

  @override
  String get targetTitle => 'الهدف';

  @override
  String get scopeField => 'النطاق';

  @override
  String get scopeWholeFarm => 'المزرعة بأكملها';

  @override
  String get scopeSection => 'قسم';

  @override
  String get scopeZone => 'منطقة ري';

  @override
  String get scopeTree => 'شجرة';

  @override
  String get scheduleTitle => 'الجدولة';

  @override
  String get scheduledDate => 'التاريخ المجدول';

  @override
  String get startTimeLabel => 'وقت البدء';

  @override
  String get dueDateLabel => 'تاريخ الاستحقاق';

  @override
  String get dueTimeLabel => 'وقت الاستحقاق';

  @override
  String get plannedDurationField => 'المدة المخطط لها (بالدقائق)';

  @override
  String get enterPositiveMinutes => 'أدخل عددًا موجبًا من الدقائق';

  @override
  String get priorityField => 'الأولوية';

  @override
  String get requireEngineerReview => 'طلب مراجعة المهندس الزراعي';

  @override
  String get membersLoadFailed => 'تعذّر تحميل أعضاء المزرعة القابلين للإسناد.';

  @override
  String get creatingTask => 'جارٍ الإنشاء…';

  @override
  String get createTaskButton => 'إنشاء مهمة';

  @override
  String get chooseTargetSnack => 'اختر هدفًا لهذه المهمة.';

  @override
  String get chooseTargetValidator => 'اختر هدفًا';

  @override
  String get addAnotherTarget => 'أضف هدفًا آخر';

  @override
  String get createUnavailableRole => 'لا يسمح دورك في المزرعة بإنشاء المهام أو إسنادها.';

  @override
  String get viewOnlyMessage => 'حسابك يتيح مشاهدة المزرعة دون تعديلها.';

  @override
  String get createUnavailableWorkspace => 'مساحة عمل مهام المزرعة غير جاهزة.';

  @override
  String get msgTaskCreated => 'تم إنشاء المهمة وإسنادها.';

  @override
  String get msgTaskCreatedOffline => 'تم حفظ المهمة دون اتصال. سيتم إنشاؤها في المزرعة عند عودة الاتصال بالإنترنت.';

  @override
  String get errTaskCreate => 'تعذّر إنشاء المهمة.';

  @override
  String get taskPendingSyncBadge => 'بانتظار المزامنة';

  @override
  String get taskPendingSyncOpen => 'تُفتح هذه المهمة بعد مزامنتها مع المزرعة.';

  @override
  String get reviewTaskEyebrow => 'مراجعة المهمة';

  @override
  String get reviewQueueEyebrow => 'مراجعة المهندس الزراعي';

  @override
  String get reviewQueueTitle => 'قائمة انتظار المراجعة';

  @override
  String reviewQueuePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهام بانتظار القرار.',
      one: 'مهمة واحدة بانتظار القرار.',
    );
    return '$_temp0';
  }

  @override
  String get reviewQueueLoadingTitle => 'جارٍ تحميل قائمة انتظار المراجعة';

  @override
  String get reviewQueueLoadingMessage => 'جارٍ التحقق من المهام المحوّلة لمراجعة المهندس الزراعي…';

  @override
  String get reviewQueueFailedTitle => 'تعذّر تحميل قائمة الانتظار';

  @override
  String get reviewQueueEmptyTitle => 'لا توجد مهام قيد الانتظار';

  @override
  String get reviewQueueEmptyMessage => 'سيظهر هنا العمل المكتمل المُرسل للمراجعة.';

  @override
  String get reviewQueueUnavailableTitle => 'مساحة عمل المراجعة غير متاحة';

  @override
  String get reviewQueueUnavailableMessage => 'أعد فتح التطبيق لاستعادة قائمة انتظار مراجعة المزرعة.';

  @override
  String get reviewDeniedTitle => 'المراجعات مقيّدة';

  @override
  String get reviewDeniedMessage => 'يمكن للمالك أو المهندس الزراعي فقط مراجعة العمل المكتمل.';

  @override
  String get backToReviewQueue => 'العودة إلى قائمة انتظار المراجعة';

  @override
  String get reviewLinkedIssue => 'مرتبطة ببلاغ عن مشكلة في شجرة.';

  @override
  String get reviewCompleted => 'مكتملة';

  @override
  String get decisionTitle => 'القرار';

  @override
  String get decisionNotAwaiting => 'هذه المهمة ليست بانتظار قرار مراجعة.';

  @override
  String get decisionPrompt => 'سجّل نتيجة مراجعة المهندس الزراعي لهذا العمل.';

  @override
  String get reviewNotesLabel => 'ملاحظات المراجعة';

  @override
  String get reviewNotesHint => 'اشرح القرار للمكلّف.';

  @override
  String get optionalReviewPhoto => 'صورة مراجعة اختيارية';

  @override
  String reviewHistory(int count) {
    return 'سجل المراجعات ($count)';
  }

  @override
  String get noReviews => 'لم يتم تسجيل أي قرارات مراجعة بعد.';

  @override
  String get reviewWorkspaceUnavailable => 'مساحة عمل المراجعة غير متاحة.';

  @override
  String get unableToLoadReview => 'تعذّر تحميل هذه المراجعة.';

  @override
  String confirmDecision(String action) {
    return 'تأكيد $action';
  }

  @override
  String get reviewStagePickingPhoto => 'جارٍ تجهيز الصورة…';

  @override
  String get reviewStageUploadingPhoto => 'جارٍ رفع الصورة الخاصة…';

  @override
  String get reviewStageSubmitting => 'جارٍ تسجيل القرار…';

  @override
  String msgReviewRecorded(String decision) {
    return 'تم تسجيل المراجعة: $decision.';
  }

  @override
  String get msgReviewRecordedOffline => 'تم حفظ المراجعة دون اتصال. سيتم تسجيلها في المزرعة عند عودة الاتصال بالإنترنت.';

  @override
  String get errReviewPhotoUnconfirmed => 'تم رفع صورة المراجعة، لكن لم يتم تأكيد القرار. أعد المحاولة دون الرفع مرة أخرى.';

  @override
  String get errReviewRecord => 'تعذّر تسجيل قرار المراجعة.';

  @override
  String get errReviewPhotoPrepare => 'تعذّر تجهيز صورة المراجعة تلك.';

  @override
  String get reportIssueTitle => 'الإبلاغ عن مشكلة في شجرة';

  @override
  String issueSectionRow(String section, String row, String tree) {
    return 'القسم $section · الصف $row / الشجرة $tree';
  }

  @override
  String get issueTypeLabel => 'نوع المشكلة';

  @override
  String get issueSeverityLabel => 'الخطورة';

  @override
  String get issueObservationLabel => 'ملاحظة (اختياري)';

  @override
  String issueKibPrepared(int kib) {
    return 'تم تجهيز $kib ك.ب';
  }

  @override
  String get issueRemovePhoto => 'إزالة الصورة';

  @override
  String get reportIssueButton => 'الإبلاغ عن مشكلة';

  @override
  String get issueReportedButton => 'تم الإبلاغ عن المشكلة';

  @override
  String get issueRetryPhoto => 'إعادة محاولة الصورة';

  @override
  String get issueUnavailable => 'هذه الشجرة غير متاحة للإبلاغ عن مشكلة.';

  @override
  String get issueStagePreparingPhoto => 'جارٍ تجهيز الصورة…';

  @override
  String get issueStageReporting => 'جارٍ إنشاء المشكلة ومهمة المراجعة…';

  @override
  String get issueStageUploadingPhoto => 'جارٍ رفع الدليل الخاص…';

  @override
  String get issueStageRegisteringPhoto => 'جارٍ تسجيل الدليل…';

  @override
  String get issueErrPhotoPrepare => 'تعذّر تجهيز تلك الصورة.';

  @override
  String get issueMsgReported => 'تم الإبلاغ عن المشكلة وإنشاء مهمة مراجعة للمهندس الزراعي.';

  @override
  String get issueMsgConfirmedExisting => 'تم تأكيد المشكلة النشطة الحالية دون تغيير درجة خطورتها.';

  @override
  String get issueMsgReportedOffline => 'تم حفظ المشكلة دون اتصال. سيتم الإبلاغ عنها إلى المزرعة عند عودة الاتصال بالإنترنت.';

  @override
  String get issueErrReport => 'تعذّر الإبلاغ عن المشكلة. تحقق من اتصالك.';

  @override
  String get issueMsgReportedWithPhoto => 'تم حفظ المشكلة ومهمة المراجعة ودليل الصورة.';

  @override
  String get issueMsgConfirmedExistingWithPhoto => 'تم تأكيد المشكلة النشطة الحالية مع دليل صورة دون تغيير درجة خطورتها.';

  @override
  String get issueErrPartialPrefix => 'تم حفظ المشكلة ومهمة المراجعة، لكن لم يتم تأكيد تسجيل الصورة. ';

  @override
  String get issueMsgRetryPhoto => 'يمكنك إعادة محاولة رفع الصورة بأمان.';

  @override
  String get selectedTree => 'الشجرة المحددة';

  @override
  String get scheduleEndsOnRequired => 'ينتهي في (مطلوب)';

  @override
  String get scheduleEndRequiredMessage => 'اختر تاريخ النهاية — الجداول تحتاج إليه';

  @override
  String scheduleRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ينفذ $count مرة',
      few: 'ينفذ $count مرات',
      two: 'ينفذ مرتين',
      one: 'ينفذ مرة واحدة',
      zero: 'لا تنفيذات ضمن التواريخ المحددة',
    );
    return '$_temp0';
  }

  @override
  String scheduleTotalRequired(String quantity, String unit) {
    return 'الإجمالي للجدول كاملاً: $quantity $unit';
  }

  @override
  String scheduleAvailableStock(String quantity, String unit) {
    return 'المتوفر الآن: $quantity $unit';
  }

  @override
  String scheduleRemainingAfter(String quantity, String unit) {
    return 'المتبقي بعد الجدول: $quantity $unit';
  }

  @override
  String scheduleShortage(String quantity, String unit) {
    return 'العجز: $quantity $unit';
  }

  @override
  String get scheduleGroupingTitle => 'طريقة إنشاء المهام';

  @override
  String get scheduleGroupingSeparate => 'مهام منفصلة';

  @override
  String get scheduleGroupingSeparateHint => 'مهمة لكل هدف في كل تاريخ تنفيذ.';

  @override
  String get scheduleGroupingCombined => 'مهمة واحدة مجمعة';

  @override
  String get scheduleGroupingCombinedHint => 'مهمة واحدة تضم كل الأهداف المحددة في كل تاريخ تنفيذ.';

  @override
  String get scheduleReviewTitle => 'مراجعة قبل الإنشاء';

  @override
  String scheduleReviewTargets(int count, String labels) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count هدفاً',
      few: '$count أهداف',
      two: 'هدفان',
      one: 'هدف واحد',
    );
    return '$_temp0: $labels';
  }

  @override
  String scheduleTasksTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'ستُنشأ $count مهمة إجمالاً',
      few: 'ستُنشأ $count مهام إجمالاً',
      two: 'ستُنشأ مهمتان إجمالاً',
      one: 'ستُنشأ مهمة واحدة إجمالاً',
    );
    return '$_temp0';
  }

  @override
  String get scheduleExecutionDates => 'تواريخ التنفيذ';

  @override
  String scheduleMoreDates(int count) {
    return '+$count أخرى';
  }

  @override
  String get scheduleReviewNoProduct => 'بدون منتج';

  @override
  String get commonNotSet => 'غير محدد';

  @override
  String get photoLoadFailed => 'تعذر تحميل هذه الصورة. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get mapFullScreen => 'ملء الشاشة';

  @override
  String get mapChooseSection => 'اختر قسمًا';

  @override
  String get mapShowWholeFarm => 'عرض المزرعة كلها';

  @override
  String get mapColorBy => 'تلوين الأشجار حسب';

  @override
  String get mapColorByZone => 'منطقة الري';

  @override
  String get mapColorByValve => 'محبس الخط الرئيسي';

  @override
  String get mapColorBySection => 'القسم';

  @override
  String get mapColorByHealth => 'صحة الشجرة';

  @override
  String get mapColorByGrade => 'التقييم';

  @override
  String get treeGrade => 'التقييم';

  @override
  String get treeGradeVeryWeak => 'ضعيفة جدًا';

  @override
  String get treeGradeWeak => 'ضعيفة';

  @override
  String get treeGradeAverage => 'متوسطة';

  @override
  String get treeGradeGood => 'جيدة';

  @override
  String get treeGradeExcellent => 'ممتازة';

  @override
  String get treeGradeNone => 'غير مقيّمة';

  @override
  String treeGradeSetOn(String date) {
    return 'قُيّمت في $date';
  }

  @override
  String get treeGradeChoose => 'اختر التقييم';

  @override
  String get treeGradeSaved => 'حُفظ التقييم. سيُرسل عند توفر الإنترنت.';

  @override
  String get treeGradeOptional => 'التقييم (اختياري)';

  @override
  String treeGradeNow(String grade) {
    return 'الحالي: $grade';
  }

  @override
  String get treeOffshoots => 'الفسائل';

  @override
  String get treeOffshootsOwnerOnly => 'لا يراها غيرك.';

  @override
  String get treeOffshootsNone => 'لم تُعد بعد';

  @override
  String treeOffshootsLast(int count, String date) {
    return '$count في $date';
  }

  @override
  String get treeOffshootsSave => 'حفظ العدد';

  @override
  String get treeOffshootsSaved => 'حُفظ عدد الفسائل. سيُرسل عند توفر الإنترنت.';

  @override
  String get treeOffshootsLoadFailed => 'آخر عدّ يحتاج إلى الإنترنت.';

  @override
  String get treeOffshootsDecrease => 'أقل بواحدة';

  @override
  String get treeOffshootsIncrease => 'أكثر بواحدة';

  @override
  String get treeOffshootsClear => 'بدون عدّ';

  @override
  String get treeOffshootsNewOptional => 'الفسائل الجديدة (اختياري، لا يراها غيرك)';

  @override
  String get inspectionCheckTree => 'فحص الشجرة';

  @override
  String get inspectionEditCheck => 'تعديل الفحص';

  @override
  String get inspectionIssuesHeading => 'المشكلات';

  @override
  String inspectionOffshootsPicked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فسيلة جديدة',
      many: '$count فسيلة جديدة',
      few: '$count فسائل جديدة',
      two: 'فسيلتان جديدتان',
      one: 'فسيلة جديدة واحدة',
      zero: 'لا فسائل جديدة',
    );
    return '$_temp0';
  }

  @override
  String inspectionOffshootsNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count فسيلة',
      many: '$count فسيلة',
      few: '$count فسائل',
      two: 'فسيلتان',
      one: 'فسيلة واحدة',
      zero: 'لا فسائل',
    );
    return '$_temp0';
  }

  @override
  String get inspectionTreeNow => 'حالة النخلة الآن';

  @override
  String get inspectionTreeNowUnknown => 'تظهر بيانات النخلة بعد تحميل المزرعة مرة مع الإنترنت.';

  @override
  String get inspectionTreeNowNoIssues => 'لا مشكلات مفتوحة';

  @override
  String get inspectionTreeNowLastInspected => 'آخر فحص';

  @override
  String get treeEdit => 'تعديل';

  @override
  String treeEditTitle(String code) {
    return 'تعديل $code';
  }

  @override
  String get treeEditSaved => 'حُفظ. سيُرسل عند توفر الإنترنت.';

  @override
  String treeEditFailed(String error) {
    return 'لم يُحفظ: $error';
  }

  @override
  String get treeEditHealthNote => 'تتغير الحالة الصحية أيضًا تلقائيًا عندما تتغير مشكلات الشجرة.';

  @override
  String treeEditHealthIssuesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'لهذه الشجرة $count مشكلات صحية مفتوحة. عندما تتغير تعود الحالة الصحية لتتبع المشكلات.',
      one: 'لهذه الشجرة مشكلة صحية مفتوحة. عندما تتغير تعود الحالة الصحية لتتبع المشكلات.',
    );
    return '$_temp0';
  }

  @override
  String treeEditOffshootsLast(String last) {
    return 'آخر عدّ: $last';
  }

  @override
  String get failedOpsKindTreeHealth => 'صحة الشجرة';

  @override
  String get mapLegendNotChecked => 'لم تُفحص منذ 14 يومًا';

  @override
  String get mapExitFullScreen => 'الخروج من ملء الشاشة';

  @override
  String mapCreateTaskForSection(String code) {
    return 'إنشاء مهمة للقسم $code';
  }

  @override
  String get attachTask => 'إرفاق مهمة';

  @override
  String get reportAnIssue => 'الإبلاغ عن مشكلة';

  @override
  String get treePhotos => 'الصور';

  @override
  String treePhotosButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'الصور ($count)',
      one: 'الصور (1)',
      zero: 'لا توجد صور',
    );
    return '$_temp0';
  }

  @override
  String treePhotosTitle(String tree) {
    return 'صور $tree';
  }

  @override
  String treePhotosCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count صورة، الأحدث أولًا',
      few: '$count صور، الأحدث أولًا',
      two: 'صورتان، الأحدث أولًا',
      one: 'صورة واحدة، الأحدث أولًا',
    );
    return '$_temp0';
  }

  @override
  String get treePhotosNone => 'لا توجد صور لهذه الشجرة بعد.';

  @override
  String get treePhotosLoadFailed => 'تحتاج الصور إلى الإنترنت. حاول مرة أخرى عند الاتصال.';

  @override
  String get treePhotoUndated => 'بدون تاريخ';

  @override
  String get treePhotoSourceInspection => 'فحص';

  @override
  String get treePhotoSourceIssue => 'بلاغ مشكلة';

  @override
  String get treePhotoSourceTask => 'مهمة';

  @override
  String treePhotoCounter(int index, int total) {
    return '$index من $total';
  }

  @override
  String get treeUnavailableActions => 'نقطة الإحداثيات هذه غير متوفرة في بيانات المزرعة المباشرة، لذا فإن الإجراءات التشغيلية معطّلة.';

  @override
  String get treeDetailSection => 'القسم';

  @override
  String get treeDetailRowTree => 'الصف / الشجرة';

  @override
  String get healthHealthy => 'سليمة';

  @override
  String get healthNeedsMonitoring => 'تحتاج متابعة';

  @override
  String get healthNeedsEngineerReview => 'تحتاج مراجعة المهندس';

  @override
  String get healthInactive => 'غير نشطة';

  @override
  String get healthDiseased => 'مريضة';

  @override
  String get healthDamaged => 'تالفة';

  @override
  String get healthStunted => 'متقزّمة';

  @override
  String get healthYellowing => 'مصفرّة';

  @override
  String get healthWeevilInfested => 'مصابة بالسوسة';

  @override
  String get treeDetailHealth => 'الحالة الصحية';

  @override
  String get treeDetailZone => 'المنطقة';

  @override
  String get treeZoneUnassigned => 'غير مُعيّنة';

  @override
  String get treeUnavailableTitle => 'الشجرة غير متاحة';

  @override
  String get treeUnavailableMessage => 'هذه الشجرة غير نشطة أو لم تعد مرئية لمزرعتك.';

  @override
  String get goBack => 'العودة';

  @override
  String get scanQrInactive => 'رمز QR هذا غير نشط أو غير مرئي لمزرعتك.';

  @override
  String get scanOffline => 'تعذّر المسح أثناء عدم الاتصال. حاول مرة أخرى عند الاتصال.';

  @override
  String get scanLookingUp => 'جارٍ البحث عن الشجرة…';

  @override
  String get scanLinkTryScanner => 'امسح الملصق من التطبيق';

  @override
  String get scanPointCamera => 'وجّه الكاميرا نحو ملصق QR الخاص بالشجرة.';

  @override
  String get scanCameraOff => 'الوصول إلى الكاميرا معطّل. فعّله في الإعدادات لمسح ملصقات الأشجار.';

  @override
  String get scanCameraUnavailable => 'الكاميرا غير متاحة. يمكنك المحاولة مرة أخرى بعد التحقق من الأذونات.';

  @override
  String get mapEyebrow => 'خريطة ثنائية الأبعاد دقيقة الإحداثيات';

  @override
  String get mapZoomIn => 'تكبير';

  @override
  String get mapZoomOut => 'تصغير';

  @override
  String get mapReset => 'إعادة تعيين الخريطة';

  @override
  String get mapLayers => 'طبقات الخريطة';

  @override
  String get mapLayerTrees => 'الأشجار';

  @override
  String get mapLayerPlantingPits => 'حفر الزراعة';

  @override
  String get mapLayerIrrigation => 'شبكة الري';

  @override
  String get mapLayerUtilities => 'المباني والمرافق';

  @override
  String get mapLayerValves => 'محابس المناطق';

  @override
  String get mapLayerFlushValves => 'محابس الغسيل';

  @override
  String get mapLayerWaterSupply => 'إمداد المياه';

  @override
  String mapSectionName(String id) {
    return 'القسم $id';
  }

  @override
  String mapValveNameZone(String section, String submain, String number) {
    return 'القسم $section — الخط الفرعي $submain — محبس المنطقة $number';
  }

  @override
  String mapValveNameIsolation(String number) {
    return 'محبس عزل الخط الرئيسي $number';
  }

  @override
  String get mapIsolationSheetTitle => 'محبس الخط الرئيسي';

  @override
  String mapValveTreeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شجرة تُغذّى عبر هذا المحبس',
      one: 'شجرة واحدة تُغذّى عبر هذا المحبس',
      zero: 'لا توجد أشجار مزروعة تعتمد على هذا المحبس',
    );
    return '$_temp0';
  }

  @override
  String mapValveDownstream(String list) {
    return 'يغذي الخطوط الفرعية: $list';
  }

  @override
  String get mapValveHighlightHint => 'الخط اللاحق ومناطقه مميزة على الخريطة. اضغط على مساحة فارغة من الخريطة للإزالة.';

  @override
  String get mapZoneSheetTitle => 'منطقة الري';

  @override
  String mapZoneTreeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أشجار تُروى من هذا المحبس',
      one: 'شجرة واحدة تُروى من هذا المحبس',
      zero: 'لا توجد أشجار مرتبطة بهذه المنطقة',
    );
    return '$_temp0';
  }

  @override
  String mapZoneTreesPlanned(int count) {
    return 'السعة المخططة: $count شجرة';
  }

  @override
  String get mapZoneHighlightHint => 'خطوط المنطقة وأشجارها مميزة على الخريطة. اضغط على مساحة فارغة من الخريطة للإزالة.';

  @override
  String get mapAllSections => 'جميع الأقسام الـ 12';

  @override
  String get mapSectionEmpty => 'فارغ';

  @override
  String get mapSectionUnplanted => 'غير مزروع';

  @override
  String mapSectionPitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count حفرة',
      few: '$count حفر',
      two: 'حفرتان',
      one: 'حفرة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get plantingPitEyebrow => 'حفرة زراعة';

  @override
  String plantingPitSection(String section) {
    return 'القسم $section';
  }

  @override
  String plantingPitPosition(String row, String pit) {
    return 'الصف $row · الحفرة $pit';
  }

  @override
  String plantingPitCoordinates(String latitude, String longitude) {
    return '$latitude، $longitude';
  }

  @override
  String plantingPitPlannedFor(String date) {
    return 'مخطط لها في $date';
  }

  @override
  String get plantingPitStatusPlanned => 'مخططة';

  @override
  String get plantingPitStatusMarked => 'معلّمة';

  @override
  String get plantingPitStatusDug => 'محفورة';

  @override
  String get plantingPitStatusPrepared => 'مجهّزة';

  @override
  String get plantingPitStatusCompleted => 'مكتملة';

  @override
  String get plantingPitStatusCancelled => 'ملغاة';

  @override
  String plantingPitAdvanceTo(String status) {
    return 'النقل إلى $status';
  }

  @override
  String get plantingPitCancel => 'إلغاء الحفرة';

  @override
  String get plantingPitUpdating => 'جارٍ التحديث…';

  @override
  String get plantingPitUpdated => 'تم تحديث حفرة الزراعة.';

  @override
  String get plantingPitUpdateFailed => 'تعذّر تحديث حفرة الزراعة.';

  @override
  String plantingPitAddForSection(String section) {
    return 'إضافة حفرة إلى القسم $section';
  }

  @override
  String get plantingPitCreateTitle => 'إضافة حفرة زراعة';

  @override
  String get plantingPitCodeField => 'رمز الحفرة';

  @override
  String get plantingPitRowField => 'رقم الصف';

  @override
  String get plantingPitNumberField => 'رقم الحفرة';

  @override
  String get plantingPitLatitudeField => 'خط العرض';

  @override
  String get plantingPitLongitudeField => 'خط الطول';

  @override
  String get plantingPitPlannedDateField => 'التاريخ المخطط (اختياري)';

  @override
  String get plantingPitNotesField => 'ملاحظات (اختياري)';

  @override
  String get plantingPitSave => 'إضافة الحفرة';

  @override
  String get plantingPitSaving => 'جارٍ الإضافة…';

  @override
  String get plantingPitCreated => 'تمت إضافة حفرة الزراعة.';

  @override
  String get plantingPitCreateFailed => 'تعذّرت إضافة حفرة الزراعة.';

  @override
  String get plantingPitRequiredField => 'هذا الحقل مطلوب';

  @override
  String get plantingPitInvalidCoordinate => 'أدخل إحداثياً صحيحاً';

  @override
  String get plantingPitGridPairRequired => 'أدخل رقم الصف ورقم الحفرة معاً أو اتركهما فارغين';

  @override
  String get mapSelectAnyTree => 'اختر أي شجرة';

  @override
  String mapTreePointsAvailable(int count) {
    return 'تتوفر $count نقطة شجرة.';
  }

  @override
  String mapGeometryFailed(String error) {
    return 'تعذّر تحميل هندسة المزرعة المُضمّنة.\n$error';
  }

  @override
  String get mapDiscrepancySemantics => 'تحذير من تعارض في بيانات المزرعة';

  @override
  String mapDiscrepancy(int count, String summary) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'فحص بيانات المزرعة · $count فروقات',
      one: 'فحص بيانات المزرعة · فرق واحد',
    );
    return '$_temp0\n$summary';
  }

  @override
  String get inventoryTitle => 'المخزون';

  @override
  String get inventoryEyebrow => 'مستلزمات المزرعة';

  @override
  String get inventorySearchHint => 'ابحث في الأصناف';

  @override
  String get inventoryAllCategories => 'الكل';

  @override
  String get inventoryEmptyTitle => 'لا توجد أصناف في المخزون';

  @override
  String get inventoryEmptyManager => 'أضف أول صنف بالزر أدناه.';

  @override
  String get inventoryEmptyWorker => 'لم تتم إضافة أصناف بعد.';

  @override
  String get inventoryLowStock => 'مخزون منخفض';

  @override
  String inventoryLowStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أصناف دون الحد الأدنى للمخزون',
      one: 'صنف واحد دون الحد الأدنى للمخزون',
    );
    return '$_temp0';
  }

  @override
  String get inventoryQuantityLabel => 'المتوفر';

  @override
  String get inventoryMinimumLabel => 'الحد الأدنى';

  @override
  String get inventoryAddItem => 'إضافة صنف';

  @override
  String get inventoryEditItem => 'تعديل الصنف';

  @override
  String get inventoryItemName => 'اسم الصنف';

  @override
  String get inventoryItemNameRequired => 'أدخل اسم الصنف';

  @override
  String get inventoryCategoryField => 'الفئة';

  @override
  String get inventoryUnitField => 'الوحدة';

  @override
  String get inventoryDescriptionField => 'الوصف';

  @override
  String get inventoryMinimumStockField => 'الحد الأدنى للمخزون (تنبيه)';

  @override
  String get inventoryInitialQuantityField => 'الكمية الابتدائية';

  @override
  String get inventoryInvalidNumber => 'أدخل رقماً صحيحاً';

  @override
  String get inventoryAttributesTitle => 'المواصفات';

  @override
  String get inventoryAttributeName => 'الاسم';

  @override
  String get inventoryAttributeValue => 'القيمة';

  @override
  String get inventoryAddAttribute => 'إضافة مواصفة';

  @override
  String get inventorySaveItem => 'حفظ الصنف';

  @override
  String get inventorySaving => 'جارٍ الحفظ…';

  @override
  String get inventoryAddStock => 'إضافة مخزون';

  @override
  String get inventoryAdjust => 'تسوية';

  @override
  String get inventoryAdjustRemove => 'خصم';

  @override
  String get inventoryAdjustAdd => 'إضافة';

  @override
  String inventoryAdjustResult(String quantity, String unit) {
    return 'سيصبح الرصيد $quantity $unit';
  }

  @override
  String get inventoryQuantityField => 'الكمية';

  @override
  String get inventoryNoteField => 'ملاحظة';

  @override
  String get inventoryRecord => 'تسجيل';

  @override
  String get inventoryHistoryTitle => 'سجل الحركات';

  @override
  String get inventoryHistoryEmpty => 'لا توجد حركات بعد.';

  @override
  String get inventoryDeactivate => 'إلغاء تفعيل الصنف';

  @override
  String get inventoryDeactivateConfirmTitle => 'إلغاء تفعيل هذا الصنف؟';

  @override
  String get inventoryDeactivateConfirmMessage => 'سيُخفى الصنف من المخزون مع الاحتفاظ بسجله.';

  @override
  String get inventoryOffline => 'تعديلات المخزون تتطلب اتصالاً بالإنترنت. تُعرض البيانات المحفوظة.';

  @override
  String get inventoryMsgItemCreated => 'تمت إضافة الصنف إلى المخزون.';

  @override
  String get inventoryMsgItemUpdated => 'تم تحديث الصنف.';

  @override
  String get inventoryMsgStockRecorded => 'تم تسجيل حركة المخزون.';

  @override
  String get inventoryErrGeneric => 'تعذر حفظ إجراء المخزون.';

  @override
  String get inventoryLoadFailed => 'تعذر تحميل المخزون.';

  @override
  String get unitGram => 'جرام';

  @override
  String get unitKilogram => 'كيلوجرام';

  @override
  String get unitLiter => 'لتر';

  @override
  String get unitMilliliter => 'مليلتر';

  @override
  String get unitPiece => 'قطعة';

  @override
  String get unitMeter => 'متر';

  @override
  String get txnAddition => 'إضافة مخزون';

  @override
  String get txnConsumption => 'استهلاك بواسطة مهمة';

  @override
  String get txnAdjustment => 'تسوية';

  @override
  String get txnReversal => 'استرجاع استهلاك';

  @override
  String get categoryPipe => 'مواسير';

  @override
  String get categoryPipeJoint => 'وصلات مواسير';

  @override
  String get categoryFertilizer => 'أسمدة';

  @override
  String get categoryDripper => 'نقاطات';

  @override
  String get categoryInsecticide => 'مبيدات حشرية';

  @override
  String get categoryHerbicide => 'مبيدات أعشاب';

  @override
  String get categoryFungicide => 'مبيدات فطرية';

  @override
  String get categoryTool => 'أدوات زراعية';

  @override
  String get categoryOther => 'أخرى';

  @override
  String get schedulesTitle => 'الجداول';

  @override
  String get schedulesEyebrow => 'عمليات متكررة';

  @override
  String get scheduleNew => 'جدول جديد';

  @override
  String get schedulesEmptyTitle => 'لا توجد جداول بعد';

  @override
  String get schedulesEmptyMessage => 'أنشئ خطة متكررة للري أو التسميد أو الرش.';

  @override
  String get schedulesLoadFailed => 'تعذر تحميل الجداول.';

  @override
  String get planStatusDraft => 'مسودة';

  @override
  String get planStatusActive => 'نشط';

  @override
  String get planStatusPaused => 'متوقف مؤقتاً';

  @override
  String get planStatusCompleted => 'مكتمل';

  @override
  String get planStatusArchived => 'مؤرشف';

  @override
  String get scheduleOnce => 'مرة واحدة';

  @override
  String get scheduleDaily => 'يومياً';

  @override
  String get scheduleWeekly => 'أسبوعياً';

  @override
  String get basisPerFeddan => 'لكل فدان';

  @override
  String get basisPerTree => 'لكل شجرة';

  @override
  String get basisAbsolute => 'كمية ثابتة';

  @override
  String get methodFertigation => 'تسميد مع الري';

  @override
  String get methodSoilApplication => 'إضافة أرضية';

  @override
  String get methodFoliarSpray => 'رش ورقي';

  @override
  String get methodManualApplication => 'إضافة يدوية';

  @override
  String get scheduleTypeField => 'العملية';

  @override
  String get scheduleTitleField => 'عنوان الجدول';

  @override
  String get scheduleTitleRequired => 'أدخل عنوان الجدول';

  @override
  String get scheduleRecurrenceField => 'التكرار';

  @override
  String get scheduleWeekdaysField => 'في أيام';

  @override
  String get scheduleWeekdaysRequired => 'اختر يوماً واحداً على الأقل';

  @override
  String get scheduleStartsOn => 'يبدأ في';

  @override
  String get scheduleEndsOn => 'ينتهي في';

  @override
  String get scheduleTimeField => 'وقت التنفيذ';

  @override
  String get scheduleDurationField => 'المدة (دقائق)';

  @override
  String get scheduleTargetsTitle => 'الأهداف';

  @override
  String get scheduleTargetFarm => 'المزرعة كاملة';

  @override
  String get scheduleTargetSections => 'الأقسام';

  @override
  String get scheduleTargetZones => 'مناطق الري';

  @override
  String get scheduleProductTitle => 'المنتج والجرعة';

  @override
  String get scheduleProductField => 'منتج من المخزون';

  @override
  String get scheduleRateField => 'معدل الإضافة';

  @override
  String get scheduleBasisField => 'أساس المعدل';

  @override
  String get scheduleMethodField => 'طريقة الإضافة';

  @override
  String schedulePerOccurrence(String quantity, String unit) {
    return 'المطلوب لكل تنفيذ: $quantity $unit';
  }

  @override
  String scheduleCoverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'المخزون الحالي يغطي $count تنفيذات',
      one: 'المخزون الحالي يغطي تنفيذاً واحداً',
      zero: 'المخزون الحالي لا يغطي أي تنفيذ',
    );
    return '$_temp0';
  }

  @override
  String get scheduleInsufficient => 'المخزون غير كافٍ — لن تُنشأ المهام حتى تعيد التخزين.';

  @override
  String get scheduleAssigneesTitle => 'العمال المكلفون';

  @override
  String get scheduleCreate => 'إنشاء الجدول';

  @override
  String get scheduleSaving => 'جارٍ الحفظ…';

  @override
  String get scheduleMsgCreated => 'تم إنشاء الجدول.';

  @override
  String get scheduleMsgUpdated => 'تم تحديث الجدول.';

  @override
  String get scheduleErrGeneric => 'تعذر حفظ الجدول.';

  @override
  String get scheduleNextOccurrences => 'المواعيد القادمة';

  @override
  String get scheduleGenerateNow => 'إنشاء مهام اليوم لكل الجداول';

  @override
  String scheduleGenerated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تم إنشاء $count مهام',
      one: 'تم إنشاء مهمة واحدة',
      zero: 'لا توجد مهام جديدة للإنشاء',
    );
    return '$_temp0';
  }

  @override
  String get schedulePause => 'إيقاف مؤقت';

  @override
  String get scheduleActivate => 'تفعيل';

  @override
  String get scheduleArchive => 'أرشفة';

  @override
  String scheduleTargetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أهداف',
      one: 'هدف واحد',
    );
    return '$_temp0';
  }

  @override
  String get taskProductTitle => 'المنتج المطلوب';

  @override
  String taskProductQuantity(String quantity, String unit) {
    return '$quantity $unit';
  }

  @override
  String get issuesEyebrow => 'صحة الحقل';

  @override
  String get issuesTitle => 'مشكلات الأشجار النشطة';

  @override
  String get issuesUnavailable => 'مساحة عمل المشكلات غير متاحة.';

  @override
  String get issuesFilters => 'تصفية المشكلات';

  @override
  String get issuesAllTypes => 'كل أنواع المشكلات';

  @override
  String get issuesAllSeverities => 'كل درجات الخطورة';

  @override
  String get issuesOnlyUnclaimed => 'المشكلات المتاحة للاستلام فقط';

  @override
  String issuesTreeLocation(String section, String tree) {
    return 'القسم $section · $tree';
  }

  @override
  String get issuesOpenTree => 'فتح الشجرة';

  @override
  String get issuesClaim => 'استلام المشكلة';

  @override
  String get issuesClaimOnlineOnly => 'اتصل بالإنترنت لاستلام هذه المشكلة';

  @override
  String get issuesClaimed => 'تم استلامها';

  @override
  String get issuesClaimedByYou => 'مكلّف بها أنت';

  @override
  String get issuesDetailsAvailable => 'التفاصيل الكاملة متاحة';

  @override
  String get issuesSummaryOnly => 'ملخص آمن';

  @override
  String get issuesLoadFailed => 'تعذر تحميل المشكلات النشطة.';

  @override
  String get issuesEmpty => 'لا توجد مشكلات نشطة تطابق هذه التصفية.';

  @override
  String get issueDetailTitle => 'تفاصيل المشكلة';

  @override
  String get issueDetailHistory => 'سجل المشكلة';

  @override
  String get issueDetailDescription => 'الملاحظة الميدانية';

  @override
  String get issueDetailNoDescription => 'لم تُسجل ملاحظات لهذه المشكلة.';

  @override
  String get issueDetailViewHistory => 'عرض التفاصيل والسجل';

  @override
  String get issueDetailChangeSeverity => 'تغيير درجة الخطورة';

  @override
  String get issueDetailDismiss => 'استبعاد المشكلة';

  @override
  String get issueDetailDismissPrompt => 'لماذا يجب استبعاد هذه المشكلة؟';

  @override
  String get issueDetailDismissRequired => 'يجب إدخال سبب الاستبعاد.';

  @override
  String get issueDetailActionSaved => 'تم حفظ إجراء المشكلة أو وضعه في قائمة المزامنة.';

  @override
  String get issueDetailOpenTask => 'فتح المهمة المرتبطة';

  @override
  String get issueDetailNoHistory => 'لا تتوفر أحداث لهذه المشكلة.';

  @override
  String get issueDetailLoadFailed => 'تعذر تحميل تفاصيل المشكلة المصرح بها.';

  @override
  String get issueDetailObservations => 'ملاحظات الفحص';

  @override
  String get issueDetailNoObservations => 'لا توجد ملاحظات فحص مرتبطة بهذه المشكلة.';

  @override
  String get issueDetailLinkedTasks => 'المهام المرتبطة';

  @override
  String get issueDetailNoLinkedTasks => 'لا توجد مهام مرتبطة بهذه المشكلة.';

  @override
  String get issueDetailTaskRestricted => 'تفاصيل المهمة متاحة فقط للمكلّفين بها ومديري المزرعة.';

  @override
  String issueDetailEvidence(int count) {
    return 'أدلة المشكلة ($count)';
  }

  @override
  String get issueObservationDetected => 'اكتُشفت أثناء الفحص';

  @override
  String get issueObservationConfirmed => 'تم تأكيدها أثناء الفحص';

  @override
  String get issueObservationNotObserved => 'لم تُلاحظ أثناء الفحص';

  @override
  String get issueObservationSeverityChanged => 'تم تغيير درجة الخطورة صراحةً';

  @override
  String get issueStatusOpen => 'مفتوحة';

  @override
  String get issueStatusInReview => 'قيد المراجعة';

  @override
  String get issueStatusResolved => 'تم حلها';

  @override
  String get issueStatusDismissed => 'مستبعدة';

  @override
  String get issueEventDetected => 'تم اكتشاف المشكلة';

  @override
  String get issueEventConfirmed => 'تم تأكيد المشكلة';

  @override
  String get issueEventNotObserved => 'لم تُلاحظ أثناء الفحص';

  @override
  String get issueEventSeverityChanged => 'تم تغيير درجة الخطورة';

  @override
  String get issueEventTypeChanged => 'تم تغيير نوع المشكلة';

  @override
  String get issueEventResolutionSubmitted => 'أُرسل الحل للمراجعة';

  @override
  String get issueEventResolved => 'تم حل المشكلة';

  @override
  String get issueEventUnableToFix => 'تم تسجيل تعذر الإصلاح';

  @override
  String get issueEventDismissed => 'تم استبعاد المشكلة';

  @override
  String get issueEventReviewReturned => 'أُعيدت المراجعة';

  @override
  String homeActiveIssues(int count) {
    return 'المشكلات النشطة ($count)';
  }

  @override
  String get failedOpsKindIssueWorkflow => 'إجراء لمشكلة شجرة';

  @override
  String get failedOpsKindInspection => 'إجراء فحص أشجار';

  @override
  String get failedOpsKindTreeGrade => 'تقييم شجرة';

  @override
  String get failedOpsKindTreeOffshoots => 'عدد الفسائل';

  @override
  String get inspectionCreateUnavailable => 'يمكن لمديري المزرعة فقط إنشاء الفحوصات.';

  @override
  String get inspectionCreateTitle => 'إنشاء فحص للأشجار';

  @override
  String inspectionCreateForSection(String section) {
    return 'فحص القسم $section';
  }

  @override
  String get inspectionStandardTaskHint => 'هذا ينشئ مهمة فحص عادية. لمسار موجّه شجرةً بشجرة، استخدم إعداد الفحص الموجّه.';

  @override
  String get inspectionGuidedCreateAction => 'إنشاء فحص موجّه';

  @override
  String get inspectionGuidedSessionMissing => 'هذه مهمة عادية ولا تحتوي على مسار فحص موجّه.';

  @override
  String get inspectionBackToTask => 'العودة إلى المهمة';

  @override
  String get inspectionTitleLabel => 'عنوان الفحص';

  @override
  String get inspectionSectionLabel => 'القسم';

  @override
  String get inspectionInspectorLabel => 'المفتش المكلّف';

  @override
  String get inspectionChooseSchedule => 'اختيار تاريخ التنفيذ';

  @override
  String get inspectionScheduleRequired => 'تاريخ التنفيذ مطلوب.';

  @override
  String inspectionDefaultTitle(String section) {
    return 'فحص الأشجار · $section';
  }

  @override
  String get inspectionRequiresReview => 'يتطلب مراجعة المهندس';

  @override
  String get inspectionRequiresPhoto => 'طلب صورة لكل مشكلة محددة';

  @override
  String get inspectionPhotoRequirementHint => 'تظل الصور اختيارية عند إيقاف هذا الخيار.';

  @override
  String get inspectionBuildRoute => 'إنشاء ومعاينة مسار المشي';

  @override
  String get inspectionSectionHasNoTrees => 'لا توجد أشجار نشطة لفحصها في هذا القسم.';

  @override
  String get inspectionCreateAction => 'إنشاء الفحص';

  @override
  String get inspectionTitleRequired => 'أدخل عنوان الفحص.';

  @override
  String get inspectionQueuedOffline => 'تم حفظ الفحص دون اتصال ووضعه في قائمة المزامنة.';

  @override
  String get inspectionRoutePreview => 'معاينة مسار المشي';

  @override
  String inspectionRouteCounts(int trees, int stations) {
    return '$trees شجرة · $stations محطة';
  }

  @override
  String inspectionStartsAt(String tree) {
    return 'البداية عند $tree';
  }

  @override
  String inspectionRoutePreviewSemantics(String tree, int trees, int stations) {
    return 'يبدأ مسار المشي عند $tree ويغطي $trees شجرة ضمن $stations محطة. الخطوط الخضراء هي صفوف الأشجار والأسهم البرتقالية هي ممرات المشي.';
  }

  @override
  String get inspectionRouteRowsLegend => 'صفوف الأشجار';

  @override
  String get inspectionRoutePathLegend => 'اتجاه المشي';

  @override
  String get inspectionPhysicalSidesHint => 'اليسار واليمين جهتان فعليتان أثناء المشي ولا تنعكسان في الواجهة العربية.';

  @override
  String get inspectionOpenRunner => 'فتح الفحص';

  @override
  String get inspectionRunnerEyebrow => 'جولة القسم';

  @override
  String get inspectionRunnerTitle => 'فحص الأشجار';

  @override
  String inspectionProgress(int done, int total) {
    return 'تم فحص $done من $total شجرة';
  }

  @override
  String get inspectionStart => 'بدء الفحص';

  @override
  String get inspectionResume => 'استئناف الفحص';

  @override
  String get inspectionPause => 'إيقاف مؤقت';

  @override
  String get inspectionAssignedToAnotherInspector => 'الفحص مكلّف به مفتش آخر';

  @override
  String get inspectionTakeoverHint => 'يتطلب استلام الفحص اتصالًا بالشبكة، ويستبدل المفتش المكلّف، ويُسجّل في سجل المهمة.';

  @override
  String get inspectionTakeover => 'استلام الفحص';

  @override
  String get inspectionPreviousStation => 'المحطة السابقة';

  @override
  String get inspectionSubmit => 'إرسال الفحص';

  @override
  String get inspectionSubmitted => 'تم إرسال هذا الفحص.';

  @override
  String get inspectionFinalReviewTitle => 'المراجعة قبل الإرسال';

  @override
  String inspectionFinalReviewMessage(int trees, int stations) {
    return 'تم حفظ جميع الأشجار وعددها $trees ضمن $stations محطة. راجع المحطة السابقة أو أرسل الفحص.';
  }

  @override
  String inspectionStation(int current, int total) {
    return 'المحطة $current من $total';
  }

  @override
  String get inspectionPhysicalLeft => 'الجهة اليسرى فعليًا';

  @override
  String get inspectionPhysicalRight => 'الجهة اليمنى فعليًا';

  @override
  String get inspectionSingleSide => 'جهة واحدة';

  @override
  String inspectionTreePosition(String row, String tree) {
    return 'صف المصدر $row · الشجرة $tree';
  }

  @override
  String inspectionCoordinates(String latitude, String longitude) {
    return '$latitude، $longitude';
  }

  @override
  String inspectionExistingIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلات حالية',
      one: 'مشكلة حالية واحدة',
    );
    return '$_temp0';
  }

  @override
  String inspectionTreeCardSemantics(String tree, String side, int issues) {
    String _temp0 = intl.Intl.pluralLogic(
      issues,
      locale: localeName,
      other: '$issues مشكلات حالية',
      one: 'مشكلة حالية واحدة',
      zero: 'لا توجد مشكلات حالية',
    );
    return 'الشجرة $tree، $side، $_temp0';
  }

  @override
  String get inspectionSelectSeverity => 'اختر درجة الخطورة';

  @override
  String get inspectionNoNewIssue => 'لم تُكتشف مشكلة جديدة. تظل المشكلات الحالية غير المحددة نشطة.';

  @override
  String get inspectionSaveNext => 'حفظ المحطة والمتابعة';

  @override
  String get inspectionPhotoRequiredError => 'يتطلب هذا الفحص صورة لكل مشكلة محددة.';

  @override
  String get inspectionAddIssuePhoto => 'إضافة صورة للمشكلة (اختياري)';

  @override
  String get inspectionAddRequiredIssuePhoto => 'إضافة صورة مطلوبة للمشكلة';

  @override
  String get inspectionIssuePhotoReady => 'تم تجهيز صورة المشكلة';

  @override
  String get inspectionLoadFailed => 'تعذر تحميل الفحص.';

  @override
  String get storageDamagedError => 'بيانات التطبيق المحفوظة على هذا الهاتف تالفة. أغلق التطبيق تمامًا ثم افتحه من جديد، وسيُصلحها ويحتفظ بعملك الذي لم يُرسل بعد.';

  @override
  String get issueWorkTitle => 'المشكلات في هذه المهمة';

  @override
  String get issueWorkIndividualHint => 'راجع وسجّل نتيجة لكل مشكلة بشكل منفصل.';

  @override
  String get issueWorkPhotoRequired => 'يلزم إرفاق صورة للحل قبل اختيار تم الحل.';

  @override
  String get issueWorkAddPhoto => 'إضافة صورة للنتيجة (اختياري)';

  @override
  String get issueWorkPhotoReady => 'تم تجهيز صورة النتيجة';

  @override
  String get issueWorkResolve => 'تم الحل';

  @override
  String get issueWorkUnable => 'تعذر الإصلاح';

  @override
  String get issueWorkUnableReason => 'لماذا تعذر إصلاحها؟';

  @override
  String get issueWorkNotes => 'ملاحظات';

  @override
  String get issueWorkPending => 'قيد الانتظار';

  @override
  String get issueWorkSubmitted => 'أُرسلت للمراجعة';

  @override
  String get issueWorkResolved => 'تم حلها';

  @override
  String get issueWorkUnableState => 'تعذر الإصلاح';

  @override
  String get issueWorkReturned => 'أُعيدت';

  @override
  String get reviewIssueScopeHint => 'تؤثر الموافقة فقط في المشكلات المدرجة صراحةً في هذه المهمة. تبقى المشكلات الأخرى على الأشجار نفسها دون تغيير.';

  @override
  String get unableReasonReplacementPart => 'تحتاج قطعة بديلة';

  @override
  String get unableReasonSpecialist => 'تحتاج مختصًا';

  @override
  String get unableReasonAdditionalWorker => 'تحتاج عاملًا إضافيًا';

  @override
  String get unableReasonEquipment => 'المعدات غير متاحة';

  @override
  String get unableReasonInaccessible => 'لا يمكن الوصول إلى الشجرة';

  @override
  String get unableReasonIncorrectIssue => 'يُشتبه أن المشكلة غير صحيحة';

  @override
  String mapIssueFilterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'عرض $count شجرة',
      few: 'عرض $count أشجار',
      two: 'عرض شجرتين',
      one: 'عرض شجرة واحدة',
      zero: 'لا أشجار للعرض',
    );
    return '$_temp0';
  }

  @override
  String get mapIssueFilterNoneIsAll => 'اترك الكل بلا اختيار لإظهار الجميع.';

  @override
  String mapIssueTreeSemantics(String tree, int count, String severity) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلات نشطة',
      one: 'مشكلة نشطة واحدة',
    );
    return 'الشجرة $tree، $_temp0، أعلى خطورة $severity';
  }

  @override
  String get mapIssueStatusFilter => 'حالة المشكلة';

  @override
  String get mapColorByIssues => 'المشكلات';

  @override
  String get mapColorByOffshoots => 'الفسائل';

  @override
  String get mapLegendNoOffshoots => 'بلا فسائل';

  @override
  String get mapLegendNotCounted => 'لم تُعدّ';

  @override
  String get mapLegendNoIssue => 'بلا مشكلة نشطة';

  @override
  String get mapFilters => 'تصفية';

  @override
  String get mapFiltersTitle => 'تصفية الخريطة';

  @override
  String get mapFilterWithIssues => 'بها مشكلة نشطة';

  @override
  String get mapFilterHideOthers => 'إخفاء الأشجار غير المطابقة';

  @override
  String mapFilterTreesMatch(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شجرة مطابقة',
      few: '$count أشجار مطابقة',
      two: 'شجرتان مطابقتان',
      one: 'شجرة واحدة مطابقة',
      zero: 'لا توجد أشجار مطابقة',
    );
    return '$_temp0';
  }

  @override
  String mapFilterGroupCount(String group, int count) {
    return '$group ($count)';
  }

  @override
  String mapSectionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count قسمًا',
      few: '$count أقسام',
      two: 'قسمان',
    );
    return '$_temp0';
  }

  @override
  String get mapSectionActions => 'إجراءات';

  @override
  String mapIssueLayerSemantics(int trees, int issues) {
    return 'طبقة المشكلات: $trees شجرة مطابقة بها $issues مشكلة نشطة';
  }

  @override
  String treeActiveIssues(int count) {
    return 'المشكلات النشطة ($count)';
  }

  @override
  String treeActiveIssuesSemantics(int count) {
    return 'توجد لهذه الشجرة $count مشكلة نشطة';
  }

  @override
  String get treeIssueHistory => 'المشكلات السابقة';

  @override
  String get treeIssueHistoryEmpty => 'لا تتوفر مشكلات سابقة.';

  @override
  String get treeIssueHistoryLoadFailed => 'تعذر تحميل السجل. إعادة المحاولة';

  @override
  String treeIssueReportedDate(String date) {
    return 'أُبلغ عنها في $date';
  }

  @override
  String treeIssueOccurrenceDates(String reported, String closed) {
    return 'أُبلغ عنها في $reported · أُغلقت في $closed';
  }

  @override
  String treeIssueHistorySemantics(int count) {
    return '$count مشكلة سابقة';
  }

  @override
  String treeIssueOccurrenceSemantics(String type, String severity, String status, String dates) {
    return '$type، $severity، $status، $dates';
  }

  @override
  String issuesActiveTab(int count) {
    return 'النشطة ($count)';
  }

  @override
  String issuesHistoryTab(int count) {
    return 'السجل ($count)';
  }

  @override
  String get issuesHistoryEmpty => 'لا توجد مشكلات سابقة تطابق عوامل التصفية.';

  @override
  String get issuesStatusFilter => 'الحالة';

  @override
  String get issuesAllStatuses => 'كل الحالات';

  @override
  String get issuesSectionFilter => 'القسم';

  @override
  String get issuesAllSections => 'كل الأقسام';

  @override
  String get issuesAgeFilter => 'عمر المشكلة';

  @override
  String get issuesAnyAge => 'أي مدة';

  @override
  String get issuesAgeSevenDays => 'منذ 7 أيام أو أكثر';

  @override
  String get issuesAgeThirtyDays => 'منذ 30 يومًا أو أكثر';

  @override
  String get issuesAgeNinetyDays => 'منذ 90 يومًا أو أكثر';

  @override
  String get issuesAssignmentFilter => 'التكليف';

  @override
  String get issuesAllAssignments => 'كل التكليفات';

  @override
  String get issuesAssigned => 'مكلّفة';

  @override
  String get issuesUnassigned => 'غير مكلّفة';

  @override
  String get issuesSourceFilter => 'المصدر';

  @override
  String get issuesAllSources => 'كل المصادر';

  @override
  String get issueSourceInspection => 'فحص';

  @override
  String get issueSourceQuickReport => 'بلاغ سريع';

  @override
  String get issuesResetFilters => 'إعادة ضبط التصفية';

  @override
  String get issuesAssign => 'تكليف';

  @override
  String get issuesAssignTitle => 'تكليف عمل المشكلة';

  @override
  String get issuesAssignTo => 'التكليف إلى';

  @override
  String get issuesRequireEngineerReview => 'طلب مراجعة المهندس قبل الإغلاق';

  @override
  String get issuesAssignmentOnlineOnly => 'اتصل بالإنترنت لتكليف هذه المشكلة';

  @override
  String get issuesNoAssignableMembers => 'لا يوجد أعضاء تشغيليون نشطون متاحون.';

  @override
  String issuesAssignedTo(String name) {
    return 'مكلّفة إلى $name';
  }

  @override
  String issuesReportedOn(String date) {
    return 'أُبلغ عنها في $date';
  }

  @override
  String issuesClosedOn(String date) {
    return 'أُغلقت في $date';
  }

  @override
  String get storageUnavailableWarning => 'التخزين دون اتصال غير متاح على هذا الجهاز. سيُفقد العمل الذي تضيفه دون اتصال إذا أغلقت التطبيق.';

  @override
  String get storageTitle => 'التخزين دون اتصال';

  @override
  String get storagePersistent => 'يحتفظ بها المتصفح';

  @override
  String get storageBestEffort => 'قد يحذفها المتصفح عند امتلاء المساحة. ثبّت التطبيق للاحتفاظ بها.';

  @override
  String storageUsage(String used, String quota) {
    return 'مستخدم $used من $quota';
  }

  @override
  String get secondTabTitle => 'تطبيق الواحة مفتوح في علامة تبويب أخرى';

  @override
  String get secondTabBody => 'للحفاظ على العمل دون اتصال، يعمل التطبيق في علامة تبويب أو نافذة واحدة فقط في كل مرة.';

  @override
  String get secondTabUseHere => 'استخدمه هنا';

  @override
  String get scanCameraInsecure => 'تحتاج الكاميرا إلى اتصال آمن (https). افتح التطبيق من عنوانه الآمن https.';

  @override
  String get appUpdateAvailable => 'يتوفر إصدار جديد من التطبيق.';

  @override
  String get appUpdateReload => 'إعادة التحميل';

  @override
  String get installAppTitle => 'تثبيت التطبيق';

  @override
  String get installAppSubtitle => 'يفتح بملء الشاشة ويحافظ على عملك دون اتصال.';

  @override
  String get installIosTitle => 'التثبيت على iPhone أو iPad';

  @override
  String get installIosStep1 => 'في Safari، اضغط على زر المشاركة.';

  @override
  String get installIosStep2 => 'اختر «إضافة إلى الشاشة الرئيسية».';

  @override
  String get installIosStep3 => 'اضغط «إضافة»، ثم افتح الواحة من الشاشة الرئيسية.';

  @override
  String get installIosDone => 'حسنًا';

  @override
  String inspectionAislePosition(int aisle, int aisles, int station, int stations) {
    return 'الممر $aisle من $aisles · المحطة $station من $stations في هذا الممر';
  }

  @override
  String inspectionRowTree(String row, String tree) {
    return 'الصف $row · الشجرة $tree';
  }

  @override
  String get inspectionHealthy => 'سليمة';

  @override
  String inspectionIssueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة',
      many: '$count مشكلة',
      few: '$count مشكلات',
      two: 'مشكلتان',
      one: 'مشكلة واحدة',
    );
    return '$_temp0';
  }

  @override
  String get inspectionIssuesDone => 'تم';

  @override
  String get inspectionAllHealthyNext => 'كلها سليمة · التالي';

  @override
  String inspectionNextTrees(String trees) {
    return 'التالي: $trees';
  }

  @override
  String inspectionAisleStart(int left, int right) {
    return 'ممر جديد: استدر وامشِ في الاتجاه المعاكس بين الصفين $left و$right.';
  }

  @override
  String inspectionAisleStartSingle(int row) {
    return 'ممر جديد: استدر وامشِ في الاتجاه المعاكس بجانب الصف $row.';
  }

  @override
  String inspectionAisleEnd(int aisle) {
    return 'هذه آخر محطة في هذا الممر. بعدها انتقل إلى الممر $aisle.';
  }

  @override
  String get inspectionExistingIssueHint => 'إلغاء تحديد مشكلة حالية لا يغلقها.';

  @override
  String get inspectionOpenMap => 'فتح الخريطة كاملة';

  @override
  String get inspectionMapTitle => 'خريطة الفحص';

  @override
  String inspectionMapSemantics(int station, int stations) {
    return 'خريطة القسم. المحطة $station من $stations. الأشجار الخضراء تم فحصها، والحمراء بها مشكلات، والبرتقالية هي المحطة الحالية.';
  }

  @override
  String get inspectionMapLegendDone => 'تم';

  @override
  String get inspectionMapLegendIssue => 'بها مشكلة';

  @override
  String get inspectionMapLegendCurrent => 'المحطة الحالية';

  @override
  String get inspectionMapNorth => 'الشمال';

  @override
  String get inspectionMapNorthShort => 'ش';

  @override
  String get inspectionMapWalkUp => 'اتجاه السير للأعلى';

  @override
  String get inspectionMapNorthUp => 'الشمال للأعلى';

  @override
  String get inspectionMapLegendPending => 'لم تُفحص بعد';

  @override
  String get inspectionMapLegendYou => 'أنت';

  @override
  String get inspectionMapLegendLine => 'خط ري';

  @override
  String get inspectionMapLegendValve => 'محبس';

  @override
  String get inspectionMapLegendFlush => 'محبس غسيل';

  @override
  String get inspectionMapWalkHint => 'اضغط على شجرة للإبلاغ عن مشكلة. الشجرة التي فحصتها تفتح محطتها.';

  @override
  String inspectionTreeAhead(int station) {
    return 'ستصل إلى هذه الشجرة في المحطة $station. تُحفظ المحطات بترتيب المشي.';
  }

  @override
  String get inspectionMapTapHint => 'اضغط على شجرة فحصتها لتعود إلى محطتها.';

  @override
  String inspectionJumpBlocked(int station) {
    return 'أكمل المحطة $station أولًا. تُحفظ المحطات بترتيب المشي.';
  }

  @override
  String inspectionLocationHere(int accuracy) {
    return 'أنت عند هذه المحطة (دقة الموقع ±$accuracy م).';
  }

  @override
  String inspectionLocationAway(int meters, int accuracy) {
    return 'تبعد هذه المحطة عنك نحو $meters م (دقة الموقع ±$accuracy م).';
  }

  @override
  String inspectionLocationAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يبدو أنك تجاوزت هذه المحطة بـ$count محطة.',
      many: 'يبدو أنك تجاوزت هذه المحطة بـ$count محطة.',
      few: 'يبدو أنك تجاوزت هذه المحطة بـ$count محطات.',
      two: 'يبدو أنك تجاوزت هذه المحطة بمحطتين.',
      one: 'يبدو أنك تجاوزت هذه المحطة بمحطة واحدة.',
    );
    return '$_temp0';
  }

  @override
  String inspectionLocationBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'يبدو أنك قبل هذه المحطة بـ$count محطة.',
      many: 'يبدو أنك قبل هذه المحطة بـ$count محطة.',
      few: 'يبدو أنك قبل هذه المحطة بـ$count محطات.',
      two: 'يبدو أنك قبل هذه المحطة بمحطتين.',
      one: 'يبدو أنك قبل هذه المحطة بمحطة واحدة.',
    );
    return '$_temp0';
  }

  @override
  String inspectionLocationOtherAisle(int aisle, int current) {
    return 'يبدو أنك في الممر $aisle، وهذه المحطة في الممر $current.';
  }

  @override
  String inspectionLocationOutside(int meters) {
    return 'أنت على بُعد نحو $meters م من هذا القسم.';
  }

  @override
  String get locationShow => 'إظهار موقعي';

  @override
  String get locationHide => 'إخفاء موقعي';

  @override
  String get locationFinding => 'جارٍ تحديد موقعك…';

  @override
  String locationWeak(int accuracy) {
    return 'إشارة الموقع ضعيفة (±$accuracy م). استعن بالصفوف وملصقات الأشجار لتحديد مكانك.';
  }

  @override
  String get locationDenied => 'الوصول إلى الموقع محظور. اسمح به لهذا التطبيق من إعدادات الهاتف.';

  @override
  String get locationServiceOff => 'شغّل خدمة الموقع (GPS) في الهاتف.';

  @override
  String get locationFailed => 'موقعك غير متاح الآن.';

  @override
  String mapLocationOutside(int meters) {
    return 'أنت على بُعد نحو $meters م خارج خريطة المزرعة.';
  }

  @override
  String get iconsGuideTitle => 'دليل الأيقونات';

  @override
  String get iconsGuideEyebrow => 'تعلّم الصور';

  @override
  String get iconsGuideIntro => 'كل نوع عمل ومشكلة وحالة له دائمًا نفس الصورة ونفس اللون في كل مكان في التطبيق.';

  @override
  String get iconsGuideSeverity => 'الخطورة والأولوية';

  @override
  String get iconsGuideTaskStatus => 'حالة المهمة';

  @override
  String get iconsGuideIssueStatus => 'حالة المشكلة';

  @override
  String get iconsGuideInventory => 'أصناف المخزون';

  @override
  String get iconsGuidePlanStatus => 'حالة الجدول';

  @override
  String get iconsGuideReviewDecision => 'مراجعة المهندس';

  @override
  String get scheduleRepeatField => 'يتكرر';

  @override
  String scheduleEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'كل $count يوم',
      many: 'كل $count يومًا',
      few: 'كل $count أيام',
      two: 'كل يومين',
      one: 'كل يوم',
    );
    return '$_temp0';
  }

  @override
  String scheduleEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'كل $count أسبوع',
      many: 'كل $count أسبوعًا',
      few: 'كل $count أسابيع',
      two: 'كل أسبوعين',
      one: 'كل أسبوع',
    );
    return '$_temp0';
  }

  @override
  String get scheduleDateWithinYear => 'يبدأ الجدول اليوم أو لاحقاً ويمكن أن يستمر حتى سنة.';

  @override
  String get scheduleAllWorkers => 'كل العمال';

  @override
  String get scheduleAllWorkersHint => 'إذا لم تختر أحداً، تُسند المهام لكل العمال.';

  @override
  String get scheduleErrRepeat => 'يتكرر الجدول كل 1 إلى 12 يوماً أو أسبوعاً.';

  @override
  String get scheduleErrStartPast => 'لا يمكن أن يكون تاريخ البدء في الماضي.';

  @override
  String get scheduleErrEndBeforeStart => 'يجب أن يكون تاريخ الانتهاء في يوم البدء أو بعده.';

  @override
  String get scheduleErrEndTooLate => 'يمكن أن يكون تاريخ الانتهاء بعد البدء بسنة على الأكثر.';

  @override
  String get scheduleErrRate => 'أدخل جرعة أكبر من صفر.';

  @override
  String get scheduleErrRateDetails => 'اختر طريقة حساب الجرعة.';

  @override
  String get scheduleErrIrrigationProduct => 'جداول الري لا تستخدم منتجاً.';

  @override
  String get scheduleErrTargets => 'اختر مكاناً واحداً على الأقل.';

  @override
  String get scheduleErrCombinedTargets => 'المهمة المجمّعة تحتاج أقساماً أو مناطق محددة، وليس المزرعة كلها.';

  @override
  String get scheduleErrCombinedKind => 'المهمة المجمّعة تجمع أماكن من نوع واحد فقط.';

  @override
  String get scheduleEdit => 'تعديل';

  @override
  String get scheduleEditTitle => 'تعديل الجدول';

  @override
  String get scheduleSaveChanges => 'حفظ التغييرات';

  @override
  String get scheduleCopy => 'نسخ';

  @override
  String get scheduleCopyTitle => 'نسخ الجدول';

  @override
  String get scheduleHistoryTitle => 'التنفيذات السابقة';

  @override
  String get scheduleHistoryEmpty => 'لا توجد مهام بعد. تُنشأ مهام كل تنفيذ قبله بيوم.';

  @override
  String get scheduleSkippedStock => 'تم التخطي: المخزون غير كافٍ';

  @override
  String get scheduleArchiveConfirmTitle => 'أرشفة هذا الجدول؟';

  @override
  String get scheduleArchiveConfirmBody => 'يتوقف عن إنشاء المهام ويختفي من القائمة. تبقى المهام التي أنشأها.';

  @override
  String scheduleDose(String amount, String unit, String basis) {
    return '$amount $unit · $basis';
  }

  @override
  String get scheduleShowArchived => 'إظهار المؤرشفة';

  @override
  String get scheduleRestore => 'استعادة';

  @override
  String get scheduleSkippedWarning => 'تم تخطي تنفيذات: المخزون غير كافٍ. أضف مخزوناً للمتابعة.';

  @override
  String get scheduleZonesAll => 'كل المناطق';

  @override
  String get scheduleZonesClear => 'إلغاء الاختيار';

  @override
  String get inventoryPhotoTitle => 'الصورة';

  @override
  String get inventoryPhotoHint => 'صورة الكيس أو العبوة تساعد الجميع على التعرّف عليه.';

  @override
  String get inventoryPhotoRemove => 'إزالة الصورة';

  @override
  String get inventoryPhotoWillRemove => 'ستُزال الصورة عند الحفظ.';

  @override
  String get inventoryPhotoPrepareFailed => 'تعذّر تجهيز هذه الصورة. جرّب صورة أخرى.';

  @override
  String get inventoryPhotoUploadFailed => 'تعذّر رفع الصورة. تحقّق من الاتصال وحاول مرة أخرى.';

  @override
  String get taskWhatToUse => 'ما الذي تستخدمه';

  @override
  String get taskProductUnknown => 'المنتج';

  @override
  String get taskStockShort => 'المخزون لا يكفي لهذه المهمة';

  @override
  String get taskFromSchedule => 'من الجدول';

  @override
  String get taskResultTitle => 'النتيجة';

  @override
  String get taskNoPhotos => 'لا توجد صور';

  @override
  String taskInStock(String quantity, String unit) {
    return 'في المخزن: $quantity $unit';
  }

  @override
  String taskUsedAmount(String quantity, String unit) {
    return 'تم استخدام $quantity $unit';
  }

  @override
  String taskShortBy(String quantity, String unit) {
    return 'نقص $quantity $unit';
  }

  @override
  String taskDoneBy(String name, String time) {
    return 'أنجزها $name · $time';
  }

  @override
  String taskApprovedBy(String name, String time) {
    return 'اعتمدها $name · $time';
  }

  @override
  String taskReturnedBy(String name, String time) {
    return 'أعادها $name · $time';
  }

  @override
  String taskCancelledBy(String name, String time) {
    return 'ألغاها $name · $time';
  }

  @override
  String taskAssignedTo(String names) {
    return 'إلى: $names';
  }

  @override
  String get notificationsEmpty => 'لا جديد.';

  @override
  String get notificationsMarkAllRead => 'تحديد الكل كمقروء';

  @override
  String get notificationsLoadFailed => 'تعذّر تحميل الإشعارات.';

  @override
  String get notifUnknown => 'تحديث من المزرعة';

  @override
  String notifTaskAssigned(String title) {
    return 'مهمة جديدة: $title';
  }

  @override
  String notifTaskReturned(String title) {
    return 'أُعيدت المهمة: $title';
  }

  @override
  String notifTaskNeedsReview(String title) {
    return 'بانتظار المراجعة: $title';
  }

  @override
  String notifTaskReminder(String title) {
    return 'لم تبدأ بعد: $title';
  }

  @override
  String notifIssueReported(String type, String tree) {
    return 'مشكلة جديدة: $type · الشجرة $tree';
  }

  @override
  String notifStockSkipped(String plan, String item) {
    return 'لم يُنفَّذ الجدول: $plan · لا يكفي $item';
  }

  @override
  String notifStockLow(String item, String quantity, String unit) {
    return 'مخزون منخفض: $item · المتبقي $quantity $unit';
  }

  @override
  String notifDailyTasks(String count) {
    return 'مهامك اليوم: $count';
  }

  @override
  String notifDailySummary(String completed, String issues, String review) {
    return 'اليوم: $completed منجزة · $issues مشاكل جديدة · $review بانتظار المراجعة';
  }

  @override
  String get pushCardTitle => 'استلم التنبيهات على هذا الهاتف';

  @override
  String get pushCardBody => 'المهام الجديدة والمُعادة والمشاكل العاجلة، حتى والتطبيق مغلق.';

  @override
  String get pushTurnOn => 'تفعيل التنبيهات';

  @override
  String get pushNeedsInstall => 'لاستلام التنبيهات على الآيفون، افتح التطبيق من الشاشة الرئيسية (مشاركة ثم إضافة إلى الشاشة الرئيسية).';

  @override
  String get pushDenied => 'التنبيهات محظورة لهذا التطبيق. فعّلها من إعدادات الهاتف.';

  @override
  String get pushFailed => 'تعذّر تفعيل التنبيهات. حاول مرة أخرى.';

  @override
  String get pushOn => 'التنبيهات مفعّلة على هذا الهاتف.';

  @override
  String get tasksFilterClear => 'إزالة التصفية';

  @override
  String get tasksFilterEmptyTitle => 'لا يوجد شيء هنا';

  @override
  String get tasksFilterEmptyMessage => 'لا توجد مهام تطابق هذه التصفية الآن.';

  @override
  String get tasksFocusOverdue => 'متأخرة';

  @override
  String get tasksFocusReview => 'بانتظار المراجعة';

  @override
  String get tasksFocusUnassigned => 'بدون مسؤول';

  @override
  String get tasksFocusInProgress => 'قيد التنفيذ';

  @override
  String get tasksFocusPerson => 'شخص واحد';

  @override
  String issuesZoneFilter(String zone) {
    return 'منطقة الري $zone';
  }

  @override
  String get dashboardUnavailable => 'لوحة المتابعة غير متاحة الآن.';

  @override
  String get dashboardTitle => 'لوحة متابعة المزرعة';

  @override
  String get dashboardAllClear => 'لا شيء ينتظرك اليوم';

  @override
  String dashboardNeedsYou(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count أمر ينتظرك اليوم',
      many: '$count أمرًا ينتظرك اليوم',
      few: '$count أمور تنتظرك اليوم',
      two: 'أمران ينتظرانك اليوم',
      one: 'أمر واحد ينتظرك اليوم',
    );
    return '$_temp0';
  }

  @override
  String get dashboardWholeFarm => 'المزرعة كلها';

  @override
  String dashboardSection(String code) {
    return 'القسم $code';
  }

  @override
  String get dashboardPeriodToday => 'اليوم';

  @override
  String dashboardPeriodDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: '$days يومًا',
      few: '$days أيام',
      two: 'يومان',
      one: 'يوم',
    );
    return '$_temp0';
  }

  @override
  String dashboardUpdatedAt(String time) {
    return 'آخر تحديث $time';
  }

  @override
  String dashboardOfflineSince(String time) {
    return 'بدون اتصال · أرقام الساعة $time';
  }

  @override
  String get dashboardRefresh => 'تحديث';

  @override
  String get dashboardLoadFailedTitle => 'تعذّر تحميل لوحة المتابعة';

  @override
  String get dashboardLoadFailedMessage => 'تأكد من الاتصال ثم حاول مرة أخرى.';

  @override
  String get dashboardNever => 'لم يحدث';

  @override
  String get dashboardToday => 'اليوم';

  @override
  String get dashboardYesterday => 'أمس';

  @override
  String dashboardDaysAgo(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'منذ $days يومًا',
      few: 'منذ $days أيام',
      two: 'منذ يومين',
      one: 'منذ يوم',
    );
    return '$_temp0';
  }

  @override
  String get dashboardAttentionEyebrow => 'قرار الآن';

  @override
  String get dashboardAttentionTitle => 'يحتاج انتباهك';

  @override
  String get dashboardAttentionNone => 'لا يوجد ما يحتاج قرارًا الآن.';

  @override
  String dashboardUrgentIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة عاجلة',
      few: '$count مشكلات عاجلة',
      two: 'مشكلتان عاجلتان',
      one: 'مشكلة عاجلة واحدة',
    );
    return '$_temp0';
  }

  @override
  String dashboardHighIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة مرتفعة',
      few: '$count مشكلات مرتفعة',
      two: 'مشكلتان مرتفعتان',
      one: 'مشكلة مرتفعة واحدة',
    );
    return '$_temp0';
  }

  @override
  String dashboardTasksToReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة للمراجعة',
      few: '$count مهام للمراجعة',
      two: 'مهمتان للمراجعة',
      one: 'مهمة واحدة للمراجعة',
    );
    return '$_temp0';
  }

  @override
  String dashboardOverdueTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة متأخرة',
      few: '$count مهام متأخرة',
      two: 'مهمتان متأخرتان',
      one: 'مهمة متأخرة واحدة',
    );
    return '$_temp0';
  }

  @override
  String dashboardPeopleNotStarted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخصًا لم يبدؤوا العمل اليوم',
      few: '$count أشخاص لم يبدؤوا العمل اليوم',
      two: 'شخصان لم يبدآ العمل اليوم',
    );
    return '$_temp0';
  }

  @override
  String dashboardPersonNotStarted(String name) {
    return '$name لم يبدأ العمل اليوم';
  }

  @override
  String dashboardUnfinishedInspection(String section) {
    return 'فحص لم يكتمل · القسم $section';
  }

  @override
  String dashboardInspectionProgress(String progress, String when) {
    return '$progress شجرة · آخر نشاط $when';
  }

  @override
  String dashboardIssuesToConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة للتأكيد',
      few: '$count مشكلات للتأكيد',
      two: 'مشكلتان للتأكيد',
      one: 'مشكلة واحدة للتأكيد',
    );
    return '$_temp0';
  }

  @override
  String get dashboardIssuesToConfirmHint => 'وُجدت أثناء فحص؛ أكّدها قبل الإصلاح';

  @override
  String dashboardUnassignedTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة بدون مسؤول',
      few: '$count مهام بدون مسؤول',
      two: 'مهمتان بدون مسؤول',
      one: 'مهمة واحدة بدون مسؤول',
    );
    return '$_temp0';
  }

  @override
  String dashboardStuckTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مهمة متوقفة قيد التنفيذ',
      few: '$count مهام متوقفة قيد التنفيذ',
      two: 'مهمتان متوقفتان قيد التنفيذ',
      one: 'مهمة واحدة متوقفة قيد التنفيذ',
    );
    return '$_temp0';
  }

  @override
  String dashboardIssuesWithoutTask(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة لا يعمل عليها أحد',
      few: '$count مشكلات لا يعمل عليها أحد',
      two: 'مشكلتان لا يعمل عليهما أحد',
      one: 'مشكلة واحدة لا يعمل عليها أحد',
    );
    return '$_temp0';
  }

  @override
  String get dashboardIssuesWithoutTaskHint => 'مفتوحة منذ أكثر من 7 أيام';

  @override
  String dashboardLowStock(String name) {
    return 'مخزون منخفض: $name';
  }

  @override
  String dashboardStockLeft(String amount) {
    return 'المتبقي $amount من الحد الأدنى';
  }

  @override
  String dashboardBlockedRun(String name) {
    return 'جدول تخطّى موعدًا لنقص المخزون: $name';
  }

  @override
  String dashboardNoMinimums(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count منتج بدون حد أدنى للمخزون',
      few: '$count منتجات بدون حد أدنى للمخزون',
      two: 'منتجان بدون حد أدنى للمخزون',
      one: 'منتج واحد بدون حد أدنى للمخزون',
    );
    return '$_temp0';
  }

  @override
  String get dashboardNoMinimumsHint => 'بدون حد أدنى لن يصلك تنبيه';

  @override
  String get dashboardActionOpen => 'فتح';

  @override
  String get dashboardActionReview => 'مراجعة';

  @override
  String get dashboardActionPlan => 'خطّط';

  @override
  String get dashboardActionAssign => 'إسناد';

  @override
  String get dashboardActionAddStock => 'إضافة';

  @override
  String get dashboardActionSet => 'ضبط';

  @override
  String get dashboardTodayEyebrow => 'هل يُنجز العمل؟';

  @override
  String get dashboardTodayTitle => 'عمل اليوم';

  @override
  String dashboardDoneOf(int done, int total) {
    return 'تم $done من $total';
  }

  @override
  String get dashboardNoTasksToday => 'لا توجد مهام مخططة لليوم.';

  @override
  String dashboardTodayBreakdown(int inProgress, int notStarted) {
    return '$inProgress قيد التنفيذ · $notStarted لم تبدأ';
  }

  @override
  String get dashboardNotStarted => 'لم يبدأ اليوم';

  @override
  String get dashboardNothingToday => 'لا شيء مخطط اليوم';

  @override
  String dashboardLastActivity(String time) {
    return 'آخر نشاط $time';
  }

  @override
  String dashboardPersonToday(int done, int total) {
    return '$done / $total اليوم';
  }

  @override
  String dashboardPersonOpen(int count) {
    return '$count مفتوحة';
  }

  @override
  String dashboardPersonOverdue(int count) {
    return '$count متأخرة';
  }

  @override
  String dashboardCall(String name) {
    return 'اتصال بـ $name';
  }

  @override
  String dashboardNumberCopied(String number) {
    return 'تم نسخ الرقم: $number';
  }

  @override
  String get dashboardNewTask => 'مهمة جديدة';

  @override
  String get dashboardHealthEyebrow => 'كيف حال الأشجار؟';

  @override
  String get dashboardHealthTitle => 'الفحص وصحة الأشجار';

  @override
  String dashboardCheckedRecently(int checked, int total, int days) {
    return 'فُحصت $checked من $total شجرة خلال آخر $days يومًا';
  }

  @override
  String get dashboardOffshootsEyebrow => 'يظهر لك وحدك';

  @override
  String get dashboardOffshootsTitle => 'الفسائل';

  @override
  String get dashboardOffshootsNone => 'لم تُعدّ أي فسائل بعد. عُدّها من زر تعديل الشجرة أو أثناء جولة الفحص.';

  @override
  String dashboardOffshootsUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'فسيلة',
      few: 'فسائل',
      two: 'فسيلتان',
      one: 'فسيلة',
    );
    return '$_temp0';
  }

  @override
  String dashboardOffshootsCounted(int counted, int trees) {
    return 'عُدّت على $counted من $trees شجرة';
  }

  @override
  String dashboardOffshootsAverage(String average, String when) {
    return '$average لكل شجرة معدودة · آخر عدّ $when';
  }

  @override
  String dashboardOffshootsTileCounted(int counted, int trees) {
    return 'عُدّ $counted من $trees';
  }

  @override
  String get dashboardOffshootsTileNone => 'لم تُعدّ';

  @override
  String get dashboardNothingChecked => 'لم تُفحص أي شجرة بعد، لذلك صحة الأشجار غير معروفة.';

  @override
  String dashboardProblemsAmongChecked(String percent, int withIssues, int checked) {
    return 'مشكلات بين الأشجار المفحوصة: $percent ($withIssues من $checked)';
  }

  @override
  String dashboardOpenIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة مفتوحة',
      few: '$count مشكلات مفتوحة',
      two: 'مشكلتان مفتوحتان',
      one: 'مشكلة مفتوحة واحدة',
    );
    return '$_temp0';
  }

  @override
  String dashboardPlanInspection(String code) {
    return 'خطّط الفحص التالي: القسم $code';
  }

  @override
  String get dashboardNotChecked => 'لم يُفحص';

  @override
  String get dashboardNeverChecked => 'لم يُفحص أبدًا';

  @override
  String get dashboardFocusEyebrow => 'بماذا نبدأ؟';

  @override
  String get dashboardFocusTitle => 'أين نركّز';

  @override
  String get dashboardFocusHint => 'مناطق الري مرتبة حسب خطورة مشكلاتها وقِدمها وانتشارها.';

  @override
  String get dashboardFocusNone => 'لا توجد نقاط مشكلات: لا مشكلات مفتوحة في أي منطقة.';

  @override
  String get dashboardLineProblem => 'مشكلة في الخط';

  @override
  String dashboardUrgentCount(int count) {
    return '$count عاجلة';
  }

  @override
  String dashboardZoneIssues(int issues, int trees, int zoneTrees) {
    String _temp0 = intl.Intl.pluralLogic(
      issues,
      locale: localeName,
      other: '$issues مشكلة',
      few: '$issues مشكلات',
      two: 'مشكلتان',
      one: 'مشكلة واحدة',
    );
    return '$_temp0 على $trees من $zoneTrees شجرة';
  }

  @override
  String dashboardLineProblemHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شجرة بها مشكلات مياه',
      few: '$count أشجار بها مشكلات مياه',
      two: 'شجرتان بهما مشكلات مياه',
      one: 'شجرة واحدة بها مشكلة مياه',
    );
    return '$_temp0: افحص المحبس والخط أولًا';
  }

  @override
  String dashboardZoneChecked(String when) {
    return 'آخر فحص $when';
  }

  @override
  String get dashboardZoneIssuesButton => 'المشكلات';

  @override
  String get dashboardZoneMapButton => 'الخريطة';

  @override
  String dashboardFixTask(int count) {
    return 'مهمة إصلاح ($count)';
  }

  @override
  String get dashboardProblemMap => 'افتح الخريطة مع المشكلات';

  @override
  String dashboardFixTitleLine(String zone) {
    return 'افحص المحبس والخط · $zone';
  }

  @override
  String dashboardFixTitle(String type, String zone) {
    return 'إصلاح $type · $zone';
  }

  @override
  String dashboardFixSheetTitle(String zone) {
    return 'مهمة إصلاح واحدة لـ $zone';
  }

  @override
  String dashboardFixSheetHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'تُضاف $count مشكلة مؤكدة إلى مهمة واحدة.',
      few: 'تُضاف $count مشكلات مؤكدة إلى مهمة واحدة.',
      two: 'تُضاف مشكلتان مؤكدتان إلى مهمة واحدة.',
      one: 'تُضاف مشكلة مؤكدة واحدة إلى المهمة.',
    );
    return '$_temp0 يعلّم العامل كل مشكلة عند إصلاحها. المشكلات التي تنتظر التأكيد لا تُضاف.';
  }

  @override
  String get dashboardFixTitleLabel => 'عنوان المهمة';

  @override
  String get dashboardFixWho => 'من سينفّذها؟';

  @override
  String get dashboardFixWhen => 'متى؟';

  @override
  String get dashboardTomorrow => 'غدًا';

  @override
  String get dashboardFixOffline => 'اتصل بالإنترنت لإنشاء هذه المهمة.';

  @override
  String get dashboardFixConflict => 'أُضيفت إحدى هذه المشكلات إلى مهمة أخرى. حدّث الصفحة وحاول مرة أخرى.';

  @override
  String get dashboardFixFailed => 'تعذّر إنشاء المهمة. حاول مرة أخرى.';

  @override
  String get dashboardFixCreate => 'إنشاء المهمة';

  @override
  String notifDailySummaryOverdue(String completed, String issues, String review, String overdue) {
    return 'اليوم: $completed منجزة · $issues مشاكل جديدة · $review بانتظار المراجعة · $overdue متأخرة';
  }

  @override
  String notifPeopleNotStarted(String names) {
    return 'لم يبدأ العمل بعد: $names';
  }

  @override
  String notifIssuesUnhandled(String count) {
    return '$count مشكلات عاجلة أو مرتفعة تنتظر أكثر من يوم بلا مسؤول';
  }

  @override
  String notifLineProblem(String zone, String waterTrees, String trees) {
    return 'مشكلة في خط الري في $zone: $waterTrees من $trees شجرة بها مشكلات مياه';
  }

  @override
  String notifSectionsNotChecked(String codes) {
    return 'لم تُفحص منذ 14 يومًا: الأقسام $codes';
  }

  @override
  String get dashboardTrendsEyebrow => 'أفضل أم أسوأ؟';

  @override
  String get dashboardTrendsToday => 'اليوم حتى الآن';

  @override
  String dashboardTrendsDays(int days) {
    String _temp0 = intl.Intl.pluralLogic(
      days,
      locale: localeName,
      other: 'آخر $days يومًا',
      few: 'آخر $days أيام',
      two: 'آخر يومين',
      one: 'آخر يوم',
    );
    return '$_temp0';
  }

  @override
  String get dashboardFound => 'مشكلات اكتُشفت';

  @override
  String get dashboardFixed => 'مشكلات أُصلحت';

  @override
  String get dashboardOpen => 'مفتوحة';

  @override
  String get dashboardSameAsBefore => 'مثل الفترة السابقة';

  @override
  String dashboardMoreThanBefore(int count) {
    return 'أكثر بـ $count من الفترة السابقة';
  }

  @override
  String dashboardFewerThanBefore(int count) {
    return 'أقل بـ $count من الفترة السابقة';
  }

  @override
  String dashboardFallingBehind(int count) {
    return 'نتأخر: اكتُشف $count أكثر مما أُصلح';
  }

  @override
  String get dashboardCatchingUp => 'نواكب: أُصلح بقدر ما اكتُشف';

  @override
  String dashboardOnTime(String percent, int onTime, int total) {
    return '$percent من المهام المنجزة تمت في يومها ($onTime من $total)';
  }

  @override
  String get dashboardOnTimeNone => 'لم تُنجز أي مهمة لها تاريخ في هذه الفترة.';

  @override
  String dashboardReturned(int returned, int reviewed) {
    return 'أُعيدت $returned من $reviewed مهمة رُوجعت لإعادة التنفيذ';
  }

  @override
  String get dashboardReviewedNone => 'لم تُراجع أي مهمة في هذه الفترة.';

  @override
  String dashboardDaysToFix(String days) {
    return '$days يوم في المتوسط من الإبلاغ حتى الإصلاح';
  }

  @override
  String get dashboardDaysToFixNone => 'لم تُصلح أي مشكلة في هذه الفترة.';

  @override
  String dashboardOpenIssuesWeeks(int weeks) {
    return 'المشكلات المفتوحة، آخر $weeks أسابيع';
  }

  @override
  String get dashboardShowWeeks => 'اعرض أرقام كل أسبوع';

  @override
  String get dashboardHideWeeks => 'أخفِ أرقام كل أسبوع';

  @override
  String get dashboardWeekEnding => 'الأسبوع حتى';

  @override
  String get dashboardComingEyebrow => 'ما القادم؟';

  @override
  String get dashboardComingTitle => 'المجدول للأيام السبعة القادمة';

  @override
  String get dashboardComingNone => 'لا توجد عمليات مجدولة في الأيام السبعة القادمة.';

  @override
  String dashboardPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مكانًا',
      few: '$count أماكن',
      two: 'مكانان',
      one: 'مكان واحد',
    );
    return '$_temp0';
  }

  @override
  String get dashboardAllWorkers => 'كل العمال';

  @override
  String dashboardPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count شخصًا',
      few: '$count أشخاص',
      two: 'شخصان',
      one: 'شخص واحد',
    );
    return '$_temp0';
  }

  @override
  String get dashboardStockShort => 'المخزون لا يكفي';

  @override
  String get dashboardAllSchedules => 'كل الجداول';

  @override
  String get inspectionReviewSummaryTitle => 'ملخص الفحص';

  @override
  String inspectionReviewTime(String start, String end, int minutes) {
    return '$start–$end ($minutes دقيقة)';
  }

  @override
  String inspectionReviewCoverage(int done, int total, int stations) {
    return '$done من $total شجرة · $stations محطة';
  }

  @override
  String inspectionReviewFound(int found, int still, int notSeen) {
    return '$found جديدة · $still ما زالت موجودة · $notSeen لم تعد تُرى';
  }

  @override
  String get inspectionReviewMapTitle => 'أماكن المشكلات';

  @override
  String inspectionReviewIssuesTitle(int count) {
    return 'المشكلات المكتشفة ($count)';
  }

  @override
  String get inspectionReviewAll => 'الكل';

  @override
  String get inspectionReviewNew => 'جديدة';

  @override
  String get inspectionReviewStill => 'ما زالت موجودة';

  @override
  String inspectionReviewNotSeenTitle(int count) {
    return 'لم تعد تُرى ($count)';
  }

  @override
  String get inspectionReviewWrong => 'خطأ';

  @override
  String get inspectionReviewWrongHint => 'ليست مشكلة: استبعادها';

  @override
  String get inspectionReviewKeep => 'إبقاء';

  @override
  String get inspectionReviewChangeSeverity => 'تغيير الخطورة';

  @override
  String get inspectionReviewChangeType => 'تغيير نوع المشكلة';

  @override
  String inspectionReviewWas(String type) {
    return 'كانت: $type';
  }

  @override
  String get inspectionReviewNextTitle => 'ما يحدث عند الاعتماد';

  @override
  String inspectionReviewWaterLine(int trees) {
    return '$trees شجرة ← مهمة واحدة للمياه والنقاطات لكل العمال';
  }

  @override
  String inspectionReviewWeedLine(int trees) {
    return '$trees شجرة ← مهمة أعشاب لكل العمال، ثم كل 14 يومًا حتى تُحل';
  }

  @override
  String inspectionReviewHealthLine(int trees) {
    return '$trees شجرة ← تتغير حالتها الصحية دون مهمة';
  }

  @override
  String inspectionReviewDate(String date) {
    return 'موعد المهام: $date';
  }

  @override
  String get inspectionReviewApprove => 'اعتماد الفحص';

  @override
  String get inspectionReviewApproved => 'تم اعتماد الفحص وإنشاء المهام للعمال.';

  @override
  String inspectionReviewWaterTitle(String section) {
    return 'مياه ونقاطات · القسم $section';
  }

  @override
  String inspectionReviewWeedTitle(String section) {
    return 'أعشاب ضارة · القسم $section';
  }

  @override
  String get inspectionReviewApproveFailed => 'تعذّر حفظ الاعتماد. تحقق من الاتصال وحاول مرة أخرى.';

  @override
  String get inspectionReviewNeedsConnection => 'الاعتماد يحتاج إلى اتصال.';

  @override
  String get inspectionReviewNoIssues => 'لم تُكتشف مشكلات. الاعتماد لا يغيّر شيئًا في الأشجار.';

  @override
  String get inspectionReviewLoadFailed => 'تعذّر تحميل الفحص.';

  @override
  String inspectionReviewTreeFilter(String code) {
    return 'الشجرة $code';
  }

  @override
  String get taskWeedFollowUps => 'متابعة الأعشاب';

  @override
  String taskWeedRound(int round) {
    return 'الجولة $round. المتابعة التالية بعد 14 يومًا من إنهاء هذه المهمة، للأشجار التي ما زالت بها أعشاب.';
  }

  @override
  String get taskWeedStopped => 'توقفت المتابعة.';

  @override
  String get taskWeedResolved => 'أُزيلت كل الأعشاب. لا متابعة بعد الآن.';

  @override
  String get taskWeedStop => 'إيقاف المتابعة';

  @override
  String get tasksStatusNew => 'جديدة';

  @override
  String get tasksStatusInProgress => 'قيد التنفيذ';

  @override
  String get tasksStatusReview => 'بانتظار المراجعة';

  @override
  String get tasksStatusDone => 'منتهية';

  @override
  String get tasksStatusCancelled => 'ملغاة';

  @override
  String tasksStatusChip(String label, int count) {
    return '$label $count';
  }

  @override
  String get tasksFiltersButton => 'تصفية';

  @override
  String tasksFiltersButtonCount(int count) {
    return 'تصفية ($count)';
  }

  @override
  String get tasksFiltersTitle => 'تصفية المهام';

  @override
  String get tasksFilterDate => 'التاريخ';

  @override
  String get tasksDateAny => 'أي تاريخ';

  @override
  String get tasksDateOverdue => 'متأخرة';

  @override
  String get tasksDateToday => 'اليوم';

  @override
  String get tasksDateWeek => 'الأيام السبعة القادمة';

  @override
  String get tasksDateNone => 'بدون تاريخ';

  @override
  String get tasksFilterPerson => 'الشخص';

  @override
  String get tasksPersonAnyone => 'أي شخص';

  @override
  String get tasksPersonMe => 'أنا';

  @override
  String get tasksPersonNobody => 'بدون مسؤول';

  @override
  String get tasksFilterSection => 'القسم';

  @override
  String get tasksSectionAll => 'كل الأقسام';

  @override
  String get tasksFilterType => 'النوع';

  @override
  String get tasksFilterPriority => 'الأولوية';

  @override
  String get tasksFiltersApply => 'عرض المهام';

  @override
  String get tasksFiltersReset => 'إعادة ضبط';

  @override
  String get tasksFilterClearAll => 'مسح الكل';

  @override
  String get tasksShareLink => 'نسخ الرابط';

  @override
  String get tasksLinkCopied => 'تم نسخ الرابط';

  @override
  String get tasksOverdueBadge => 'متأخرة';

  @override
  String get taskMenuMore => 'إجراءات أخرى';

  @override
  String get taskCancelAction => 'إلغاء المهمة';

  @override
  String get taskDeleteAction => 'حذف المهمة';

  @override
  String get taskRestoreAction => 'استعادة';

  @override
  String taskCancelTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إلغاء $count مهام؟',
      one: 'إلغاء هذه المهمة؟',
    );
    return '$_temp0';
  }

  @override
  String taskDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حذف $count مهام؟',
      one: 'حذف هذه المهمة؟',
    );
    return '$_temp0';
  }

  @override
  String get taskCancelExplain => 'سيُبلَّغ المكلفون بها، وتنتقل إلى الملغاة.';

  @override
  String get taskDeleteExplain => 'تختفي عن الجميع إلا أنت. لا يُمسح شيء، ويمكنك استعادتها من الملغاة.';

  @override
  String get taskRemovalStartedWarning => 'بدأ أحدهم العمل عليها بالفعل.';

  @override
  String get taskRemovalInspectionWarning => 'يُلغى فحصها أيضًا، وتبقى المحطات المحفوظة.';

  @override
  String get taskRemovalPhotosWarning => 'لها صور، وتبقى محفوظة.';

  @override
  String taskRemovalTold(String names) {
    return 'سيُبلَّغ: $names';
  }

  @override
  String get taskRemovalReason => 'السبب؟';

  @override
  String get taskReasonMistake => 'أُنشئت بالخطأ';

  @override
  String get taskReasonDuplicate => 'مكررة';

  @override
  String get taskReasonNotNeeded => 'لم تعد لازمة';

  @override
  String get taskReasonOther => 'سبب آخر';

  @override
  String get taskRemovalNote => 'ملاحظة (اختياري)';

  @override
  String get taskRemovalNoteRequired => 'اكتب سببًا قصيرًا';

  @override
  String taskCancelConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'إلغاء $count مهام',
      one: 'إلغاء المهمة',
    );
    return '$_temp0';
  }

  @override
  String taskDeleteConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حذف $count مهام',
      one: 'حذف المهمة',
    );
    return '$_temp0';
  }

  @override
  String get taskRemovalKeep => 'إبقاؤها';

  @override
  String taskCancelledDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'أُلغيت $count مهام',
      one: 'أُلغيت المهمة',
    );
    return '$_temp0';
  }

  @override
  String taskDeletedDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'حُذفت $count مهام',
      one: 'حُذفت المهمة',
    );
    return '$_temp0';
  }

  @override
  String get taskUndo => 'تراجع';

  @override
  String get taskRestoredDone => 'استُعيدت المهمة';

  @override
  String taskRestoredIssuesMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'استُعيدت المهمة. $count من مشكلاتها صارت على مهام أخرى.',
      one: 'استُعيدت المهمة. مشكلة واحدة منها صارت على مهمة أخرى.',
    );
    return '$_temp0';
  }

  @override
  String get taskRemovalNeedsInternet => 'يحتاج إلى إنترنت';

  @override
  String get taskRemovalFailed => 'تعذّر ذلك. حاول مرة أخرى.';

  @override
  String taskDeletedBy(String name, String time) {
    return 'حذفها $name · $time';
  }

  @override
  String get taskDeletedBanner => 'محذوفة. أنت وحدك ترى هذه المهمة.';

  @override
  String get taskDeletedBadge => 'محذوفة';

  @override
  String get activityDeleted => 'تم حذف المهمة';

  @override
  String get activityRestored => 'تمت استعادة المهمة';

  @override
  String tasksSelectCount(int count) {
    return '$count محددة';
  }

  @override
  String get tasksSelectCancel => 'إلغاء';

  @override
  String get tasksSelectDelete => 'حذف';

  @override
  String get tasksSelectDone => 'تم';

  @override
  String notifTaskCancelled(String title) {
    return 'أُلغيت المهمة: $title';
  }

  @override
  String notifTaskRestored(String title) {
    return 'عادت المهمة: $title';
  }

  @override
  String get treeOffshootHistory => 'سجل الفسائل';

  @override
  String get treeOffshootHistoryEmpty => 'لا توجد أعداد بعد.';

  @override
  String get treeOffshootHistoryLoadFailed => 'تعذر تحميل سجل الفسائل. إعادة المحاولة';

  @override
  String treeOffshootChangeUp(int change, String date) {
    return '+$change منذ $date';
  }

  @override
  String treeOffshootChangeDown(int change, String date) {
    return '−$change منذ $date';
  }

  @override
  String treeOffshootChangeNone(String date) {
    return 'بلا تغيير منذ $date';
  }

  @override
  String treeOffshootFromInspection(String section) {
    return 'فحص القطاع $section';
  }

  @override
  String get treeOffshootFromInspectionNoSection => 'فحص';

  @override
  String get treeOffshootFromEdit => 'نموذج التعديل';

  @override
  String treeOffshootShowAll(int count) {
    return 'عرض الكل ($count)';
  }

  @override
  String treeOffshootChartSemantics(int first, int last) {
    return 'أعداد الفسائل عبر الزمن، من $first إلى $last';
  }

  @override
  String get mapIssueTimeFilter => 'متى';

  @override
  String get mapIssueTimeOpenNow => 'مفتوحة الآن';

  @override
  String get mapIssueTimeClosedNow => 'كانت سابقاً وأُغلقت';

  @override
  String get mapIssueTimeAnyTime => 'في أي وقت';

  @override
  String get issuesHistoryByIssue => 'حسب المشكلة';

  @override
  String get issuesHistoryByTree => 'حسب الشجرة';

  @override
  String issuesTreePastCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count مشكلة سابقة',
      few: '$count مشكلات سابقة',
      two: 'مشكلتان سابقتان',
      one: 'مشكلة سابقة واحدة',
    );
    return '$_temp0';
  }

  @override
  String issuesTreeLastClosed(String type, String date) {
    return 'الأخيرة: $type، أُغلقت $date';
  }

  @override
  String get speechTestTitle => 'اختبار الصوت';

  @override
  String get speechTestIntro => 'يختبر ما يسمعه هذا الهاتف باللهجة المصرية قبل تشغيل المساعد الصوتي. اختر كلمة ودع العامل يسمعها، ثم اضغط الميكروفون وهو يقولها. لا يُحفظ شيء ولا يُرسل إلى المزرعة.';

  @override
  String get speechTestRecognitionYes => 'هذا المتصفح يحوّل الكلام إلى نص.';

  @override
  String get speechTestRecognitionNo => 'هذا المتصفح لا يحوّل الكلام إلى نص. استخدم Chrome على أندرويد.';

  @override
  String get speechTestSynthesisNo => 'هذا المتصفح لا ينطق النص.';

  @override
  String get speechTestVoicesLoading => 'جارٍ البحث عن أصوات عربية…';

  @override
  String get speechTestNoArabicVoice => 'لا يوجد صوت عربي على هذا الهاتف. ثبّت العربية من إعدادات تحويل النص إلى كلام من Google.';

  @override
  String speechTestArabicVoices(String names) {
    return 'الأصوات العربية: $names';
  }

  @override
  String get speechTestVoices => 'الأصوات العربية';

  @override
  String get speechTestPickWord => 'الكلمة المطلوب اختبارها';

  @override
  String get speechTestFree => 'كلام حر';

  @override
  String get speechTestListen => 'استمع';

  @override
  String get speechTestStop => 'إيقاف الاستماع';

  @override
  String get speechTestListening => 'جارٍ الاستماع… تكلم الآن';

  @override
  String get speechTestTap => 'اضغط الميكروفون وتكلم';

  @override
  String get speechTestSpeakBack => 'انطق ما تم سماعه بصوت عالٍ';

  @override
  String get speechTestSayAgain => 'انطقها مرة أخرى';

  @override
  String speechTestRight(String word) {
    return 'سُمعت صحيحة: $word';
  }

  @override
  String speechTestWrong(String word) {
    return 'لم تُسمع كـ $word';
  }

  @override
  String speechTestTotal(int right, int tries) {
    return 'صحيح $right من $tries';
  }

  @override
  String get speechTestCopy => 'نسخ النتائج';

  @override
  String get speechTestCopied => 'تم نسخ النتائج';

  @override
  String get speechTestReportTitle => 'نتائج اختبار الصوت';

  @override
  String get speechTestErrorMic => 'الميكروفون محظور. اسمح به لهذا التطبيق من إعدادات الموقع في Chrome.';

  @override
  String get speechTestErrorNoSpeech => 'لم يُسمع شيء. حاول مرة أخرى بالقرب من الهاتف.';

  @override
  String get speechTestErrorNetwork => 'الكلام يحتاج إلى إنترنت. تحقق من الاتصال.';

  @override
  String get speechTestErrorAudio => 'تعذّر استخدام الميكروفون.';

  @override
  String get speechTestErrorLanguage => 'هذا الهاتف لا يدعم التعرّف على اللهجة المصرية.';

  @override
  String speechTestErrorOther(String code) {
    return 'توقف الكلام ($code).';
  }

  @override
  String get assistantTitle => 'المساعد الصوتي';

  @override
  String get assistantMoreTile => 'المساعد الصوتي';

  @override
  String get assistantTapToTalk => 'اضغط واسأل';

  @override
  String get assistantListening => 'جارٍ الاستماع…';

  @override
  String get assistantThinking => 'جارٍ التفكير…';

  @override
  String get assistantSpeaking => 'جارٍ الكلام…';

  @override
  String get assistantStopSpeaking => 'إيقاف الكلام';

  @override
  String get assistantTypeHint => 'اكتب سؤالك';

  @override
  String get assistantSend => 'إرسال';

  @override
  String get assistantNoMic => 'الكلام غير متاح في هذا المتصفح. اكتب سؤالك بدلًا من ذلك.';

  @override
  String get assistantNoFarm => 'انضم إلى مزرعة لاستخدام المساعد.';

  @override
  String assistantUsage(int used, int limit) {
    return '$used من $limit سؤال اليوم';
  }

  @override
  String get assistantConfirm => 'نعم، نفّذ';

  @override
  String get assistantCancel => 'إلغاء';

  @override
  String notifVoiceSummary(String changes, String requests) {
    return 'المساعد الصوتي النهارده: $changes تغيير · $requests طلب';
  }
}
