/// Distinct lifecycle states for a daily schedule plan in OKOA SEM.
enum PlanningStatus {
  /// The user has not yet configured their planning deadline.
  notConfigured,

  /// The planning window is open; the user can freely prepare and adjust their schedule.
  planningOpen,

  /// The user has explicitly submitted a schedule passing all completion criteria.
  planComplete,

  /// The planning deadline passed without an explicitly confirmed, valid plan.
  locked,

  /// The app encountered an ambiguous offline/temporal gap requiring reconciliation.
  recoveryRequired;

  /// Parses a string representation to [PlanningStatus].
  static PlanningStatus fromString(String value) {
    return switch (value.toLowerCase()) {
      'notconfigured' || 'not_configured' => PlanningStatus.notConfigured,
      'planningopen' || 'planning_open' => PlanningStatus.planningOpen,
      'plancomplete' || 'plan_complete' => PlanningStatus.planComplete,
      'locked' => PlanningStatus.locked,
      'recoveryrequired' ||
      'recovery_required' => PlanningStatus.recoveryRequired,
      _ => PlanningStatus.notConfigured,
    };
  }
}
