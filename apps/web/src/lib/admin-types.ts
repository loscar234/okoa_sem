export interface AdminMeta {
  total: number;
  page: number;
  limit: number;
  totalPages: number;
}

export interface AdminUserSummary {
  id: string;
  email: string;
  displayName: string;
  role?: string | null;
  status?: string | null;
  lastSyncStatus?: string | null;
  lastReportedPendingCount?: number | null;
  lastSyncSuccessAt?: string | null;
  createdAt: string;
  updatedAt?: string | null;
  lastLoginAt?: string | null;
  failedLoginAttempts?: number | null;
  lockedUntil?: string | null;
  lastSyncAttemptAt?: string | null;
  activeSyncBatchId?: string | null;
  activeSyncStatus?: string | null;
  activeSyncTotalItems?: number | null;
  activeSyncProcessedItems?: number | null;
  activeSyncSuccessfulItems?: number | null;
  activeSyncFailedItems?: number | null;
  activeSyncStage?: string | null;
  activeSyncStartedAt?: string | null;
  activeSyncUpdatedAt?: string | null;
  tasksCount?: number;
  completionsCount?: number;
  restrictionsCount?: number;
  paymentsCount?: number;
}

export interface AdminTask {
  id: string;
  title: string;
  description?: string | null;
  userId: string;
  user?: {
    id?: string;
    email?: string | null;
    displayName?: string | null;
  } | null;
  taskType?: string | null;
  templateId?: string | null;
  startTime?: string | null;
  endTime?: string | null;
  durationMinutes?: number | null;
  actualStartTime?: string | null;
  actualEndTime?: string | null;
  status?: string | null;
  targetSteps?: number | null;
  enforceWithTime?: boolean | null;
  dailyScheduleId?: string | null;
  restrictedApps?: string[] | null;
  isArchived?: boolean;
  completionCount?: number;
  paymentCount?: number;
}

export interface AdminRestriction {
  id: string;
  eventType: string;
  userId: string;
  user?: { id?: string; email?: string | null; displayName?: string | null } | null;
  outcome: string;
  reason?: string | null;
  restrictedCount?: number | null;
  occurredAt: string;
}

export interface AdminPayment {
  id: string;
  amount: number;
  userId: string;
  user?: { id?: string; email?: string | null; displayName?: string | null } | null;
  receiptNumber?: string | null;
  mpesaReceiptNumber?: string | null;
  checkoutRequestId?: string | null;
  status: string;
  createdAt: string;
  confirmedAt?: string | null;
}

export interface AdminSyncBatch {
  id: string;
  batchId?: string | null;
  userId?: string | null;
  deviceId?: string | null;
  status?: string | null;
  outcome?: string | null;
  totalItems?: number | null;
  processedItems?: number | null;
  successfulItems?: number | null;
  failedItems?: number | null;
  currentStage?: string | null;
  startedAt?: string | null;
  updatedAt?: string | null;
  completedAt?: string | null;
  acceptedCount?: number | null;
  rejectedCount?: number | null;
  receivedAt?: string | null;
  processedAt?: string | null;
}

export interface AdminAuditLog {
  id: string;
  action: string;
  adminId?: string | null;
  admin?: { email?: string | null } | null;
  resource: string;
  targetId?: string | null;
  ipAddress?: string | null;
  createdAt: string;
}

export interface AdminSession {
  id: string;
  createdAt: string;
  expiresAt?: string | null;
  lastUsedAt?: string | null;
  userAgent?: string | null;
  ipAddress?: string | null;
  revokedAt?: string | null;
}

export interface AdminAccount {
  id: string;
  email: string;
  name?: string | null;
  role?: string | null;
  createdAt?: string | null;
}

export interface AdminActivity {
  id: string;
  type?: string | null;
  title?: string | null;
  description?: string | null;
  createdAt: string;
  userId?: string | null;
  userPhone?: string | null;
  reason?: string | null;
  outcome?: string | null;
  status?: string | null;
  timestamp?: string | null;
}

export interface AdminDashboardStats {
  users: {
    total: number;
    activeToday: number;
    suspended: number;
    newPast7Days?: number;
  };
  tasks: { total: number; completedToday: number; activeToday?: number };
  restrictions: { total: number; today: number; overridesToday?: number };
  payments: {
    totalAmountKes: number;
    count: number;
    overridesTodayCount: number;
  };
  sync: {
    activeSyncedDevices: number;
    totalProcessedMutations: number;
    totalBatchLogs: number;
    recentFailures: number;
  };
  recentActivity: AdminActivity[];
  trends: {
    taskCreations14Days: { date: string; count: number }[];
    restrictions14Days: { date: string; count: number }[];
  };
}

export interface AdminUserDetail extends AdminUserSummary {
  tasks: AdminTask[];
  restrictionEvents: AdminRestriction[];
  paymentTransactions: AdminPayment[];
  recentTasks?: AdminTask[];
  recentRestrictions?: AdminRestriction[];
  recentPayments?: AdminPayment[];
  recentCompletions?: Array<Record<string, unknown>>;
  scheduleTemplatesCount?: number;
  scheduleOccurrencesCount?: number;
  overridesCount?: number;
  syncBatchesCount?: number;
}

export function getErrorMessage(error: unknown, fallback: string): string {
  return error instanceof Error ? error.message : fallback;
}
