enum FarmRole {
  owner,
  agriculturalEngineer,
  worker,
  accountant,

  /// Reads everything the owner reads and changes nothing
  /// (OBSERVER_OWNER_PLAN.md). The server refuses its writes too.
  observerOwner;

  static FarmRole fromJson(String value) => switch (value) {
        'owner' => owner,
        'agricultural_engineer' => agriculturalEngineer,
        'worker' => worker,
        'accountant' => accountant,
        'observer_owner' => observerOwner,
        _ => throw FormatException('Unknown farm role: $value'),
      };

  String get wireValue => switch (this) {
        owner => 'owner',
        agriculturalEngineer => 'agricultural_engineer',
        worker => 'worker',
        accountant => 'accountant',
        observerOwner => 'observer_owner',
      };

  /// May look but never add, edit, report or inspect.
  bool get isReadOnly => this == observerOwner;

  /// Sees the managers' pages (all tasks, issues, inventory history,
  /// schedules); whether they may change anything is [canManageTasks] etc.
  bool get seesManagerPages =>
      this == owner || this == agriculturalEngineer || this == observerOwner;

  /// Sees the owner's private numbers (offshoots, the owner dashboard).
  bool get seesOwnerData => this == owner || this == observerOwner;

  /// Reports a tree issue (every working member, not an observer).
  bool get canReportIssues => isOperational && !isReadOnly;

  bool get isOperational => this != accountant;
  bool get canManageTasks => this == owner || this == agriculturalEngineer;
  bool get canReview => canManageTasks;

  /// Inventory items/categories are readable by every operational member;
  /// editing them (and the transaction ledger) is manager-only. Kept separate
  /// from [canManageTasks] so the sets can diverge later.
  bool get canManageInventory => this == owner || this == agriculturalEngineer;

  /// Operation schedules are visible to and editable by managers only
  /// (workers only ever see the generated tasks).
  bool get canManageSchedules => this == owner || this == agriculturalEngineer;

  String get label => switch (this) {
        owner => 'Owner',
        agriculturalEngineer => 'Agricultural engineer',
        worker => 'Worker',
        accountant => 'Accountant',
        observerOwner => 'Owner (view only)',
      };
}
