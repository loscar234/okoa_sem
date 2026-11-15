/**
 * OKOA SEM Admin Portal — Secure API Client
 *
 * Implements:
 * - Credentials included for HttpOnly cookie session management
 * - Automatic double-submit CSRF token attachment on mutating requests
 * - Automatic transparent 401 session refresh retry
 * - Zero client storage of tokens (no localStorage/sessionStorage)
 */

import type {
  AdminAccount,
  AdminActivity,
  AdminAuditLog,
  AdminDashboardStats,
  AdminMeta,
  AdminPayment,
  AdminRestriction,
  AdminSession,
  AdminSyncBatch,
  AdminTask,
  AdminUserDetail,
  AdminUserSummary,
} from "./admin-types";

const API_BASE_URL =
  process.env.NEXT_PUBLIC_API_URL?.trim() || "http://localhost:3000";

export class AdminApiError extends Error {
  constructor(
    public status: number,
    message: string,
    public details?: unknown,
  ) {
    super(message);
    this.name = "AdminApiError";
  }
}

function getCookie(name: string): string | null {
  if (typeof document === "undefined") return null;
  const match = document.cookie.match(
    new RegExp("(^|;\\s*)(" + name + ")=([^;]*)"),
  );
  return match ? decodeURIComponent(match[3]) : null;
}

export function getCsrfToken(): string | null {
  return getCookie("okoa_admin_csrf");
}

let isRefreshing = false;
let refreshSubscribers: ((success: boolean) => void)[] = [];

function subscribeTokenRefresh(cb: (success: boolean) => void) {
  refreshSubscribers.push(cb);
}

function onRefreshed(success: boolean) {
  refreshSubscribers.forEach((cb) => cb(success));
  refreshSubscribers = [];
}

interface NormalizedAdminPage<T> {
  items: T[];
  meta: AdminMeta;
}

/** Normalize the backend `{ data, total, page, limit, totalPages }` envelope. */
export function normalizeAdminPage<T>(payload: unknown): NormalizedAdminPage<T> {
  if (typeof payload !== "object" || payload === null) {
    throw new AdminApiError(502, "The server returned an invalid list response.");
  }

  const record = payload as Record<string, unknown>;
  const rawItems = record.data ?? record.items;
  if (!Array.isArray(rawItems)) {
    throw new AdminApiError(502, "The server returned an invalid list response.");
  }

  const total = typeof record.total === "number" ? record.total : rawItems.length;
  const page = typeof record.page === "number" ? record.page : 1;
  const limit = typeof record.limit === "number" ? record.limit : rawItems.length || 1;
  const totalPages =
    typeof record.totalPages === "number"
      ? record.totalPages
      : Math.ceil(total / Math.max(1, limit));

  return {
    items: rawItems as T[],
    meta: { total, page, limit, totalPages: Math.max(1, totalPages) },
  };
}

export async function adminFetch<T = unknown>(
  endpoint: string,
  options: RequestInit = {},
  isRetry = false,
): Promise<T> {
  const url = endpoint.startsWith("http")
    ? endpoint
    : `${API_BASE_URL}${endpoint.startsWith("/") ? "" : "/"}${endpoint}`;

  const headers = new Headers(options.headers || {});
  headers.set("Accept", "application/json");

  const method = (options.method || "GET").toUpperCase();
  if (["POST", "PUT", "PATCH", "DELETE"].includes(method)) {
    if (!headers.has("Content-Type") && !(options.body instanceof FormData)) {
      headers.set("Content-Type", "application/json");
    }
    const csrfToken = getCsrfToken();
    if (csrfToken) {
      headers.set("x-csrf-token", csrfToken);
    }
  }

  const response = await fetch(url, {
    ...options,
    headers,
    credentials: "include",
  });

  if (
    response.status === 401 &&
    !isRetry &&
    !endpoint.includes("/auth/admin/login") &&
    !endpoint.includes("/admin/auth/login")
  ) {
    if (
      endpoint.includes("/auth/admin/refresh") ||
      endpoint.includes("/admin/auth/refresh")
    ) {
      throw new AdminApiError(401, "Session expired. Please sign in again.");
    }

    if (!isRefreshing) {
      isRefreshing = true;
      try {
        const refreshRes = await fetch(`${API_BASE_URL}/auth/admin/refresh`, {
          method: "POST",
          credentials: "include",
          headers: {
            "x-csrf-token": getCsrfToken() || "",
          },
        });
        isRefreshing = false;
        if (refreshRes.ok) {
          onRefreshed(true);
        } else {
          onRefreshed(false);
          throw new AdminApiError(
            401,
            "Session expired. Please sign in again.",
          );
        }
      } catch {
        isRefreshing = false;
        onRefreshed(false);
        throw new AdminApiError(401, "Session expired. Please sign in again.");
      }
    } else {
      const refreshed = await new Promise<boolean>((resolve) => {
        subscribeTokenRefresh(resolve);
      });
      if (!refreshed) {
        throw new AdminApiError(401, "Session expired. Please sign in again.");
      }
    }

    return adminFetch<T>(endpoint, options, true);
  }

  if (!response.ok) {
    let errorData: { message?: unknown; [key: string]: unknown } = {};
    try {
      errorData = await response.json();
    } catch {
      errorData = { message: response.statusText };
    }
    throw new AdminApiError(
      response.status,
      typeof errorData.message === "string"
        ? errorData.message
        : `Request failed with status ${response.status}`,
      errorData,
    );
  }

  // Handle empty or 204 responses
  if (response.status === 204) {
    return {} as T;
  }

  const contentType = response.headers.get("content-type") || "";
  if (contentType.includes("application/json")) {
    return response.json();
  }

  return response.text() as unknown as T;
}

export async function adminFetchBlob(
  endpoint: string,
  isRetry = false,
): Promise<Blob> {
  const url = endpoint.startsWith("http")
    ? endpoint
    : `${API_BASE_URL}${endpoint.startsWith("/") ? "" : "/"}${endpoint}`;
  const response = await fetch(url, {
    credentials: "include",
    headers: {
      Accept:
        "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
    },
  });

  if (response.status === 401 && !isRetry) {
    await adminFetch("/auth/admin/refresh", { method: "POST" });
    return adminFetchBlob(endpoint, true);
  }
  if (!response.ok) {
    throw new AdminApiError(response.status, "Unable to download the report.");
  }
  return response.blob();
}

// ---------------- Admin Domain API Services ----------------

export const adminApi = {
  // Auth
  async login(credentials: { email: string; password: string }) {
    return adminFetch<{ admin: AdminAccount }>("/auth/admin/login", {
      method: "POST",
      body: JSON.stringify(credentials),
    });
  },

  async logout() {
    return adminFetch("/auth/admin/logout", {
      method: "POST",
    });
  },

  async getMe() {
    return adminFetch<{ admin: AdminAccount }>("/auth/admin/me");
  },

  async getSessions() {
    return adminFetch<{ sessions: AdminSession[] }>("/auth/admin/sessions");
  },

  async revokeSession(sessionId: string) {
    return adminFetch(`/auth/admin/sessions/${sessionId}`, {
      method: "DELETE",
    });
  },

  // Dashboard
  async getDashboardStats() {
    return adminFetch<AdminDashboardStats>("/admin/dashboard/stats");
  },

  // Users Directory
  async getUsers(params?: {
    page?: number;
    limit?: number;
    search?: string;
    status?: string;
    role?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.search) query.set("q", params.search);
    if (params?.status) query.set("status", params.status);
    if (params?.role) query.set("role", params.role);
    const payload = await adminFetch<unknown>(`/admin/users?${query.toString()}`);
    const page = normalizeAdminPage<AdminUserSummary>(payload);
    return { users: page.items, meta: page.meta };
  },

  async getUser(id: string) {
    return adminFetch<{ user: AdminUserDetail }>(`/admin/users/${id}`);
  },

  async updateUserStatus(
    id: string,
    status: "ACTIVE" | "SUSPENDED",
    reason?: string,
  ) {
    return adminFetch<{ user: AdminUserDetail }>(`/admin/users/${id}/status`, {
      method: "PATCH",
      body: JSON.stringify({ status, reason }),
    });
  },

  // Tasks Inspector
  async getTasks(params?: {
    page?: number;
    limit?: number;
    status?: string;
    userId?: string;
    search?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.status) query.set("status", params.status);
    if (params?.userId) query.set("userId", params.userId);
    if (params?.search) query.set("q", params.search);
    const payload = await adminFetch<unknown>(`/admin/tasks?${query.toString()}`);
    const page = normalizeAdminPage<AdminTask>(payload);
    return { tasks: page.items, meta: page.meta };
  },

  async getTask(id: string) {
    return adminFetch<{ task: AdminTask }>(`/admin/tasks/${id}`);
  },

  // Restrictions Inspector
  async getRestrictions(params?: {
    page?: number;
    limit?: number;
    userId?: string;
    eventType?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.userId) query.set("userId", params.userId);
    if (params?.eventType) query.set("eventType", params.eventType);
    const payload = await adminFetch<unknown>(
      `/admin/restrictions?${query.toString()}`,
    );
    const page = normalizeAdminPage<AdminRestriction>(payload);
    return { restrictions: page.items, meta: page.meta };
  },

  // Payments & Overrides
  async getPayments(params?: {
    page?: number;
    limit?: number;
    userId?: string;
    status?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.userId) query.set("userId", params.userId);
    if (params?.status) query.set("status", params.status);
    const payload = await adminFetch<unknown>(`/admin/payments?${query.toString()}`);
    const page = normalizeAdminPage<AdminPayment>(payload);
    return { payments: page.items, meta: page.meta };
  },

  // Sync Telemetry
  async getSyncTelemetry(params?: {
    page?: number;
    limit?: number;
    userId?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.userId) query.set("userId", params.userId);
    const payload = await adminFetch<unknown>(
      `/admin/sync/batches?${query.toString()}`,
    );
    const page = normalizeAdminPage<AdminSyncBatch>(payload);
    return { batches: page.items, meta: page.meta };
  },

  // Audit Logs
  async getAuditLogs(params?: {
    page?: number;
    limit?: number;
    adminId?: string;
    action?: string;
  }) {
    const query = new URLSearchParams();
    if (params?.page) query.set("page", params.page.toString());
    if (params?.limit) query.set("limit", params.limit.toString());
    if (params?.adminId) query.set("adminId", params.adminId);
    if (params?.action) query.set("action", params.action);
    const payload = await adminFetch<unknown>(
      `/admin/audit-logs?${query.toString()}`,
    );
    const page = normalizeAdminPage<AdminAuditLog>(payload);
    return { logs: page.items, meta: page.meta };
  },

  // Reports
  getExportUrl(params: {
    type: string;
    startDate?: string;
    endDate?: string;
  }): string {
    const query = new URLSearchParams();
    query.set("type", params.type);
    if (params.startDate) query.set("dateFrom", params.startDate);
    if (params.endDate) query.set("dateTo", params.endDate);
    return `${API_BASE_URL}/admin/reports/export?${query.toString()}`;
  },
};
