import 'package:intl/intl.dart' as intl;

import 'app_localizations.dart';

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'Al Wahat Farm Operations';

  @override
  String get brandName => 'Al Wahat';

  @override
  String get navHome => 'Home';

  @override
  String get navMap => 'Map';

  @override
  String get navScan => 'Scan';

  @override
  String get navTasks => 'Tasks';

  @override
  String get navMore => 'More';

  @override
  String get notifications => 'Notifications';

  @override
  String get commonRetry => 'Retry';

  @override
  String get commonCancel => 'Cancel';

  @override
  String get commonSave => 'Save';

  @override
  String get commonClose => 'Close';

  @override
  String get commonBack => 'Back';

  @override
  String get commonLoading => 'Loading…';

  @override
  String get commonAll => 'All';

  @override
  String get commonClear => 'Clear';

  @override
  String get commonApply => 'Apply';

  @override
  String routeUnavailable(String path) {
    return 'Route unavailable: $path';
  }

  @override
  String get routeUnavailableHome => 'Go to Home';

  @override
  String get commonCamera => 'Camera';

  @override
  String get commonGallery => 'Gallery';

  @override
  String get commonRemove => 'Remove';

  @override
  String get offlineBanner => 'Offline · showing cached farm and task data';

  @override
  String get offlineBannerSemantics => 'You are offline. Showing cached farm and task data.';

  @override
  String get languageLabel => 'Language';

  @override
  String get languageSystem => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageArabic => 'العربية';

  @override
  String get loginWelcomeTitle => 'Welcome to\nAl Wahat.';

  @override
  String get loginEyebrow => 'Farm operations';

  @override
  String get loginSignInTitle => 'Sign in';

  @override
  String get loginSignInSubtitle => 'Use your farm operations account.';

  @override
  String get loginEmailLabel => 'Email';

  @override
  String get loginPasswordLabel => 'Password';

  @override
  String get loginSignInButton => 'Sign in';

  @override
  String get loginNotConfigured => 'Supabase is not configured. Run with --dart-define-from-file=config.json.';

  @override
  String get loginInvalidEmail => 'Enter a valid email address';

  @override
  String get loginInvalidPassword => 'Password is required';

  @override
  String get loginFailed => 'Unable to sign in. Check your connection.';

  @override
  String homeDateEyebrow(String weekday, String date) {
    return '$weekday · $date';
  }

  @override
  String get homeHeroTitle => 'Your farm.\nTree by tree.';

  @override
  String get homeHeroLede => 'Field operations grounded in every mapped tree and irrigation zone.';

  @override
  String get homeScanTreeQr => 'Scan Tree QR';

  @override
  String get homeLiveMapData => 'Live map data';

  @override
  String get homeFarmOverview => 'Al Wahat farm overview';

  @override
  String get homeMappedTrees => 'Mapped trees';

  @override
  String get homeSections => 'Sections';

  @override
  String get homeIrrigationZones => 'Irrigation zones';

  @override
  String get homePlantingPits => 'Planting pits';

  @override
  String get homeOpenMap => 'Open coordinate map';

  @override
  String get homeTodaysTasks => 'Today’s tasks';

  @override
  String get homeNoTasksToday => 'No tasks are scheduled for today.';

  @override
  String get homeViewAllTasks => 'View all tasks';

  @override
  String get homeWorkspaceUnavailable => 'Task workspace is unavailable.';

  @override
  String get moreEyebrow => 'Account and sync';

  @override
  String get moreTitle => 'More';

  @override
  String get moreFarmMember => 'Farm member';

  @override
  String get moreRoleResolves => 'Role resolves from active farm membership';

  @override
  String moreSignedInAs(String name) {
    return 'Signed in as $name';
  }

  @override
  String get syncOnline => 'Online';

  @override
  String get syncOffline => 'Offline';

  @override
  String get syncOnlineSubtitle => 'Online · farm data is kept up to date';

  @override
  String get syncOfflineSubtitle => 'Offline · showing cached farm and task data';

  @override
  String get syncStatusOnlineSemantics => 'Sync status online';

  @override
  String get syncStatusOfflineSemantics => 'Sync status offline';

  @override
  String get syncDefaultSubtitle => 'Farm data refreshes whenever you are online';

  @override
  String get logout => 'Log out';

  @override
  String get logoutUnsentTitle => 'Changes not uploaded yet';

  @override
  String logoutUnsentBody(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes on this device have not been uploaded.',
      one: '1 change on this device has not been uploaded.',
    );
    return '$_temp0 Logging out deletes them. Connect to the internet and wait for them to sync first.';
  }

  @override
  String get logoutAnyway => 'Log out anyway';

  @override
  String get syncTitle => 'Sync';

  @override
  String get syncStatusAllSynced => 'All changes are synced';

  @override
  String syncStatusPending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes waiting to sync',
      one: '1 change waiting to sync',
    );
    return '$_temp0';
  }

  @override
  String syncStatusFailed(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count changes failed to sync',
      one: '1 change failed to sync',
    );
    return '$_temp0';
  }

  @override
  String get syncSyncing => 'Syncing…';

  @override
  String get syncNow => 'Sync now';

  @override
  String get syncRetryFailed => 'Retry failed changes';

  @override
  String get syncPendingBadge => 'Pending sync';

  @override
  String get syncReviewFailed => 'Review failed changes';

  @override
  String get failedOpsEyebrow => 'Sync';

  @override
  String get failedOpsTitle => 'Failed changes';

  @override
  String get failedOpsIntro => 'These changes could not be synced to the farm. Retry them, or discard the ones you no longer need.';

  @override
  String get failedOpsUnavailable => 'Sync is not available right now.';

  @override
  String get failedOpsEmptyTitle => 'No failed changes';

  @override
  String get failedOpsEmptyMessage => 'Everything has synced or is still waiting to sync.';

  @override
  String get failedOpsRetryAll => 'Retry all';

  @override
  String get failedOpsRetry => 'Retry';

  @override
  String get failedOpsDiscard => 'Discard';

  @override
  String get failedOpsDiscardConfirmTitle => 'Discard this change?';

  @override
  String get failedOpsDiscardConfirmMessage => 'This change will be removed and will not be sent to the farm. This cannot be undone.';

  @override
  String get failedOpsKindStartTask => 'Start task';

  @override
  String get failedOpsKindCompleteTask => 'Complete task';

  @override
  String get failedOpsKindSetAssignments => 'Update assignments';

  @override
  String get failedOpsKindAddTaskPhoto => 'Task evidence photo';

  @override
  String get failedOpsKindCreateTask => 'Create task';

  @override
  String get failedOpsKindReportIssue => 'Report tree issue';

  @override
  String get failedOpsKindReviewTask => 'Review decision';

  @override
  String get gateAccessUnavailableTitle => 'Farm access unavailable';

  @override
  String get gateProfileMissing => 'Your account profile has not been provisioned.';

  @override
  String get gateProfileInactive => 'Your account is inactive.';

  @override
  String get gateNoMembership => 'No active operational farm membership is assigned.';

  @override
  String get gateLoadFailedTitle => 'Unable to load farm access';

  @override
  String get gateLoadFailedMessage => 'Check your connection and try again.';

  @override
  String get hierarchyFailedTitle => 'Unable to load farm data';

  @override
  String get hierarchyFailedMessage => 'Check your connection and farm access, then try again.';

  @override
  String get roleOwner => 'Owner';

  @override
  String get roleAgriculturalEngineer => 'Agricultural engineer';

  @override
  String get roleWorker => 'Worker';

  @override
  String get roleAccountant => 'Accountant';

  @override
  String get roleObserverOwner => 'Owner (view only)';

  @override
  String get taskStatusDraft => 'Draft';

  @override
  String get taskStatusAssigned => 'Assigned';

  @override
  String get taskStatusInProgress => 'In progress';

  @override
  String get taskStatusCompleted => 'Completed';

  @override
  String get taskStatusNeedsReview => 'Needs review';

  @override
  String get taskStatusApproved => 'Approved';

  @override
  String get taskStatusReturned => 'Returned';

  @override
  String get taskStatusCancelled => 'Cancelled';

  @override
  String get taskTypeIrrigation => 'Irrigation';

  @override
  String get taskTypeFertilization => 'Fertilization';

  @override
  String get taskTypeHarmfulWeedControl => 'Harmful weed control';

  @override
  String get taskTypePestControl => 'Pest control';

  @override
  String get taskTypeDiseaseControl => 'Disease control';

  @override
  String get taskTypeDripperMaintenance => 'Dripper maintenance';

  @override
  String get taskTypeTreeInspection => 'Tree inspection';

  @override
  String get taskTypeEngineerReview => 'Engineer review';

  @override
  String get taskTypeGeneral => 'General field work';

  @override
  String get priorityLow => 'Low';

  @override
  String get priorityMedium => 'Medium';

  @override
  String get priorityHigh => 'High';

  @override
  String get priorityUrgent => 'Urgent';

  @override
  String get activityCreated => 'Task created';

  @override
  String get activityAssigned => 'Assignments updated';

  @override
  String get activityUnassigned => 'Assignments cleared';

  @override
  String get activityStarted => 'Work started';

  @override
  String get activityCompleted => 'Work completed';

  @override
  String get activityFlaggedForReview => 'Sent for engineer review';

  @override
  String get activityReviewedApproved => 'Work approved';

  @override
  String get activityReviewedReturned => 'Returned for correction';

  @override
  String get activityCommented => 'Comment added';

  @override
  String get activityCancelled => 'Task cancelled';

  @override
  String get activityPhotoAdded => 'Evidence added';

  @override
  String get photoTypeBefore => 'Before work';

  @override
  String get photoTypeAfter => 'After work';

  @override
  String get photoTypeEvidence => 'Evidence';

  @override
  String get photoTypeIssue => 'Issue';

  @override
  String get photoTypeReview => 'Review';

  @override
  String get issueTypeInsufficientIrrigation => 'Insufficient irrigation';

  @override
  String get issueTypeExcessIrrigation => 'Too much water';

  @override
  String get issueTypeDripperProblem => 'Dripper problem';

  @override
  String get issueTypeHarmfulWeed => 'Harmful weed';

  @override
  String get issueTypePestOrDisease => 'Pest or disease';

  @override
  String get issueTypeTreeDamage => 'Tree damage';

  @override
  String get issueTypePalmWeevil => 'Palm weevil';

  @override
  String get issueTypeDwarfism => 'Dwarfism';

  @override
  String get issueTypeYellowLeaves => 'Yellow leaves';

  @override
  String get issueTypeOther => 'Other';

  @override
  String get reviewDecisionApproved => 'Approved';

  @override
  String get reviewDecisionReturned => 'Returned for correction';

  @override
  String get reviewDecisionFollowUp => 'Follow-up required';

  @override
  String get reviewActionApprove => 'Approve';

  @override
  String get reviewActionReturn => 'Return for correction';

  @override
  String get reviewActionFollowUp => 'Request follow-up';

  @override
  String get tasksEyebrow => 'Field operations';

  @override
  String get tasksTitle => 'Farm tasks';

  @override
  String get tasksCreate => 'Create';

  @override
  String get tasksFilterToday => 'Today';

  @override
  String tasksFilterAll(int count) {
    return 'All ($count)';
  }

  @override
  String get tasksViewList => 'List';

  @override
  String get tasksViewCalendar => 'Calendar';

  @override
  String get tasksCalendarPreviousMonth => 'Previous month';

  @override
  String get tasksCalendarNextMonth => 'Next month';

  @override
  String get tasksCalendarToday => 'Today';

  @override
  String tasksCalendarTasksForDate(String date) {
    return 'Tasks for $date';
  }

  @override
  String tasksCalendarTaskCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get tasksCalendarNoTasksTitle => 'No tasks on this date';

  @override
  String get tasksCalendarNoTasksManager => 'Choose another date or create a new task.';

  @override
  String get tasksCalendarNoTasksWorker => 'Choose another date to view tasks assigned to you.';

  @override
  String get tasksCalendarNoTasksObserver => 'Choose another date.';

  @override
  String get tasksLoadingTitle => 'Loading farm tasks';

  @override
  String get tasksLoadingMessage => 'Checking your role-filtered task queue…';

  @override
  String get tasksLoadFailedTitle => 'Tasks could not be loaded';

  @override
  String get tasksFailureDefault => 'Unable to load farm tasks. Check your connection and try again.';

  @override
  String get tasksEmptyTodayTitle => 'No tasks scheduled today';

  @override
  String get tasksEmptyAllTitle => 'No visible tasks';

  @override
  String get tasksEmptyManager => 'Create a task, or choose another day or filter.';

  @override
  String get tasksEmptyWorker => 'Only active tasks assigned to you appear here.';

  @override
  String get tasksEmptyObserver => 'Choose another day or filter.';

  @override
  String get reviewQueueEntryTitle => 'Review queue';

  @override
  String get reviewQueueEntryNone => 'No tasks awaiting review';

  @override
  String reviewQueueEntryCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks awaiting review',
      one: '1 task awaiting review',
    );
    return '$_temp0';
  }

  @override
  String targetTree(String code) {
    return 'Tree $code';
  }

  @override
  String get targetTreeGeneric => 'Tree';

  @override
  String targetZone(String code) {
    return 'Zone $code';
  }

  @override
  String get targetZoneGeneric => 'Irrigation zone';

  @override
  String targetSection(String code) {
    return 'Section $code';
  }

  @override
  String get targetSectionGeneric => 'Farm section';

  @override
  String get targetWholeFarm => 'Whole farm';

  @override
  String get scheduleNotScheduled => 'Not scheduled';

  @override
  String scheduleDue(String value) {
    return 'Due $value';
  }

  @override
  String get taskDetailEyebrow => 'Task detail';

  @override
  String get backToTasks => 'Back to tasks';

  @override
  String get detailType => 'Type';

  @override
  String get detailTarget => 'Where';

  @override
  String get detailSchedule => 'When';

  @override
  String get detailPriority => 'Priority';

  @override
  String get detailPlannedDuration => 'Planned duration';

  @override
  String durationMinutes(int minutes) {
    return '$minutes minutes';
  }

  @override
  String get detailDescription => 'Description';

  @override
  String get detailInstructions => 'Instructions';

  @override
  String get assignmentsTitle => 'Assignments';

  @override
  String get editAction => 'Edit';

  @override
  String get noActiveAssignees => 'No active assignees.';

  @override
  String assignedAt(String value) {
    return 'Assigned $value';
  }

  @override
  String get assignedFarmMember => 'Assigned farm member';

  @override
  String get actionsTitle => 'Actions';

  @override
  String get startTask => 'Start task';

  @override
  String get completeAction => 'Complete';

  @override
  String get addEvidence => 'Add evidence';

  @override
  String evidenceCount(int count) {
    return 'Evidence ($count)';
  }

  @override
  String get noEvidence => 'No task evidence has been registered.';

  @override
  String get activityTitle => 'Activity';

  @override
  String get noActivity => 'No task activity is visible.';

  @override
  String get editAssignments => 'Edit assignments';

  @override
  String get noOperationalMembers => 'No active operational members are available.';

  @override
  String get saveAssignments => 'Save assignments';

  @override
  String get completeTaskTitle => 'Complete task';

  @override
  String get completionNote => 'Completion note';

  @override
  String get sendForReview => 'Send for engineer review';

  @override
  String get optionalCompletionEvidence => 'Optional completion evidence';

  @override
  String selectedFile(String file) {
    return 'Selected: $file';
  }

  @override
  String get evidenceTypeLabel => 'Evidence type';

  @override
  String get evidenceCaptionLabel => 'Evidence caption';

  @override
  String get confirmCompletion => 'Confirm completion';

  @override
  String get addTaskEvidenceTitle => 'Add task evidence';

  @override
  String get choosePhotoToContinue => 'Choose a photo to continue.';

  @override
  String get captionLabel => 'Caption';

  @override
  String get saveEvidence => 'Save evidence';

  @override
  String get unableToLoadTask => 'Unable to load this task.';

  @override
  String get taskWorkspaceUnavailable => 'Task workspace is unavailable.';

  @override
  String get stageReady => 'Ready';

  @override
  String get stageStarting => 'Starting task…';

  @override
  String get stageAssigning => 'Saving assignments…';

  @override
  String get stagePickingEvidence => 'Preparing evidence…';

  @override
  String get stageUploadingEvidence => 'Uploading private evidence…';

  @override
  String get stageRegisteringEvidence => 'Registering evidence…';

  @override
  String get stageCompleting => 'Completing task…';

  @override
  String get msgTaskStarted => 'Task started.';

  @override
  String get msgAssignmentsUpdated => 'Assignments updated.';

  @override
  String get msgTaskEvidenceSaved => 'Task evidence saved.';

  @override
  String get msgEvidenceQueuedOffline => 'Evidence saved offline. It will upload when you\'re back online.';

  @override
  String get msgTaskCompleted => 'Task completed.';

  @override
  String get msgTaskCompletedReview => 'Task completed and sent for engineer review.';

  @override
  String get errTaskStart => 'The task could not be started.';

  @override
  String get errAssignmentsUpdate => 'Assignments could not be updated.';

  @override
  String get errEvidencePrepare => 'Unable to prepare that evidence photo.';

  @override
  String get errEvidenceRegister => 'Evidence registration was not confirmed. You can safely retry.';

  @override
  String get errTaskComplete => 'The task could not be completed.';

  @override
  String get errCompletionUnconfirmed => 'Evidence is saved, but task completion was not confirmed. Retry completion without uploading again.';

  @override
  String get createEyebrow => 'Plan field work';

  @override
  String get createTitle => 'Create task';

  @override
  String get taskTitleField => 'Task title *';

  @override
  String get enterTaskTitle => 'Enter a task title';

  @override
  String get taskTypeField => 'Task type';

  @override
  String get descriptionField => 'Description';

  @override
  String get workerInstructionsField => 'Worker instructions';

  @override
  String get targetTitle => 'Target';

  @override
  String get scopeField => 'Scope';

  @override
  String get scopeWholeFarm => 'Whole farm';

  @override
  String get scopeSection => 'Section';

  @override
  String get scopeZone => 'Irrigation zone';

  @override
  String get scopeTree => 'Tree';

  @override
  String get scheduleTitle => 'Schedule';

  @override
  String get scheduledDate => 'Scheduled date';

  @override
  String get startTimeLabel => 'Start time';

  @override
  String get dueDateLabel => 'Due date';

  @override
  String get dueTimeLabel => 'Due time';

  @override
  String get plannedDurationField => 'Planned duration (minutes)';

  @override
  String get enterPositiveMinutes => 'Enter a positive number of minutes';

  @override
  String get priorityField => 'Priority';

  @override
  String get requireEngineerReview => 'Require engineer review';

  @override
  String get membersLoadFailed => 'Assignable farm members could not load.';

  @override
  String get creatingTask => 'Creating…';

  @override
  String get createTaskButton => 'Create task';

  @override
  String get chooseTargetSnack => 'Choose a target for this task.';

  @override
  String get chooseTargetValidator => 'Choose a target';

  @override
  String get addAnotherTarget => 'Add another target';

  @override
  String get createUnavailableRole => 'Your farm role cannot create or assign tasks.';

  @override
  String get viewOnlyMessage => 'Your account can look at the farm but not change it.';

  @override
  String get createUnavailableWorkspace => 'The farm task workspace is not ready.';

  @override
  String get msgTaskCreated => 'Task created and assigned.';

  @override
  String get msgTaskCreatedOffline => 'Task saved offline. It will be created on the farm when you\'re back online.';

  @override
  String get errTaskCreate => 'The task could not be created.';

  @override
  String get taskPendingSyncBadge => 'Pending sync';

  @override
  String get taskPendingSyncOpen => 'This task opens once it syncs to the farm.';

  @override
  String get reviewTaskEyebrow => 'Review task';

  @override
  String get reviewQueueEyebrow => 'Engineer review';

  @override
  String get reviewQueueTitle => 'Review queue';

  @override
  String reviewQueuePending(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks awaiting a decision.',
      one: '1 task awaiting a decision.',
    );
    return '$_temp0';
  }

  @override
  String get reviewQueueLoadingTitle => 'Loading review queue';

  @override
  String get reviewQueueLoadingMessage => 'Checking tasks flagged for engineer review…';

  @override
  String get reviewQueueFailedTitle => 'Queue could not be loaded';

  @override
  String get reviewQueueEmptyTitle => 'No tasks are waiting';

  @override
  String get reviewQueueEmptyMessage => 'Completed work sent for review will appear here.';

  @override
  String get reviewQueueUnavailableTitle => 'Review workspace is unavailable';

  @override
  String get reviewQueueUnavailableMessage => 'Reopen the app to restore your farm review queue.';

  @override
  String get reviewDeniedTitle => 'Reviews are restricted';

  @override
  String get reviewDeniedMessage => 'Only the owner or agricultural engineer can review completed work.';

  @override
  String get backToReviewQueue => 'Back to review queue';

  @override
  String get reviewLinkedIssue => 'Linked to a reported tree issue.';

  @override
  String get reviewCompleted => 'Completed';

  @override
  String get decisionTitle => 'Decision';

  @override
  String get decisionNotAwaiting => 'This task is not awaiting a review decision.';

  @override
  String get decisionPrompt => 'Record the engineer review outcome for this work.';

  @override
  String get reviewNotesLabel => 'Review notes';

  @override
  String get reviewNotesHint => 'Explain the decision for the assignee.';

  @override
  String get optionalReviewPhoto => 'Optional review photo';

  @override
  String reviewHistory(int count) {
    return 'Review history ($count)';
  }

  @override
  String get noReviews => 'No review decisions have been recorded yet.';

  @override
  String get reviewWorkspaceUnavailable => 'Review workspace is unavailable.';

  @override
  String get unableToLoadReview => 'Unable to load this review.';

  @override
  String confirmDecision(String action) {
    return 'Confirm $action';
  }

  @override
  String get reviewStagePickingPhoto => 'Preparing photo…';

  @override
  String get reviewStageUploadingPhoto => 'Uploading private photo…';

  @override
  String get reviewStageSubmitting => 'Recording decision…';

  @override
  String msgReviewRecorded(String decision) {
    return 'Review recorded: $decision.';
  }

  @override
  String get msgReviewRecordedOffline => 'Review saved offline. It will be recorded on the farm when you\'re back online.';

  @override
  String get errReviewPhotoUnconfirmed => 'The review photo is uploaded, but the decision was not confirmed. Retry without uploading again.';

  @override
  String get errReviewRecord => 'The review decision could not be recorded.';

  @override
  String get errReviewPhotoPrepare => 'Unable to prepare that review photo.';

  @override
  String get reportIssueTitle => 'Report tree issue';

  @override
  String issueSectionRow(String section, String row, String tree) {
    return 'Section $section · Row $row / Tree $tree';
  }

  @override
  String get issueTypeLabel => 'Issue type';

  @override
  String get issueSeverityLabel => 'Severity';

  @override
  String get issueObservationLabel => 'Observation (optional)';

  @override
  String issueKibPrepared(int kib) {
    return '$kib KiB prepared';
  }

  @override
  String get issueRemovePhoto => 'Remove photo';

  @override
  String get reportIssueButton => 'Report issue';

  @override
  String get issueReportedButton => 'Issue reported';

  @override
  String get issueRetryPhoto => 'Retry photo';

  @override
  String get issueUnavailable => 'This tree is not available for issue reporting.';

  @override
  String get issueStagePreparingPhoto => 'Preparing photo…';

  @override
  String get issueStageReporting => 'Creating issue and review task…';

  @override
  String get issueStageUploadingPhoto => 'Uploading private evidence…';

  @override
  String get issueStageRegisteringPhoto => 'Registering evidence…';

  @override
  String get issueErrPhotoPrepare => 'Unable to prepare that photo.';

  @override
  String get issueMsgReported => 'Issue reported and engineer review task created.';

  @override
  String get issueMsgConfirmedExisting => 'The existing active issue was confirmed. Its severity was not changed.';

  @override
  String get issueMsgReportedOffline => 'Issue saved offline. It will be reported to the farm when you\'re back online.';

  @override
  String get issueErrReport => 'The issue could not be reported. Check your connection.';

  @override
  String get issueMsgReportedWithPhoto => 'Issue, review task, and photo evidence saved.';

  @override
  String get issueMsgConfirmedExistingWithPhoto => 'The existing active issue was confirmed with photo evidence. Its severity was not changed.';

  @override
  String get issueErrPartialPrefix => 'The issue and review task were saved, but photo registration was not confirmed. ';

  @override
  String get issueMsgRetryPhoto => 'You can safely retry the photo.';

  @override
  String get selectedTree => 'Selected tree';

  @override
  String get scheduleEndsOnRequired => 'Ends on (required)';

  @override
  String get scheduleEndRequiredMessage => 'Choose an end date — schedules need one';

  @override
  String scheduleRepetitions(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Runs $count times',
      one: 'Runs once',
      zero: 'No runs in the selected dates',
    );
    return '$_temp0';
  }

  @override
  String scheduleTotalRequired(String quantity, String unit) {
    return 'Total for the whole schedule: $quantity $unit';
  }

  @override
  String scheduleAvailableStock(String quantity, String unit) {
    return 'Available now: $quantity $unit';
  }

  @override
  String scheduleRemainingAfter(String quantity, String unit) {
    return 'Left after the schedule: $quantity $unit';
  }

  @override
  String scheduleShortage(String quantity, String unit) {
    return 'Shortage: $quantity $unit';
  }

  @override
  String get scheduleGroupingTitle => 'Task creation';

  @override
  String get scheduleGroupingSeparate => 'Separate tasks';

  @override
  String get scheduleGroupingSeparateHint => 'One task per target on every run date.';

  @override
  String get scheduleGroupingCombined => 'One combined task';

  @override
  String get scheduleGroupingCombinedHint => 'A single task carrying all selected targets on every run date.';

  @override
  String get scheduleReviewTitle => 'Review before creating';

  @override
  String scheduleReviewTargets(int count, String labels) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count targets',
      one: '1 target',
    );
    return '$_temp0: $labels';
  }

  @override
  String scheduleTasksTotal(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks will be created in total',
      one: '1 task will be created in total',
    );
    return '$_temp0';
  }

  @override
  String get scheduleExecutionDates => 'Run dates';

  @override
  String scheduleMoreDates(int count) {
    return '+$count more';
  }

  @override
  String get scheduleReviewNoProduct => 'No product';

  @override
  String get commonNotSet => 'Not set';

  @override
  String get photoLoadFailed => 'This photo could not be loaded. Check your connection and try again.';

  @override
  String get mapFullScreen => 'Full screen';

  @override
  String get mapChooseSection => 'Choose a section';

  @override
  String get mapShowWholeFarm => 'Show the whole farm';

  @override
  String get mapColorBy => 'Colour trees by';

  @override
  String get mapColorByZone => 'Irrigation zone';

  @override
  String get mapColorByValve => 'Mainline valve';

  @override
  String get mapColorBySection => 'Section';

  @override
  String get mapColorByHealth => 'Tree health';

  @override
  String get mapColorByGrade => 'Grade';

  @override
  String get treeGrade => 'Grade';

  @override
  String get treeGradeVeryWeak => 'Very weak';

  @override
  String get treeGradeWeak => 'Weak';

  @override
  String get treeGradeAverage => 'Average';

  @override
  String get treeGradeGood => 'Good';

  @override
  String get treeGradeExcellent => 'Excellent';

  @override
  String get treeGradeNone => 'Not graded';

  @override
  String treeGradeSetOn(String date) {
    return 'Graded $date';
  }

  @override
  String get treeGradeChoose => 'Choose the grade';

  @override
  String get treeGradeSaved => 'Grade saved. It syncs when there is internet.';

  @override
  String get treeGradeOptional => 'Grade (optional)';

  @override
  String treeGradeNow(String grade) {
    return 'Now: $grade';
  }

  @override
  String get treeOffshoots => 'Offshoots';

  @override
  String get treeOffshootsOwnerOnly => 'Only you can see this.';

  @override
  String get treeOffshootsNone => 'Not counted yet';

  @override
  String treeOffshootsLast(int count, String date) {
    return '$count on $date';
  }

  @override
  String get treeOffshootsSave => 'Save count';

  @override
  String get treeOffshootsSaved => 'Offshoots saved. They sync when there is internet.';

  @override
  String get treeOffshootsLoadFailed => 'The last count needs the internet.';

  @override
  String get treeOffshootsDecrease => 'One fewer';

  @override
  String get treeOffshootsIncrease => 'One more';

  @override
  String get treeOffshootsClear => 'Not counted';

  @override
  String get treeOffshootsNewOptional => 'New offshoots (optional, only you see this)';

  @override
  String get inspectionCheckTree => 'Check tree';

  @override
  String get inspectionEditCheck => 'Edit check';

  @override
  String get inspectionIssuesHeading => 'Issues';

  @override
  String inspectionOffshootsPicked(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count new offshoots',
      one: '1 new offshoot',
      zero: 'No new offshoots',
    );
    return '$_temp0';
  }

  @override
  String inspectionOffshootsNow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count offshoots',
      one: '1 offshoot',
      zero: 'No offshoots',
    );
    return '$_temp0';
  }

  @override
  String get inspectionTreeNow => 'The tree now';

  @override
  String get inspectionTreeNowUnknown => 'The tree\'s details show once the farm has loaded with internet.';

  @override
  String get inspectionTreeNowNoIssues => 'No open issues';

  @override
  String get inspectionTreeNowLastInspected => 'Last inspected';

  @override
  String get treeEdit => 'Edit';

  @override
  String treeEditTitle(String code) {
    return 'Edit $code';
  }

  @override
  String get treeEditSaved => 'Saved. It syncs when there is internet.';

  @override
  String treeEditFailed(String error) {
    return 'Not saved: $error';
  }

  @override
  String get treeEditHealthNote => 'Health also changes on its own when the tree\'s issues change.';

  @override
  String treeEditHealthIssuesWarning(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'This tree has $count open health issues. When they change, health follows the issues again.',
      one: 'This tree has 1 open health issue. When it changes, health follows the issues again.',
    );
    return '$_temp0';
  }

  @override
  String treeEditOffshootsLast(String last) {
    return 'Last count: $last';
  }

  @override
  String get failedOpsKindTreeHealth => 'Tree health';

  @override
  String get mapLegendNotChecked => 'Not checked in 14 days';

  @override
  String get mapExitFullScreen => 'Exit full screen';

  @override
  String mapCreateTaskForSection(String code) {
    return 'Create task for Section $code';
  }

  @override
  String get attachTask => 'Attach a task';

  @override
  String get reportAnIssue => 'Report an issue';

  @override
  String get treePhotos => 'Photos';

  @override
  String treePhotosButton(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Photos ($count)',
      one: 'Photos (1)',
      zero: 'No photos',
    );
    return '$_temp0';
  }

  @override
  String treePhotosTitle(String tree) {
    return 'Photos of $tree';
  }

  @override
  String treePhotosCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count photos, newest first',
      one: '1 photo, newest first',
    );
    return '$_temp0';
  }

  @override
  String get treePhotosNone => 'No photos of this tree yet.';

  @override
  String get treePhotosLoadFailed => 'Photos need the internet. Try again when you\'re connected.';

  @override
  String get treePhotoUndated => 'No date';

  @override
  String get treePhotoSourceInspection => 'Inspection';

  @override
  String get treePhotoSourceIssue => 'Issue report';

  @override
  String get treePhotoSourceTask => 'Task';

  @override
  String treePhotoCounter(int index, int total) {
    return '$index of $total';
  }

  @override
  String get treeUnavailableActions => 'This geometry point is not available in live farm data, so operational actions are disabled.';

  @override
  String get treeDetailSection => 'Section';

  @override
  String get treeDetailRowTree => 'Row / tree';

  @override
  String get healthHealthy => 'Healthy';

  @override
  String get healthNeedsMonitoring => 'Needs monitoring';

  @override
  String get healthNeedsEngineerReview => 'Needs engineer review';

  @override
  String get healthInactive => 'Inactive';

  @override
  String get healthDiseased => 'Diseased';

  @override
  String get healthDamaged => 'Damaged';

  @override
  String get healthStunted => 'Stunted';

  @override
  String get healthYellowing => 'Yellowing';

  @override
  String get healthWeevilInfested => 'Weevil infested';

  @override
  String get treeDetailHealth => 'Health';

  @override
  String get treeDetailZone => 'Zone';

  @override
  String get treeZoneUnassigned => 'Unassigned';

  @override
  String get treeUnavailableTitle => 'Tree unavailable';

  @override
  String get treeUnavailableMessage => 'This tree is inactive or no longer visible to your farm.';

  @override
  String get goBack => 'Go back';

  @override
  String get scanQrInactive => 'This QR code is not active or visible to your farm.';

  @override
  String get scanOffline => 'Unable to scan while offline. Try again when connected.';

  @override
  String get scanLookingUp => 'Looking up tree…';

  @override
  String get scanLinkTryScanner => 'Scan the label in the app';

  @override
  String get scanPointCamera => 'Point the camera at a tree QR label.';

  @override
  String get scanCameraOff => 'Camera access is off. Enable it in Settings to scan tree labels.';

  @override
  String get scanCameraUnavailable => 'The camera is unavailable. You can try again after checking permissions.';

  @override
  String get mapEyebrow => 'Coordinate-accurate 2D map';

  @override
  String get mapZoomIn => 'Zoom in';

  @override
  String get mapZoomOut => 'Zoom out';

  @override
  String get mapReset => 'Reset map';

  @override
  String get mapLayers => 'Map layers';

  @override
  String get mapLayerTrees => 'Trees';

  @override
  String get mapLayerPlantingPits => 'Planting pits';

  @override
  String get mapLayerIrrigation => 'Irrigation network';

  @override
  String get mapLayerUtilities => 'Buildings & utilities';

  @override
  String get mapLayerValves => 'Zone valves';

  @override
  String get mapLayerFlushValves => 'Flush valves';

  @override
  String get mapLayerWaterSupply => 'Water supply';

  @override
  String mapSectionName(String id) {
    return 'Section $id';
  }

  @override
  String mapValveNameZone(String section, String submain, String number) {
    return 'Section $section — Submain $submain — Zone Control Valve $number';
  }

  @override
  String mapValveNameIsolation(String number) {
    return 'Mainline Isolation Valve $number';
  }

  @override
  String get mapIsolationSheetTitle => 'Mainline valve';

  @override
  String mapValveTreeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trees are fed through this valve',
      one: '1 tree is fed through this valve',
      zero: 'No planted trees depend on this valve',
    );
    return '$_temp0';
  }

  @override
  String mapValveDownstream(String list) {
    return 'Feeds submains: $list';
  }

  @override
  String get mapValveHighlightHint => 'The downstream line and its zones are highlighted on the map. Tap empty map space to clear.';

  @override
  String get mapZoneSheetTitle => 'Irrigation zone';

  @override
  String mapZoneTreeCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trees irrigated by this valve',
      one: '1 tree irrigated by this valve',
      zero: 'No trees mapped to this zone',
    );
    return '$_temp0';
  }

  @override
  String mapZoneTreesPlanned(int count) {
    return 'Planned capacity: $count trees';
  }

  @override
  String get mapZoneHighlightHint => 'The zone\'s lines and trees are highlighted on the map. Tap empty map space to clear.';

  @override
  String get mapAllSections => 'All 12 sections';

  @override
  String get mapSectionEmpty => 'Empty';

  @override
  String get mapSectionUnplanted => 'Unplanted';

  @override
  String mapSectionPitCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count pits',
      one: '1 pit',
    );
    return '$_temp0';
  }

  @override
  String get plantingPitEyebrow => 'Planting pit';

  @override
  String plantingPitSection(String section) {
    return 'Section $section';
  }

  @override
  String plantingPitPosition(String row, String pit) {
    return 'Row $row · Pit $pit';
  }

  @override
  String plantingPitCoordinates(String latitude, String longitude) {
    return '$latitude, $longitude';
  }

  @override
  String plantingPitPlannedFor(String date) {
    return 'Planned for $date';
  }

  @override
  String get plantingPitStatusPlanned => 'Planned';

  @override
  String get plantingPitStatusMarked => 'Marked';

  @override
  String get plantingPitStatusDug => 'Dug';

  @override
  String get plantingPitStatusPrepared => 'Prepared';

  @override
  String get plantingPitStatusCompleted => 'Completed';

  @override
  String get plantingPitStatusCancelled => 'Cancelled';

  @override
  String plantingPitAdvanceTo(String status) {
    return 'Move to $status';
  }

  @override
  String get plantingPitCancel => 'Cancel pit';

  @override
  String get plantingPitUpdating => 'Updating…';

  @override
  String get plantingPitUpdated => 'Planting pit updated.';

  @override
  String get plantingPitUpdateFailed => 'The planting pit could not be updated.';

  @override
  String plantingPitAddForSection(String section) {
    return 'Add pit to Section $section';
  }

  @override
  String get plantingPitCreateTitle => 'Add planting pit';

  @override
  String get plantingPitCodeField => 'Pit code';

  @override
  String get plantingPitRowField => 'Row number';

  @override
  String get plantingPitNumberField => 'Pit number';

  @override
  String get plantingPitLatitudeField => 'Latitude';

  @override
  String get plantingPitLongitudeField => 'Longitude';

  @override
  String get plantingPitPlannedDateField => 'Planned date (optional)';

  @override
  String get plantingPitNotesField => 'Notes (optional)';

  @override
  String get plantingPitSave => 'Add pit';

  @override
  String get plantingPitSaving => 'Adding…';

  @override
  String get plantingPitCreated => 'Planting pit added.';

  @override
  String get plantingPitCreateFailed => 'The planting pit could not be added.';

  @override
  String get plantingPitRequiredField => 'This field is required';

  @override
  String get plantingPitInvalidCoordinate => 'Enter a valid coordinate';

  @override
  String get plantingPitGridPairRequired => 'Enter both row and pit numbers, or leave both empty';

  @override
  String get mapSelectAnyTree => 'Select any tree';

  @override
  String mapTreePointsAvailable(int count) {
    return '$count tree points are available.';
  }

  @override
  String mapGeometryFailed(String error) {
    return 'The bundled farm geometry could not be loaded.\n$error';
  }

  @override
  String get mapDiscrepancySemantics => 'Farm data discrepancy warning';

  @override
  String mapDiscrepancy(int count, String summary) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Farm data check · $count differences',
      one: 'Farm data check · 1 difference',
    );
    return '$_temp0\n$summary';
  }

  @override
  String get inventoryTitle => 'Inventory';

  @override
  String get inventoryEyebrow => 'Farm supplies';

  @override
  String get inventorySearchHint => 'Search items';

  @override
  String get inventoryAllCategories => 'All';

  @override
  String get inventoryEmptyTitle => 'No inventory items';

  @override
  String get inventoryEmptyManager => 'Add your first item with the button below.';

  @override
  String get inventoryEmptyWorker => 'No items have been added yet.';

  @override
  String get inventoryLowStock => 'Low stock';

  @override
  String inventoryLowStockCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count items below minimum stock',
      one: '1 item below minimum stock',
    );
    return '$_temp0';
  }

  @override
  String get inventoryQuantityLabel => 'In stock';

  @override
  String get inventoryMinimumLabel => 'Minimum';

  @override
  String get inventoryAddItem => 'Add item';

  @override
  String get inventoryEditItem => 'Edit item';

  @override
  String get inventoryItemName => 'Item name';

  @override
  String get inventoryItemNameRequired => 'Enter an item name';

  @override
  String get inventoryCategoryField => 'Category';

  @override
  String get inventoryUnitField => 'Unit';

  @override
  String get inventoryDescriptionField => 'Description';

  @override
  String get inventoryMinimumStockField => 'Minimum stock (alert threshold)';

  @override
  String get inventoryInitialQuantityField => 'Initial quantity';

  @override
  String get inventoryInvalidNumber => 'Enter a valid number';

  @override
  String get inventoryAttributesTitle => 'Specifications';

  @override
  String get inventoryAttributeName => 'Name';

  @override
  String get inventoryAttributeValue => 'Value';

  @override
  String get inventoryAddAttribute => 'Add specification';

  @override
  String get inventorySaveItem => 'Save item';

  @override
  String get inventorySaving => 'Saving…';

  @override
  String get inventoryAddStock => 'Add stock';

  @override
  String get inventoryAdjust => 'Adjust';

  @override
  String get inventoryAdjustRemove => 'Remove';

  @override
  String get inventoryAdjustAdd => 'Add';

  @override
  String inventoryAdjustResult(String quantity, String unit) {
    return 'Stock becomes $quantity $unit';
  }

  @override
  String get inventoryQuantityField => 'Quantity';

  @override
  String get inventoryNoteField => 'Note';

  @override
  String get inventoryRecord => 'Record';

  @override
  String get inventoryHistoryTitle => 'Transaction history';

  @override
  String get inventoryHistoryEmpty => 'No transactions yet.';

  @override
  String get inventoryDeactivate => 'Deactivate item';

  @override
  String get inventoryDeactivateConfirmTitle => 'Deactivate this item?';

  @override
  String get inventoryDeactivateConfirmMessage => 'The item is hidden from the inventory but its history is kept.';

  @override
  String get inventoryOffline => 'Inventory changes need a connection. Showing saved data.';

  @override
  String get inventoryMsgItemCreated => 'Item added to the inventory.';

  @override
  String get inventoryMsgItemUpdated => 'Item updated.';

  @override
  String get inventoryMsgStockRecorded => 'Stock movement recorded.';

  @override
  String get inventoryErrGeneric => 'The inventory action could not be saved.';

  @override
  String get inventoryLoadFailed => 'The inventory could not be loaded.';

  @override
  String get unitGram => 'Grams';

  @override
  String get unitKilogram => 'Kilograms';

  @override
  String get unitLiter => 'Liters';

  @override
  String get unitMilliliter => 'Milliliters';

  @override
  String get unitPiece => 'Pieces';

  @override
  String get unitMeter => 'Meters';

  @override
  String get txnAddition => 'Stock added';

  @override
  String get txnConsumption => 'Consumed by task';

  @override
  String get txnAdjustment => 'Adjustment';

  @override
  String get txnReversal => 'Consumption reversed';

  @override
  String get categoryPipe => 'Pipes';

  @override
  String get categoryPipeJoint => 'Pipe joints';

  @override
  String get categoryFertilizer => 'Fertilizers';

  @override
  String get categoryDripper => 'Drippers';

  @override
  String get categoryInsecticide => 'Insecticides';

  @override
  String get categoryHerbicide => 'Herbicides';

  @override
  String get categoryFungicide => 'Fungicides';

  @override
  String get categoryTool => 'Farm tools';

  @override
  String get categoryOther => 'Other';

  @override
  String get schedulesTitle => 'Schedules';

  @override
  String get schedulesEyebrow => 'Recurring operations';

  @override
  String get scheduleNew => 'New schedule';

  @override
  String get schedulesEmptyTitle => 'No schedules yet';

  @override
  String get schedulesEmptyMessage => 'Create a recurring irrigation, fertilization, or spraying plan.';

  @override
  String get schedulesLoadFailed => 'Schedules could not be loaded.';

  @override
  String get planStatusDraft => 'Draft';

  @override
  String get planStatusActive => 'Active';

  @override
  String get planStatusPaused => 'Paused';

  @override
  String get planStatusCompleted => 'Completed';

  @override
  String get planStatusArchived => 'Archived';

  @override
  String get scheduleOnce => 'Once';

  @override
  String get scheduleDaily => 'Daily';

  @override
  String get scheduleWeekly => 'Weekly';

  @override
  String get basisPerFeddan => 'Per feddan';

  @override
  String get basisPerTree => 'Per tree';

  @override
  String get basisAbsolute => 'Fixed amount';

  @override
  String get methodFertigation => 'Fertigation';

  @override
  String get methodSoilApplication => 'Soil application';

  @override
  String get methodFoliarSpray => 'Foliar spray';

  @override
  String get methodManualApplication => 'Manual application';

  @override
  String get scheduleTypeField => 'Operation';

  @override
  String get scheduleTitleField => 'Schedule title';

  @override
  String get scheduleTitleRequired => 'Enter a schedule title';

  @override
  String get scheduleRecurrenceField => 'Repeats';

  @override
  String get scheduleWeekdaysField => 'On days';

  @override
  String get scheduleWeekdaysRequired => 'Pick at least one weekday';

  @override
  String get scheduleStartsOn => 'Starts on';

  @override
  String get scheduleEndsOn => 'Ends on';

  @override
  String get scheduleTimeField => 'Execution time';

  @override
  String get scheduleDurationField => 'Duration (minutes)';

  @override
  String get scheduleTargetsTitle => 'Targets';

  @override
  String get scheduleTargetFarm => 'Whole farm';

  @override
  String get scheduleTargetSections => 'Sections';

  @override
  String get scheduleTargetZones => 'Irrigation zones';

  @override
  String get scheduleProductTitle => 'Product & dose';

  @override
  String get scheduleProductField => 'Product from inventory';

  @override
  String get scheduleRateField => 'Application rate';

  @override
  String get scheduleBasisField => 'Rate basis';

  @override
  String get scheduleMethodField => 'Application method';

  @override
  String schedulePerOccurrence(String quantity, String unit) {
    return 'Needed per run: $quantity $unit';
  }

  @override
  String scheduleCoverage(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Current stock covers $count applications',
      one: 'Current stock covers 1 application',
      zero: 'Current stock covers no applications',
    );
    return '$_temp0';
  }

  @override
  String get scheduleInsufficient => 'Not enough stock — tasks will not be generated until you restock.';

  @override
  String get scheduleAssigneesTitle => 'Assigned workers';

  @override
  String get scheduleCreate => 'Create schedule';

  @override
  String get scheduleSaving => 'Saving…';

  @override
  String get scheduleMsgCreated => 'Schedule created.';

  @override
  String get scheduleMsgUpdated => 'Schedule updated.';

  @override
  String get scheduleErrGeneric => 'The schedule could not be saved.';

  @override
  String get scheduleNextOccurrences => 'Next dates';

  @override
  String get scheduleGenerateNow => 'Create today\'s tasks for all schedules';

  @override
  String scheduleGenerated(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks generated',
      one: '1 task generated',
      zero: 'No new tasks to generate',
    );
    return '$_temp0';
  }

  @override
  String get schedulePause => 'Pause';

  @override
  String get scheduleActivate => 'Activate';

  @override
  String get scheduleArchive => 'Archive';

  @override
  String scheduleTargetCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count targets',
      one: '1 target',
    );
    return '$_temp0';
  }

  @override
  String get taskProductTitle => 'Product to apply';

  @override
  String taskProductQuantity(String quantity, String unit) {
    return '$quantity $unit';
  }

  @override
  String get issuesEyebrow => 'FIELD HEALTH';

  @override
  String get issuesTitle => 'Active tree issues';

  @override
  String get issuesUnavailable => 'The issue workspace is unavailable.';

  @override
  String get issuesFilters => 'Filter issues';

  @override
  String get issuesAllTypes => 'All issue types';

  @override
  String get issuesAllSeverities => 'All severities';

  @override
  String get issuesOnlyUnclaimed => 'Only issues available to claim';

  @override
  String issuesTreeLocation(String section, String tree) {
    return 'Section $section · $tree';
  }

  @override
  String get issuesOpenTree => 'Open tree';

  @override
  String get issuesClaim => 'Claim issue';

  @override
  String get issuesClaimOnlineOnly => 'Connect to the internet to claim this issue';

  @override
  String get issuesClaimed => 'Claimed';

  @override
  String get issuesClaimedByYou => 'Assigned to you';

  @override
  String get issuesDetailsAvailable => 'Full details available';

  @override
  String get issuesSummaryOnly => 'Safe summary';

  @override
  String get issuesLoadFailed => 'The active issues could not be loaded.';

  @override
  String get issuesEmpty => 'No active issues match these filters.';

  @override
  String get issueDetailTitle => 'Issue details';

  @override
  String get issueDetailHistory => 'Issue history';

  @override
  String get issueDetailDescription => 'Field observation';

  @override
  String get issueDetailNoDescription => 'No observation notes were recorded.';

  @override
  String get issueDetailViewHistory => 'View details and history';

  @override
  String get issueDetailChangeSeverity => 'Change severity';

  @override
  String get issueDetailDismiss => 'Dismiss issue';

  @override
  String get issueDetailDismissPrompt => 'Why should this issue be dismissed?';

  @override
  String get issueDetailDismissRequired => 'A dismissal reason is required.';

  @override
  String get issueDetailActionSaved => 'The issue action was saved or queued for sync.';

  @override
  String get issueDetailOpenTask => 'Open related task';

  @override
  String get issueDetailNoHistory => 'No issue events are available.';

  @override
  String get issueDetailLoadFailed => 'The authorized issue details could not be loaded.';

  @override
  String get issueDetailObservations => 'Inspection observations';

  @override
  String get issueDetailNoObservations => 'No inspection observations are linked to this issue.';

  @override
  String get issueDetailLinkedTasks => 'Linked tasks';

  @override
  String get issueDetailNoLinkedTasks => 'No tasks are linked to this issue.';

  @override
  String get issueDetailTaskRestricted => 'Task details are restricted to its assignees and farm managers.';

  @override
  String issueDetailEvidence(int count) {
    return 'Issue evidence ($count)';
  }

  @override
  String get issueObservationDetected => 'Detected during inspection';

  @override
  String get issueObservationConfirmed => 'Confirmed during inspection';

  @override
  String get issueObservationNotObserved => 'Not observed during inspection';

  @override
  String get issueObservationSeverityChanged => 'Severity explicitly changed';

  @override
  String get issueStatusOpen => 'Open';

  @override
  String get issueStatusInReview => 'In review';

  @override
  String get issueStatusResolved => 'Resolved';

  @override
  String get issueStatusDismissed => 'Dismissed';

  @override
  String get issueEventDetected => 'Issue detected';

  @override
  String get issueEventConfirmed => 'Issue confirmed';

  @override
  String get issueEventNotObserved => 'Not observed during inspection';

  @override
  String get issueEventSeverityChanged => 'Severity changed';

  @override
  String get issueEventTypeChanged => 'Issue type changed';

  @override
  String get issueEventResolutionSubmitted => 'Resolution submitted for review';

  @override
  String get issueEventResolved => 'Issue resolved';

  @override
  String get issueEventUnableToFix => 'Unable to fix recorded';

  @override
  String get issueEventDismissed => 'Issue dismissed';

  @override
  String get issueEventReviewReturned => 'Review returned';

  @override
  String homeActiveIssues(int count) {
    return 'Active issues ($count)';
  }

  @override
  String get failedOpsKindIssueWorkflow => 'Tree issue action';

  @override
  String get failedOpsKindInspection => 'Tree inspection action';

  @override
  String get failedOpsKindTreeGrade => 'Tree grade';

  @override
  String get failedOpsKindTreeOffshoots => 'Offshoot count';

  @override
  String get inspectionCreateUnavailable => 'Only farm managers can create inspections.';

  @override
  String get inspectionCreateTitle => 'Create tree inspection';

  @override
  String inspectionCreateForSection(String section) {
    return 'Inspect section $section';
  }

  @override
  String get inspectionStandardTaskHint => 'This creates a standard task. For a guided tree-by-tree route, use guided inspection setup.';

  @override
  String get inspectionGuidedCreateAction => 'Create guided inspection';

  @override
  String get inspectionGuidedSessionMissing => 'This is a standard task and has no guided inspection route.';

  @override
  String get inspectionBackToTask => 'Back to task';

  @override
  String get inspectionTitleLabel => 'Inspection title';

  @override
  String get inspectionSectionLabel => 'Section';

  @override
  String get inspectionInspectorLabel => 'Assigned inspector';

  @override
  String get inspectionChooseSchedule => 'Choose scheduled date';

  @override
  String get inspectionScheduleRequired => 'A scheduled date is required.';

  @override
  String inspectionDefaultTitle(String section) {
    return 'Tree inspection · $section';
  }

  @override
  String get inspectionRequiresReview => 'Require engineer review';

  @override
  String get inspectionRequiresPhoto => 'Require a photo for every selected issue';

  @override
  String get inspectionPhotoRequirementHint => 'Photos stay optional when this is off.';

  @override
  String get inspectionBuildRoute => 'Build and preview walking route';

  @override
  String get inspectionSectionHasNoTrees => 'This section has no active trees to inspect.';

  @override
  String get inspectionCreateAction => 'Create inspection';

  @override
  String get inspectionTitleRequired => 'Enter an inspection title.';

  @override
  String get inspectionQueuedOffline => 'Inspection saved offline and queued for sync.';

  @override
  String get inspectionRoutePreview => 'Walking route preview';

  @override
  String inspectionRouteCounts(int trees, int stations) {
    return '$trees trees · $stations stations';
  }

  @override
  String inspectionStartsAt(String tree) {
    return 'Starts at $tree';
  }

  @override
  String inspectionRoutePreviewSemantics(String tree, int trees, int stations) {
    return 'Walking route starts at $tree and covers $trees trees across $stations stations. Green lines are tree rows and orange arrows are walking corridors.';
  }

  @override
  String get inspectionRouteRowsLegend => 'Tree rows';

  @override
  String get inspectionRoutePathLegend => 'Walking direction';

  @override
  String get inspectionPhysicalSidesHint => 'Left and right are physical sides while walking and do not change in Arabic.';

  @override
  String get inspectionOpenRunner => 'Open inspection';

  @override
  String get inspectionRunnerEyebrow => 'SECTION WALK';

  @override
  String get inspectionRunnerTitle => 'Tree inspection';

  @override
  String inspectionProgress(int done, int total) {
    return '$done of $total trees inspected';
  }

  @override
  String get inspectionStart => 'Start inspection';

  @override
  String get inspectionResume => 'Resume inspection';

  @override
  String get inspectionPause => 'Pause';

  @override
  String get inspectionAssignedToAnotherInspector => 'Assigned to another inspector';

  @override
  String get inspectionTakeoverHint => 'Taking over is online-only, replaces the assigned inspector, and is recorded in task history.';

  @override
  String get inspectionTakeover => 'Take over inspection';

  @override
  String get inspectionPreviousStation => 'Previous station';

  @override
  String get inspectionSubmit => 'Submit inspection';

  @override
  String get inspectionSubmitted => 'This inspection was submitted.';

  @override
  String get inspectionFinalReviewTitle => 'Review before submission';

  @override
  String inspectionFinalReviewMessage(int trees, int stations) {
    return 'All $trees trees across $stations stations are saved. Review the previous station or submit the inspection.';
  }

  @override
  String inspectionStation(int current, int total) {
    return 'Station $current of $total';
  }

  @override
  String get inspectionPhysicalLeft => 'Physical left';

  @override
  String get inspectionPhysicalRight => 'Physical right';

  @override
  String get inspectionSingleSide => 'Single side';

  @override
  String inspectionTreePosition(String row, String tree) {
    return 'Source row $row · tree $tree';
  }

  @override
  String inspectionCoordinates(String latitude, String longitude) {
    return '$latitude, $longitude';
  }

  @override
  String inspectionExistingIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count existing issues',
      one: '1 existing issue',
    );
    return '$_temp0';
  }

  @override
  String inspectionTreeCardSemantics(String tree, String side, int issues) {
    String _temp0 = intl.Intl.pluralLogic(
      issues,
      locale: localeName,
      other: '$issues existing issues',
      one: '1 existing issue',
      zero: 'no existing issues',
    );
    return 'Tree $tree, $side, $_temp0';
  }

  @override
  String get inspectionSelectSeverity => 'Select severity';

  @override
  String get inspectionNoNewIssue => 'No new issue found. Existing deselected issues remain active.';

  @override
  String get inspectionSaveNext => 'Save station and continue';

  @override
  String get inspectionPhotoRequiredError => 'This inspection requires a photo for every selected issue.';

  @override
  String get inspectionAddIssuePhoto => 'Add issue photo (optional)';

  @override
  String get inspectionAddRequiredIssuePhoto => 'Add required issue photo';

  @override
  String get inspectionIssuePhotoReady => 'Issue photo prepared';

  @override
  String get inspectionLoadFailed => 'The inspection could not be loaded.';

  @override
  String get storageDamagedError => 'This phone\'s saved app data is damaged. Close the app completely and open it again: it will repair the data and keep your unsent work.';

  @override
  String get issueWorkTitle => 'Issues in this task';

  @override
  String get issueWorkIndividualHint => 'Review and record an outcome for each issue separately.';

  @override
  String get issueWorkPhotoRequired => 'A resolution photo is required before Resolve.';

  @override
  String get issueWorkAddPhoto => 'Add outcome photo (optional)';

  @override
  String get issueWorkPhotoReady => 'Outcome photo prepared';

  @override
  String get issueWorkResolve => 'Resolve';

  @override
  String get issueWorkUnable => 'Unable to fix';

  @override
  String get issueWorkUnableReason => 'Why could this not be fixed?';

  @override
  String get issueWorkNotes => 'Notes';

  @override
  String get issueWorkPending => 'Pending';

  @override
  String get issueWorkSubmitted => 'Submitted for review';

  @override
  String get issueWorkResolved => 'Resolved';

  @override
  String get issueWorkUnableState => 'Unable to fix';

  @override
  String get issueWorkReturned => 'Returned';

  @override
  String get reviewIssueScopeHint => 'Approval affects only the issues explicitly listed in this task. Other issues on the same trees remain unchanged.';

  @override
  String get unableReasonReplacementPart => 'Replacement part required';

  @override
  String get unableReasonSpecialist => 'Specialist required';

  @override
  String get unableReasonAdditionalWorker => 'Additional worker required';

  @override
  String get unableReasonEquipment => 'Equipment unavailable';

  @override
  String get unableReasonInaccessible => 'Tree inaccessible';

  @override
  String get unableReasonIncorrectIssue => 'Suspected incorrect issue';

  @override
  String mapIssueFilterShow(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Show $count trees',
      one: 'Show 1 tree',
      zero: 'No trees to show',
    );
    return '$_temp0';
  }

  @override
  String get mapIssueFilterNoneIsAll => 'Choose none to include all.';

  @override
  String mapIssueTreeSemantics(String tree, int count, String severity) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count active issues',
      one: '1 active issue',
    );
    return 'Tree $tree, $_temp0, highest severity $severity';
  }

  @override
  String get mapIssueStatusFilter => 'Issue status';

  @override
  String get mapColorByIssues => 'Issues';

  @override
  String get mapColorByOffshoots => 'Offshoots';

  @override
  String get mapLegendNoOffshoots => 'None';

  @override
  String get mapLegendNotCounted => 'Not counted';

  @override
  String get mapLegendNoIssue => 'No open issue';

  @override
  String get mapFilters => 'Filter';

  @override
  String get mapFiltersTitle => 'Filter the map';

  @override
  String get mapFilterWithIssues => 'Has an open issue';

  @override
  String get mapFilterHideOthers => 'Hide trees that don\'t match';

  @override
  String mapFilterTreesMatch(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trees match',
      one: '1 tree matches',
      zero: 'No trees match',
    );
    return '$_temp0';
  }

  @override
  String mapFilterGroupCount(String group, int count) {
    return '$group ($count)';
  }

  @override
  String mapSectionsCount(int count) {
    return '$count sections';
  }

  @override
  String get mapSectionActions => 'Actions';

  @override
  String mapIssueLayerSemantics(int trees, int issues) {
    return 'Issue layer: $trees matching trees with $issues active issues';
  }

  @override
  String treeActiveIssues(int count) {
    return 'Active issues ($count)';
  }

  @override
  String treeActiveIssuesSemantics(int count) {
    return 'This tree has $count active issues';
  }

  @override
  String get treeIssueHistory => 'Past issue occurrences';

  @override
  String get treeIssueHistoryEmpty => 'No past occurrences are available.';

  @override
  String get treeIssueHistoryLoadFailed => 'Could not load history. Retry';

  @override
  String treeIssueReportedDate(String date) {
    return 'Reported $date';
  }

  @override
  String treeIssueOccurrenceDates(String reported, String closed) {
    return 'Reported $reported · Closed $closed';
  }

  @override
  String treeIssueHistorySemantics(int count) {
    return '$count past issue occurrences';
  }

  @override
  String treeIssueOccurrenceSemantics(String type, String severity, String status, String dates) {
    return '$type, $severity, $status, $dates';
  }

  @override
  String issuesActiveTab(int count) {
    return 'Active ($count)';
  }

  @override
  String issuesHistoryTab(int count) {
    return 'History ($count)';
  }

  @override
  String get issuesHistoryEmpty => 'No historical issue occurrences match these filters.';

  @override
  String get issuesStatusFilter => 'Status';

  @override
  String get issuesAllStatuses => 'All statuses';

  @override
  String get issuesSectionFilter => 'Section';

  @override
  String get issuesAllSections => 'All sections';

  @override
  String get issuesAgeFilter => 'Issue age';

  @override
  String get issuesAnyAge => 'Any age';

  @override
  String get issuesAgeSevenDays => '7 days or older';

  @override
  String get issuesAgeThirtyDays => '30 days or older';

  @override
  String get issuesAgeNinetyDays => '90 days or older';

  @override
  String get issuesAssignmentFilter => 'Assignment';

  @override
  String get issuesAllAssignments => 'All assignments';

  @override
  String get issuesAssigned => 'Assigned';

  @override
  String get issuesUnassigned => 'Unassigned';

  @override
  String get issuesSourceFilter => 'Source';

  @override
  String get issuesAllSources => 'All sources';

  @override
  String get issueSourceInspection => 'Inspection';

  @override
  String get issueSourceQuickReport => 'Quick report';

  @override
  String get issuesResetFilters => 'Reset filters';

  @override
  String get issuesAssign => 'Assign';

  @override
  String get issuesAssignTitle => 'Assign issue work';

  @override
  String get issuesAssignTo => 'Assign to';

  @override
  String get issuesRequireEngineerReview => 'Require engineer review before closing';

  @override
  String get issuesAssignmentOnlineOnly => 'Connect to the internet to assign this issue';

  @override
  String get issuesNoAssignableMembers => 'No active operational farm members are available.';

  @override
  String issuesAssignedTo(String name) {
    return 'Assigned to $name';
  }

  @override
  String issuesReportedOn(String date) {
    return 'Reported $date';
  }

  @override
  String issuesClosedOn(String date) {
    return 'Closed $date';
  }

  @override
  String get storageUnavailableWarning => 'Offline storage is unavailable on this device. Work you queue offline will be lost if you close the app.';

  @override
  String get storageTitle => 'Offline storage';

  @override
  String get storagePersistent => 'Kept by the browser';

  @override
  String get storageBestEffort => 'The browser may clear it when space is low. Install the app to keep it.';

  @override
  String storageUsage(String used, String quota) {
    return '$used of $quota used';
  }

  @override
  String get secondTabTitle => 'Al Wahat is open in another tab';

  @override
  String get secondTabBody => 'To keep offline work safe, the app runs in one tab or window at a time.';

  @override
  String get secondTabUseHere => 'Use here';

  @override
  String get scanCameraInsecure => 'The camera needs a secure (https) connection. Open the app from its https address.';

  @override
  String get appUpdateAvailable => 'A new version of the app is available.';

  @override
  String get appUpdateReload => 'Reload';

  @override
  String get installAppTitle => 'Install app';

  @override
  String get installAppSubtitle => 'Opens full screen and keeps your offline work safe.';

  @override
  String get installIosTitle => 'Install on iPhone or iPad';

  @override
  String get installIosStep1 => 'In Safari, tap the Share button.';

  @override
  String get installIosStep2 => 'Choose “Add to Home Screen”.';

  @override
  String get installIosStep3 => 'Tap “Add”, then open Al Wahat from your home screen.';

  @override
  String get installIosDone => 'Got it';

  @override
  String inspectionAislePosition(int aisle, int aisles, int station, int stations) {
    return 'Aisle $aisle of $aisles · station $station of $stations in this aisle';
  }

  @override
  String inspectionRowTree(String row, String tree) {
    return 'Row $row · tree $tree';
  }

  @override
  String get inspectionHealthy => 'Healthy';

  @override
  String inspectionIssueCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues',
      one: '1 issue',
    );
    return '$_temp0';
  }

  @override
  String get inspectionIssuesDone => 'Done';

  @override
  String get inspectionAllHealthyNext => 'All healthy · next';

  @override
  String inspectionNextTrees(String trees) {
    return 'Next: $trees';
  }

  @override
  String inspectionAisleStart(int left, int right) {
    return 'New aisle: turn around and walk the other way, between rows $left and $right.';
  }

  @override
  String inspectionAisleStartSingle(int row) {
    return 'New aisle: turn around and walk the other way, along row $row.';
  }

  @override
  String inspectionAisleEnd(int aisle) {
    return 'Last station in this aisle. Then turn into aisle $aisle.';
  }

  @override
  String get inspectionExistingIssueHint => 'Unticking an existing issue does not close it.';

  @override
  String get inspectionOpenMap => 'Open full map';

  @override
  String get inspectionMapTitle => 'Inspection map';

  @override
  String inspectionMapSemantics(int station, int stations) {
    return 'Section map. Station $station of $stations. Green trees are done, red trees have issues, the orange trees are the current station.';
  }

  @override
  String get inspectionMapLegendDone => 'Done';

  @override
  String get inspectionMapLegendIssue => 'Issue found';

  @override
  String get inspectionMapLegendCurrent => 'Current station';

  @override
  String get inspectionMapNorth => 'North';

  @override
  String get inspectionMapNorthShort => 'N';

  @override
  String get inspectionMapWalkUp => 'Walking direction up';

  @override
  String get inspectionMapNorthUp => 'North up';

  @override
  String get inspectionMapLegendPending => 'Not yet';

  @override
  String get inspectionMapLegendYou => 'You';

  @override
  String get inspectionMapLegendLine => 'Irrigation line';

  @override
  String get inspectionMapLegendValve => 'Valve';

  @override
  String get inspectionMapLegendFlush => 'Flush valve';

  @override
  String get inspectionMapWalkHint => 'Tap a tree to report a problem. A tree you already checked opens its station.';

  @override
  String inspectionTreeAhead(int station) {
    return 'You\'ll reach this tree at station $station. Stations are saved in walking order.';
  }

  @override
  String get inspectionMapTapHint => 'Tap a tree you already inspected to go back to its station.';

  @override
  String inspectionJumpBlocked(int station) {
    return 'Finish station $station first. Stations are saved in walking order.';
  }

  @override
  String inspectionLocationHere(int accuracy) {
    return 'You are at this station (GPS ±$accuracy m).';
  }

  @override
  String inspectionLocationAway(int meters, int accuracy) {
    return 'This station is about $meters m from you (GPS ±$accuracy m).';
  }

  @override
  String inspectionLocationAhead(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You seem to be $count stations past this one.',
      one: 'You seem to be 1 station past this one.',
    );
    return '$_temp0';
  }

  @override
  String inspectionLocationBehind(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'You seem to be $count stations before this one.',
      one: 'You seem to be 1 station before this one.',
    );
    return '$_temp0';
  }

  @override
  String inspectionLocationOtherAisle(int aisle, int current) {
    return 'You seem to be in aisle $aisle; this station is in aisle $current.';
  }

  @override
  String inspectionLocationOutside(int meters) {
    return 'You are about $meters m from this section.';
  }

  @override
  String get locationShow => 'Show my location';

  @override
  String get locationHide => 'Hide my location';

  @override
  String get locationFinding => 'Finding your location…';

  @override
  String locationWeak(int accuracy) {
    return 'Weak GPS signal (±$accuracy m). Use the rows and tree labels to find your place.';
  }

  @override
  String get locationDenied => 'Location is blocked. Allow it for this app in the phone settings.';

  @override
  String get locationServiceOff => 'Turn on location (GPS) on the phone.';

  @override
  String get locationFailed => 'Your location is not available right now.';

  @override
  String mapLocationOutside(int meters) {
    return 'You are about $meters m outside the farm map.';
  }

  @override
  String get iconsGuideTitle => 'Icons guide';

  @override
  String get iconsGuideEyebrow => 'Learn the pictures';

  @override
  String get iconsGuideIntro => 'Each kind of work, problem and status always has the same picture and colour everywhere in the app.';

  @override
  String get iconsGuideSeverity => 'Severity and priority';

  @override
  String get iconsGuideTaskStatus => 'Task status';

  @override
  String get iconsGuideIssueStatus => 'Issue status';

  @override
  String get iconsGuideInventory => 'Inventory categories';

  @override
  String get iconsGuidePlanStatus => 'Schedule status';

  @override
  String get iconsGuideReviewDecision => 'Engineer review';

  @override
  String get scheduleRepeatField => 'How often';

  @override
  String scheduleEveryDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count days',
      one: 'Every day',
    );
    return '$_temp0';
  }

  @override
  String scheduleEveryWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Every $count weeks',
      one: 'Every week',
    );
    return '$_temp0';
  }

  @override
  String get scheduleDateWithinYear => 'A schedule starts today or later and can run for up to one year.';

  @override
  String get scheduleAllWorkers => 'All workers';

  @override
  String get scheduleAllWorkersHint => 'Choose nobody to give the tasks to every worker.';

  @override
  String get scheduleErrRepeat => 'A schedule repeats every 1 to 12 days or weeks.';

  @override
  String get scheduleErrStartPast => 'The start date cannot be in the past.';

  @override
  String get scheduleErrEndBeforeStart => 'The end date must be on or after the start date.';

  @override
  String get scheduleErrEndTooLate => 'The end date can be at most one year after the start date.';

  @override
  String get scheduleErrRate => 'Enter a dose above zero.';

  @override
  String get scheduleErrRateDetails => 'Choose how the dose is measured.';

  @override
  String get scheduleErrIrrigationProduct => 'Irrigation schedules cannot use a product.';

  @override
  String get scheduleErrTargets => 'Choose at least one place.';

  @override
  String get scheduleErrCombinedTargets => 'One combined task needs specific sections or zones, not the whole farm.';

  @override
  String get scheduleErrCombinedKind => 'One combined task can only group places of the same kind.';

  @override
  String get scheduleEdit => 'Edit';

  @override
  String get scheduleEditTitle => 'Edit schedule';

  @override
  String get scheduleSaveChanges => 'Save changes';

  @override
  String get scheduleCopy => 'Copy';

  @override
  String get scheduleCopyTitle => 'Copy schedule';

  @override
  String get scheduleHistoryTitle => 'Past runs';

  @override
  String get scheduleHistoryEmpty => 'No tasks yet. Each run\'s tasks are created the day before.';

  @override
  String get scheduleSkippedStock => 'Skipped: not enough stock';

  @override
  String get scheduleArchiveConfirmTitle => 'Archive this schedule?';

  @override
  String get scheduleArchiveConfirmBody => 'It stops creating tasks and leaves the list. Tasks it already created stay.';

  @override
  String scheduleDose(String amount, String unit, String basis) {
    return '$amount $unit · $basis';
  }

  @override
  String get scheduleShowArchived => 'Show archived';

  @override
  String get scheduleRestore => 'Restore';

  @override
  String get scheduleSkippedWarning => 'Runs skipped: not enough stock. Add stock to continue.';

  @override
  String get scheduleZonesAll => 'All zones';

  @override
  String get scheduleZonesClear => 'Clear';

  @override
  String get inventoryPhotoTitle => 'Photo';

  @override
  String get inventoryPhotoHint => 'A photo of the bag or bottle helps everyone recognise it.';

  @override
  String get inventoryPhotoRemove => 'Remove photo';

  @override
  String get inventoryPhotoWillRemove => 'The photo will be removed when you save.';

  @override
  String get inventoryPhotoPrepareFailed => 'That photo could not be prepared. Try another one.';

  @override
  String get inventoryPhotoUploadFailed => 'The photo could not be uploaded. Check your connection and try again.';

  @override
  String get taskWhatToUse => 'What to use';

  @override
  String get taskProductUnknown => 'Product';

  @override
  String get taskStockShort => 'Not enough in stock for this task';

  @override
  String get taskFromSchedule => 'From schedule';

  @override
  String get taskResultTitle => 'Result';

  @override
  String get taskNoPhotos => 'No photos';

  @override
  String taskInStock(String quantity, String unit) {
    return 'In stock: $quantity $unit';
  }

  @override
  String taskUsedAmount(String quantity, String unit) {
    return 'Used $quantity $unit';
  }

  @override
  String taskShortBy(String quantity, String unit) {
    return 'Short by $quantity $unit';
  }

  @override
  String taskDoneBy(String name, String time) {
    return 'Done by $name · $time';
  }

  @override
  String taskApprovedBy(String name, String time) {
    return 'Approved by $name · $time';
  }

  @override
  String taskReturnedBy(String name, String time) {
    return 'Returned by $name · $time';
  }

  @override
  String taskCancelledBy(String name, String time) {
    return 'Cancelled by $name · $time';
  }

  @override
  String taskAssignedTo(String names) {
    return 'To: $names';
  }

  @override
  String get notificationsEmpty => 'Nothing new.';

  @override
  String get notificationsMarkAllRead => 'Mark all as read';

  @override
  String get notificationsLoadFailed => 'Notifications could not be loaded.';

  @override
  String get notifUnknown => 'Farm update';

  @override
  String notifTaskAssigned(String title) {
    return 'New task: $title';
  }

  @override
  String notifTaskReturned(String title) {
    return 'Task returned: $title';
  }

  @override
  String notifTaskNeedsReview(String title) {
    return 'Needs review: $title';
  }

  @override
  String notifTaskReminder(String title) {
    return 'Not started yet: $title';
  }

  @override
  String notifIssueReported(String type, String tree) {
    return 'New issue: $type · tree $tree';
  }

  @override
  String notifStockSkipped(String plan, String item) {
    return 'Schedule skipped: $plan · not enough $item';
  }

  @override
  String notifStockLow(String item, String quantity, String unit) {
    return 'Low stock: $item · $quantity $unit left';
  }

  @override
  String notifDailyTasks(String count) {
    return 'Your tasks today: $count';
  }

  @override
  String notifDailySummary(String completed, String issues, String review) {
    return 'Today: $completed done · $issues new issues · $review waiting for review';
  }

  @override
  String get pushCardTitle => 'Get notified on this phone';

  @override
  String get pushCardBody => 'New tasks, returned tasks and urgent issues, even when the app is closed.';

  @override
  String get pushTurnOn => 'Turn on notifications';

  @override
  String get pushNeedsInstall => 'To get notifications on iPhone, open the app from your Home Screen (Share, then Add to Home Screen).';

  @override
  String get pushDenied => 'Notifications are blocked for this app. Turn them on in the phone\'s settings.';

  @override
  String get pushFailed => 'Notifications could not be turned on. Try again.';

  @override
  String get pushOn => 'Notifications are on for this phone.';

  @override
  String get tasksFilterClear => 'Clear filter';

  @override
  String get tasksFilterEmptyTitle => 'Nothing here';

  @override
  String get tasksFilterEmptyMessage => 'No tasks match this filter right now.';

  @override
  String get tasksFocusOverdue => 'Overdue';

  @override
  String get tasksFocusReview => 'Waiting for review';

  @override
  String get tasksFocusUnassigned => 'Nobody assigned';

  @override
  String get tasksFocusInProgress => 'In progress';

  @override
  String get tasksFocusPerson => 'One person';

  @override
  String issuesZoneFilter(String zone) {
    return 'Zone $zone';
  }

  @override
  String get dashboardUnavailable => 'The dashboard is not available right now.';

  @override
  String get dashboardTitle => 'Farm dashboard';

  @override
  String get dashboardAllClear => 'All clear today';

  @override
  String dashboardNeedsYou(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count things need you today',
      one: '1 thing needs you today',
    );
    return '$_temp0';
  }

  @override
  String get dashboardWholeFarm => 'Whole farm';

  @override
  String dashboardSection(String code) {
    return 'Section $code';
  }

  @override
  String get dashboardPeriodToday => 'Today';

  @override
  String dashboardPeriodDays(int days) {
    return '$days days';
  }

  @override
  String dashboardUpdatedAt(String time) {
    return 'Updated $time';
  }

  @override
  String dashboardOfflineSince(String time) {
    return 'Offline · numbers from $time';
  }

  @override
  String get dashboardRefresh => 'Refresh';

  @override
  String get dashboardLoadFailedTitle => 'The dashboard could not load';

  @override
  String get dashboardLoadFailedMessage => 'Check the connection and try again.';

  @override
  String get dashboardNever => 'never';

  @override
  String get dashboardToday => 'today';

  @override
  String get dashboardYesterday => 'yesterday';

  @override
  String dashboardDaysAgo(int days) {
    return '$days days ago';
  }

  @override
  String get dashboardAttentionEyebrow => 'Decide now';

  @override
  String get dashboardAttentionTitle => 'Needs your attention';

  @override
  String get dashboardAttentionNone => 'Nothing needs a decision right now.';

  @override
  String dashboardUrgentIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count urgent issues',
      one: '1 urgent issue',
    );
    return '$_temp0';
  }

  @override
  String dashboardHighIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count high issues',
      one: '1 high issue',
    );
    return '$_temp0';
  }

  @override
  String dashboardTasksToReview(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks to review',
      one: '1 task to review',
    );
    return '$_temp0';
  }

  @override
  String dashboardOverdueTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count overdue tasks',
      one: '1 overdue task',
    );
    return '$_temp0';
  }

  @override
  String dashboardPeopleNotStarted(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people have not started today',
      one: '1 person has not started today',
    );
    return '$_temp0';
  }

  @override
  String dashboardPersonNotStarted(String name) {
    return '$name has not started today';
  }

  @override
  String dashboardUnfinishedInspection(String section) {
    return 'Unfinished inspection · Section $section';
  }

  @override
  String dashboardInspectionProgress(String progress, String when) {
    return '$progress trees · last $when';
  }

  @override
  String dashboardIssuesToConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues to confirm',
      one: '1 issue to confirm',
    );
    return '$_temp0';
  }

  @override
  String get dashboardIssuesToConfirmHint => 'Found in an inspection; confirm before fixing';

  @override
  String dashboardUnassignedTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks with nobody assigned',
      one: '1 task with nobody assigned',
    );
    return '$_temp0';
  }

  @override
  String dashboardStuckTasks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks stuck in progress',
      one: '1 task stuck in progress',
    );
    return '$_temp0';
  }

  @override
  String dashboardIssuesWithoutTask(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count issues nobody is fixing',
      one: '1 issue nobody is fixing',
    );
    return '$_temp0';
  }

  @override
  String get dashboardIssuesWithoutTaskHint => 'Open more than 7 days';

  @override
  String dashboardLowStock(String name) {
    return 'Low stock: $name';
  }

  @override
  String dashboardStockLeft(String amount) {
    return '$amount left of the minimum';
  }

  @override
  String dashboardBlockedRun(String name) {
    return 'Schedule skipped for stock: $name';
  }

  @override
  String dashboardNoMinimums(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count products have no minimum stock',
      one: '1 product has no minimum stock',
    );
    return '$_temp0';
  }

  @override
  String get dashboardNoMinimumsHint => 'Without a minimum they never warn';

  @override
  String get dashboardActionOpen => 'Open';

  @override
  String get dashboardActionReview => 'Review';

  @override
  String get dashboardActionPlan => 'Plan';

  @override
  String get dashboardActionAssign => 'Assign';

  @override
  String get dashboardActionAddStock => 'Add';

  @override
  String get dashboardActionSet => 'Set';

  @override
  String get dashboardTodayEyebrow => 'Is the work getting done?';

  @override
  String get dashboardTodayTitle => 'Today\'s work';

  @override
  String dashboardDoneOf(int done, int total) {
    return '$done of $total done';
  }

  @override
  String get dashboardNoTasksToday => 'No tasks are planned for today.';

  @override
  String dashboardTodayBreakdown(int inProgress, int notStarted) {
    return '$inProgress in progress · $notStarted not started';
  }

  @override
  String get dashboardNotStarted => 'Not started today';

  @override
  String get dashboardNothingToday => 'Nothing planned today';

  @override
  String dashboardLastActivity(String time) {
    return 'Last activity $time';
  }

  @override
  String dashboardPersonToday(int done, int total) {
    return '$done / $total today';
  }

  @override
  String dashboardPersonOpen(int count) {
    return '$count open';
  }

  @override
  String dashboardPersonOverdue(int count) {
    return '$count overdue';
  }

  @override
  String dashboardCall(String name) {
    return 'Call $name';
  }

  @override
  String dashboardNumberCopied(String number) {
    return 'Number copied: $number';
  }

  @override
  String get dashboardNewTask => 'New task';

  @override
  String get dashboardHealthEyebrow => 'How are the trees?';

  @override
  String get dashboardHealthTitle => 'Inspections and tree health';

  @override
  String dashboardCheckedRecently(int checked, int total, int days) {
    return '$checked of $total trees checked in the last $days days';
  }

  @override
  String get dashboardOffshootsEyebrow => 'Only you see this';

  @override
  String get dashboardOffshootsTitle => 'Offshoots';

  @override
  String get dashboardOffshootsNone => 'No offshoots counted yet. Count them in a tree\'s Edit or during an inspection walk.';

  @override
  String dashboardOffshootsUnit(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'offshoots in all',
      one: 'offshoot in all',
    );
    return '$_temp0';
  }

  @override
  String dashboardOffshootsCounted(int counted, int trees) {
    return 'Counted on $counted of $trees trees';
  }

  @override
  String dashboardOffshootsAverage(String average, String when) {
    return '$average per counted tree · last count $when';
  }

  @override
  String dashboardOffshootsTileCounted(int counted, int trees) {
    return '$counted of $trees counted';
  }

  @override
  String get dashboardOffshootsTileNone => 'Not counted';

  @override
  String get dashboardNothingChecked => 'No tree has been inspected yet, so tree health is unknown.';

  @override
  String dashboardProblemsAmongChecked(String percent, int withIssues, int checked) {
    return 'Problems among checked trees: $percent ($withIssues of $checked)';
  }

  @override
  String dashboardOpenIssues(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count open issues',
      one: '1 open issue',
    );
    return '$_temp0';
  }

  @override
  String dashboardPlanInspection(String code) {
    return 'Plan next inspection: Section $code';
  }

  @override
  String get dashboardNotChecked => 'Not checked';

  @override
  String get dashboardNeverChecked => 'never checked';

  @override
  String get dashboardFocusEyebrow => 'What first?';

  @override
  String get dashboardFocusTitle => 'Where to focus';

  @override
  String get dashboardFocusHint => 'Irrigation zones ranked by how serious, how old and how widespread their problems are.';

  @override
  String get dashboardFocusNone => 'No problem spots: no open issues in any zone.';

  @override
  String get dashboardLineProblem => 'Line problem';

  @override
  String dashboardUrgentCount(int count) {
    return '$count urgent';
  }

  @override
  String dashboardZoneIssues(int issues, int trees, int zoneTrees) {
    String _temp0 = intl.Intl.pluralLogic(
      issues,
      locale: localeName,
      other: '$issues issues',
      one: '1 issue',
    );
    return '$_temp0 on $trees of $zoneTrees trees';
  }

  @override
  String dashboardLineProblemHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count trees have',
      one: '1 tree has',
    );
    return '$_temp0 water problems: check the valve and line first';
  }

  @override
  String dashboardZoneChecked(String when) {
    return 'Last checked $when';
  }

  @override
  String get dashboardZoneIssuesButton => 'Issues';

  @override
  String get dashboardZoneMapButton => 'Map';

  @override
  String dashboardFixTask(int count) {
    return 'Fix task ($count)';
  }

  @override
  String get dashboardProblemMap => 'Open the map with problems';

  @override
  String dashboardFixTitleLine(String zone) {
    return 'Check valve and line · $zone';
  }

  @override
  String dashboardFixTitle(String type, String zone) {
    return 'Fix $type · $zone';
  }

  @override
  String dashboardFixSheetTitle(String zone) {
    return 'One fix task for $zone';
  }

  @override
  String dashboardFixSheetHint(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count confirmed issues go on one task.',
      one: '1 confirmed issue goes on the task.',
    );
    return '$_temp0 The worker marks each one fixed. Issues still waiting for confirmation are left out.';
  }

  @override
  String get dashboardFixTitleLabel => 'Task title';

  @override
  String get dashboardFixWho => 'Who does it?';

  @override
  String get dashboardFixWhen => 'When?';

  @override
  String get dashboardTomorrow => 'Tomorrow';

  @override
  String get dashboardFixOffline => 'Connect to the internet to create this task.';

  @override
  String get dashboardFixConflict => 'Someone already put one of these issues on a task. Refresh and try again.';

  @override
  String get dashboardFixFailed => 'The task could not be created. Try again.';

  @override
  String get dashboardFixCreate => 'Create the task';

  @override
  String notifDailySummaryOverdue(String completed, String issues, String review, String overdue) {
    return 'Today: $completed done · $issues new issues · $review waiting for review · $overdue overdue';
  }

  @override
  String notifPeopleNotStarted(String names) {
    return 'Not started yet: $names';
  }

  @override
  String notifIssuesUnhandled(String count) {
    return '$count urgent or high issues have waited over a day with nobody on them';
  }

  @override
  String notifLineProblem(String zone, String waterTrees, String trees) {
    return 'Irrigation line problem in $zone: $waterTrees of $trees trees have water problems';
  }

  @override
  String notifSectionsNotChecked(String codes) {
    return 'Not inspected in 14 days: Sections $codes';
  }

  @override
  String get dashboardTrendsEyebrow => 'Better or worse?';

  @override
  String get dashboardTrendsToday => 'Today so far';

  @override
  String dashboardTrendsDays(int days) {
    return 'The last $days days';
  }

  @override
  String get dashboardFound => 'Issues found';

  @override
  String get dashboardFixed => 'Issues fixed';

  @override
  String get dashboardOpen => 'Open';

  @override
  String get dashboardSameAsBefore => 'Same as the period before';

  @override
  String dashboardMoreThanBefore(int count) {
    return '$count more than the period before';
  }

  @override
  String dashboardFewerThanBefore(int count) {
    return '$count fewer than the period before';
  }

  @override
  String dashboardFallingBehind(int count) {
    return 'Falling behind: $count more found than fixed';
  }

  @override
  String get dashboardCatchingUp => 'Keeping up: as many fixed as found';

  @override
  String dashboardOnTime(String percent, int onTime, int total) {
    return '$percent of finished tasks were done on their day ($onTime of $total)';
  }

  @override
  String get dashboardOnTimeNone => 'No dated task was finished in this period.';

  @override
  String dashboardReturned(int returned, int reviewed) {
    return '$returned of $reviewed reviewed tasks were sent back to redo';
  }

  @override
  String get dashboardReviewedNone => 'No task was reviewed in this period.';

  @override
  String dashboardDaysToFix(String days) {
    return '$days days on average from report to fix';
  }

  @override
  String get dashboardDaysToFixNone => 'No issue was fixed in this period.';

  @override
  String dashboardOpenIssuesWeeks(int weeks) {
    return 'Open issues, last $weeks weeks';
  }

  @override
  String get dashboardShowWeeks => 'Show the weekly numbers';

  @override
  String get dashboardHideWeeks => 'Hide the weekly numbers';

  @override
  String get dashboardWeekEnding => 'Week to';

  @override
  String get dashboardComingEyebrow => 'What is coming?';

  @override
  String get dashboardComingTitle => 'Scheduled for the next 7 days';

  @override
  String get dashboardComingNone => 'No scheduled operations in the next 7 days.';

  @override
  String dashboardPlaces(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count places',
      one: '1 place',
    );
    return '$_temp0';
  }

  @override
  String get dashboardAllWorkers => 'all workers';

  @override
  String dashboardPeople(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count people',
      one: '1 person',
    );
    return '$_temp0';
  }

  @override
  String get dashboardStockShort => 'Not enough stock';

  @override
  String get dashboardAllSchedules => 'All schedules';

  @override
  String get inspectionReviewSummaryTitle => 'Inspection summary';

  @override
  String inspectionReviewTime(String start, String end, int minutes) {
    return '$start–$end ($minutes min)';
  }

  @override
  String inspectionReviewCoverage(int done, int total, int stations) {
    return '$done of $total trees · $stations stations';
  }

  @override
  String inspectionReviewFound(int found, int still, int notSeen) {
    return '$found new · $still still there · $notSeen no longer seen';
  }

  @override
  String get inspectionReviewMapTitle => 'Where the issues are';

  @override
  String inspectionReviewIssuesTitle(int count) {
    return 'Issues found ($count)';
  }

  @override
  String get inspectionReviewAll => 'All';

  @override
  String get inspectionReviewNew => 'New';

  @override
  String get inspectionReviewStill => 'Still there';

  @override
  String inspectionReviewNotSeenTitle(int count) {
    return 'No longer seen ($count)';
  }

  @override
  String get inspectionReviewWrong => 'Wrong';

  @override
  String get inspectionReviewWrongHint => 'Not an issue: dismiss it';

  @override
  String get inspectionReviewKeep => 'Keep';

  @override
  String get inspectionReviewChangeSeverity => 'Change severity';

  @override
  String get inspectionReviewChangeType => 'Change issue type';

  @override
  String inspectionReviewWas(String type) {
    return 'Was: $type';
  }

  @override
  String get inspectionReviewNextTitle => 'What approval does';

  @override
  String inspectionReviewWaterLine(int trees) {
    return '$trees trees → one water and dripper task for all workers';
  }

  @override
  String inspectionReviewWeedLine(int trees) {
    return '$trees trees → one weed task for all workers, then every 14 days until fixed';
  }

  @override
  String inspectionReviewHealthLine(int trees) {
    return '$trees trees → their health changes; no task';
  }

  @override
  String inspectionReviewDate(String date) {
    return 'Task date: $date';
  }

  @override
  String get inspectionReviewApprove => 'Approve inspection';

  @override
  String get inspectionReviewApproved => 'Inspection approved. Tasks were created for the workers.';

  @override
  String inspectionReviewWaterTitle(String section) {
    return 'Water and drippers · Section $section';
  }

  @override
  String inspectionReviewWeedTitle(String section) {
    return 'Harmful weeds · Section $section';
  }

  @override
  String get inspectionReviewApproveFailed => 'The approval could not be saved. Check the connection and try again.';

  @override
  String get inspectionReviewNeedsConnection => 'Approving needs a connection.';

  @override
  String get inspectionReviewNoIssues => 'No issues found. Approving changes nothing on the trees.';

  @override
  String get inspectionReviewLoadFailed => 'The inspection could not be loaded.';

  @override
  String inspectionReviewTreeFilter(String code) {
    return 'Tree $code';
  }

  @override
  String get taskWeedFollowUps => 'Weed follow-ups';

  @override
  String taskWeedRound(int round) {
    return 'Round $round. The next check is 14 days after this task is done, for trees that still have weeds.';
  }

  @override
  String get taskWeedStopped => 'Follow-ups stopped.';

  @override
  String get taskWeedResolved => 'All weeds fixed. No more follow-ups.';

  @override
  String get taskWeedStop => 'Stop follow-ups';

  @override
  String get tasksStatusNew => 'New';

  @override
  String get tasksStatusInProgress => 'In progress';

  @override
  String get tasksStatusReview => 'Waiting for review';

  @override
  String get tasksStatusDone => 'Done';

  @override
  String get tasksStatusCancelled => 'Cancelled';

  @override
  String tasksStatusChip(String label, int count) {
    return '$label $count';
  }

  @override
  String get tasksFiltersButton => 'Filters';

  @override
  String tasksFiltersButtonCount(int count) {
    return 'Filters ($count)';
  }

  @override
  String get tasksFiltersTitle => 'Filter tasks';

  @override
  String get tasksFilterDate => 'Date';

  @override
  String get tasksDateAny => 'Any date';

  @override
  String get tasksDateOverdue => 'Overdue';

  @override
  String get tasksDateToday => 'Today';

  @override
  String get tasksDateWeek => 'Next 7 days';

  @override
  String get tasksDateNone => 'No date';

  @override
  String get tasksFilterPerson => 'Person';

  @override
  String get tasksPersonAnyone => 'Anyone';

  @override
  String get tasksPersonMe => 'Me';

  @override
  String get tasksPersonNobody => 'Nobody assigned';

  @override
  String get tasksFilterSection => 'Section';

  @override
  String get tasksSectionAll => 'Every section';

  @override
  String get tasksFilterType => 'Type';

  @override
  String get tasksFilterPriority => 'Priority';

  @override
  String get tasksFiltersApply => 'Show tasks';

  @override
  String get tasksFiltersReset => 'Reset';

  @override
  String get tasksFilterClearAll => 'Clear all';

  @override
  String get tasksShareLink => 'Copy link';

  @override
  String get tasksLinkCopied => 'Link copied';

  @override
  String get tasksOverdueBadge => 'Overdue';

  @override
  String get taskMenuMore => 'More actions';

  @override
  String get taskCancelAction => 'Cancel task';

  @override
  String get taskDeleteAction => 'Delete task';

  @override
  String get taskRestoreAction => 'Restore';

  @override
  String taskCancelTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cancel $count tasks?',
      one: 'Cancel this task?',
    );
    return '$_temp0';
  }

  @override
  String taskDeleteTitle(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count tasks?',
      one: 'Delete this task?',
    );
    return '$_temp0';
  }

  @override
  String get taskCancelExplain => 'The people on it are told, and it moves to Cancelled.';

  @override
  String get taskDeleteExplain => 'It disappears for everyone but you. Nothing is erased, and you can restore it from Cancelled.';

  @override
  String get taskRemovalStartedWarning => 'Someone has already started this work.';

  @override
  String get taskRemovalInspectionWarning => 'Its inspection is cancelled too. Saved stations are kept.';

  @override
  String get taskRemovalPhotosWarning => 'It has photos. They are kept.';

  @override
  String taskRemovalTold(String names) {
    return 'Told: $names';
  }

  @override
  String get taskRemovalReason => 'Why?';

  @override
  String get taskReasonMistake => 'Made by mistake';

  @override
  String get taskReasonDuplicate => 'Duplicate';

  @override
  String get taskReasonNotNeeded => 'No longer needed';

  @override
  String get taskReasonOther => 'Other';

  @override
  String get taskRemovalNote => 'Note (optional)';

  @override
  String get taskRemovalNoteRequired => 'Write a short reason';

  @override
  String taskCancelConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Cancel $count tasks',
      one: 'Cancel task',
    );
    return '$_temp0';
  }

  @override
  String taskDeleteConfirm(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Delete $count tasks',
      one: 'Delete task',
    );
    return '$_temp0';
  }

  @override
  String get taskRemovalKeep => 'Keep it';

  @override
  String taskCancelledDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks cancelled',
      one: 'Task cancelled',
    );
    return '$_temp0';
  }

  @override
  String taskDeletedDone(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks deleted',
      one: 'Task deleted',
    );
    return '$_temp0';
  }

  @override
  String get taskUndo => 'Undo';

  @override
  String get taskRestoredDone => 'Task restored';

  @override
  String taskRestoredIssuesMoved(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: 'Task restored. $count of its issues are now on other tasks.',
      one: 'Task restored. 1 of its issues is now on another task.',
    );
    return '$_temp0';
  }

  @override
  String get taskRemovalNeedsInternet => 'Needs internet';

  @override
  String get taskRemovalFailed => 'Couldn\'t do that. Try again.';

  @override
  String taskDeletedBy(String name, String time) {
    return 'Deleted by $name · $time';
  }

  @override
  String get taskDeletedBanner => 'Deleted. Only you can see this task.';

  @override
  String get taskDeletedBadge => 'Deleted';

  @override
  String get activityDeleted => 'Task deleted';

  @override
  String get activityRestored => 'Task restored';

  @override
  String tasksSelectCount(int count) {
    return '$count selected';
  }

  @override
  String get tasksSelectCancel => 'Cancel';

  @override
  String get tasksSelectDelete => 'Delete';

  @override
  String get tasksSelectDone => 'Done';

  @override
  String notifTaskCancelled(String title) {
    return 'Task cancelled: $title';
  }

  @override
  String notifTaskRestored(String title) {
    return 'Task back on: $title';
  }

  @override
  String get treeOffshootHistory => 'Offshoot history';

  @override
  String get treeOffshootHistoryEmpty => 'No counts yet.';

  @override
  String get treeOffshootHistoryLoadFailed => 'Could not load offshoot history. Retry';

  @override
  String treeOffshootChangeUp(int change, String date) {
    return '+$change since $date';
  }

  @override
  String treeOffshootChangeDown(int change, String date) {
    return '−$change since $date';
  }

  @override
  String treeOffshootChangeNone(String date) {
    return 'No change since $date';
  }

  @override
  String treeOffshootFromInspection(String section) {
    return 'Inspection of section $section';
  }

  @override
  String get treeOffshootFromInspectionNoSection => 'Inspection';

  @override
  String get treeOffshootFromEdit => 'Edit form';

  @override
  String treeOffshootShowAll(int count) {
    return 'Show all ($count)';
  }

  @override
  String treeOffshootChartSemantics(int first, int last) {
    return 'Offshoot counts over time, from $first to $last';
  }

  @override
  String get mapIssueTimeFilter => 'When';

  @override
  String get mapIssueTimeOpenNow => 'Open now';

  @override
  String get mapIssueTimeClosedNow => 'Had before, closed now';

  @override
  String get mapIssueTimeAnyTime => 'Any time';

  @override
  String get issuesHistoryByIssue => 'By issue';

  @override
  String get issuesHistoryByTree => 'By tree';

  @override
  String issuesTreePastCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count past issues',
      one: '1 past issue',
    );
    return '$_temp0';
  }

  @override
  String issuesTreeLastClosed(String type, String date) {
    return 'Last: $type, closed $date';
  }

  @override
  String get speechTestTitle => 'Speech check';

  @override
  String get speechTestIntro => 'Checks what this phone hears in Egyptian Arabic before the voice assistant goes live. Pick a word, let the worker hear it, then tap the microphone while they say it. Nothing is saved or sent to the farm.';

  @override
  String get speechTestRecognitionYes => 'This browser can turn speech into text.';

  @override
  String get speechTestRecognitionNo => 'This browser can\'t turn speech into text. Use Chrome on Android.';

  @override
  String get speechTestSynthesisNo => 'This browser can\'t speak text.';

  @override
  String get speechTestVoicesLoading => 'Looking for Arabic voices…';

  @override
  String get speechTestNoArabicVoice => 'No Arabic voice on this phone. Install Arabic in Google\'s text-to-speech settings.';

  @override
  String speechTestArabicVoices(String names) {
    return 'Arabic voices: $names';
  }

  @override
  String get speechTestVoices => 'Arabic voices';

  @override
  String get speechTestPickWord => 'Word to test';

  @override
  String get speechTestFree => 'Free speech';

  @override
  String get speechTestListen => 'Listen';

  @override
  String get speechTestStop => 'Stop listening';

  @override
  String get speechTestListening => 'Listening… speak now';

  @override
  String get speechTestTap => 'Tap the microphone and speak';

  @override
  String get speechTestSpeakBack => 'Say what was heard out loud';

  @override
  String get speechTestSayAgain => 'Say it again';

  @override
  String speechTestRight(String word) {
    return 'Heard right: $word';
  }

  @override
  String speechTestWrong(String word) {
    return 'Not heard as $word';
  }

  @override
  String speechTestTotal(int right, int tries) {
    return 'Right $right of $tries';
  }

  @override
  String get speechTestCopy => 'Copy results';

  @override
  String get speechTestCopied => 'Results copied';

  @override
  String get speechTestReportTitle => 'Speech check results';

  @override
  String get speechTestErrorMic => 'The microphone is blocked. Allow it for this app in Chrome\'s site settings.';

  @override
  String get speechTestErrorNoSpeech => 'Nothing was heard. Try again, closer to the phone.';

  @override
  String get speechTestErrorNetwork => 'Speech needs internet. Check the connection.';

  @override
  String get speechTestErrorAudio => 'The microphone couldn\'t be used.';

  @override
  String get speechTestErrorLanguage => 'This phone doesn\'t offer Egyptian Arabic speech.';

  @override
  String speechTestErrorOther(String code) {
    return 'Speech stopped ($code).';
  }

  @override
  String get assistantTitle => 'Voice assistant';

  @override
  String get assistantMoreTile => 'Voice assistant';

  @override
  String get assistantTapToTalk => 'Tap and ask';

  @override
  String get assistantListening => 'Listening…';

  @override
  String get assistantThinking => 'Thinking…';

  @override
  String get assistantSpeaking => 'Speaking…';

  @override
  String get assistantStopSpeaking => 'Stop speaking';

  @override
  String get assistantTypeHint => 'Type a question';

  @override
  String get assistantSend => 'Send';

  @override
  String get assistantNoMic => 'Speech isn\'t available in this browser. Type your question instead.';

  @override
  String get assistantNoFarm => 'Join a farm to use the assistant.';

  @override
  String assistantUsage(int used, int limit) {
    return '$used of $limit questions today';
  }

  @override
  String get assistantConfirm => 'Yes, do it';

  @override
  String get assistantCancel => 'Cancel';

  @override
  String notifVoiceSummary(String changes, String requests) {
    return 'Voice assistant today: $changes changes · $requests requests';
  }
}
