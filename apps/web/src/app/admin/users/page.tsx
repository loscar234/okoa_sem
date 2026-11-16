"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  Users,
  Search,
  RefreshCw,
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  Shield,
  Smartphone,
  Eye,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminMeta, AdminUserSummary } from "@/lib/admin-types";

export default function AdminUsersPage() {
  const [users, setUsers] = useState<AdminUserSummary[]>([]);
  const [meta, setMeta] = useState<AdminMeta>({
    total: 0,
    page: 1,
    limit: 15,
    totalPages: 1,
  });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Filters
  const [search, setSearch] = useState("");
  const [status, setStatus] = useState("");
  const [role, setRole] = useState("");
  const [page, setPage] = useState(1);

  const fetchUsers = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getUsers({
        page,
        limit: 15,
        search: search.trim() || undefined,
        status: status || undefined,
        role: role || undefined,
      });
      setUsers(res.users);
      setMeta(res.meta);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to retrieve user directory"));
    } finally {
      setLoading(false);
    }
  }, [page, search, status, role]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchUsers();
    });
  }, [fetchUsers]);

  useEffect(() => {
    const hasActiveSync = users.some(
      (user) => user.activeSyncStatus === "IN_PROGRESS",
    );
    if (!hasActiveSync) return;

    const interval = window.setInterval(() => {
      void fetchUsers();
    }, 3000);
    return () => window.clearInterval(interval);
  }, [fetchUsers, users]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    fetchUsers();
  };

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-white">
            User Directory
          </h1>
          <p className="text-xs text-slate-400 mt-1">
            Student accounts, enrollment status, device synchronization
            telemetry.
          </p>
        </div>
        <button
          onClick={fetchUsers}
          disabled={loading}
          className="inline-flex items-center gap-2 px-3.5 py-2 rounded-xl bg-slate-800/80 hover:bg-slate-700 text-slate-300 hover:text-white border border-slate-700/80 text-xs font-medium transition-colors"
        >
          <RefreshCw
            className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
          />
          <span>Refresh</span>
        </button>
      </div>

      {/* Filter and Search Bar */}
      <div className="p-4 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col md:flex-row gap-4 justify-between items-stretch md:items-center">
        <form
          onSubmit={handleSearchSubmit}
          className="relative flex-1 max-w-md"
        >
          <Search className="absolute left-3.5 top-2.5 h-4 w-4 text-slate-500" />
          <input
            type="text"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            placeholder="Search phone number, ID, or university..."
            className="w-full pl-10 pr-4 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-100 placeholder-slate-600 focus:outline-hidden focus:border-emerald-500/60"
          />
        </form>

        <div className="flex flex-wrap items-center gap-3">
          <select
            value={status}
            onChange={(e) => {
              setStatus(e.target.value);
              setPage(1);
            }}
            className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-300 focus:outline-hidden focus:border-emerald-500/60"
          >
            <option value="">All Statuses</option>
            <option value="ACTIVE">ACTIVE</option>
            <option value="SUSPENDED">SUSPENDED</option>
          </select>

          <select
            value={role}
            onChange={(e) => {
              setRole(e.target.value);
              setPage(1);
            }}
            className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-300 focus:outline-hidden focus:border-emerald-500/60"
          >
            <option value="">All Roles</option>
            <option value="STUDENT">STUDENT</option>
            <option value="ADMIN">ADMIN</option>
          </select>
        </div>
      </div>

      {error && (
        <div className="p-4 rounded-xl bg-rose-500/10 border border-rose-500/25 flex items-center gap-3 text-xs text-rose-300">
          <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
          <span className="flex-1">{error}</span>
          <button
            type="button"
            onClick={fetchUsers}
            className="rounded-lg border border-rose-400/30 px-2.5 py-1.5 text-rose-200 hover:bg-rose-400/10"
          >
            Retry
          </button>
        </div>
      )}

      {/* Users Table */}
      <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800 bg-[#0C0E14] text-slate-400 font-medium">
                <th className="py-3 px-4">User</th>
                <th className="py-3 px-4">Role</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4">Sync Telemetry</th>
                <th className="py-3 px-4">Registered</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/60">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-12 text-center text-slate-500">
                    <RefreshCw className="h-6 w-6 animate-spin text-emerald-400 mx-auto mb-2" />
                    <span>Loading directory...</span>
                  </td>
                </tr>
              ) : users.length > 0 ? (
                users.map((u: AdminUserSummary) => (
                  <tr
                    key={u.id}
                    className="hover:bg-slate-800/30 transition-colors"
                  >
                    <td className="py-3.5 px-4">
                      <div className="flex items-center gap-3">
                        <div className="h-8 w-8 rounded-full bg-slate-800 border border-slate-700 flex items-center justify-center text-slate-300 font-semibold">
                          {u.email ? u.email.slice(0, 2).toUpperCase() : "U"}
                        </div>
                        <div>
                          <div className="font-semibold text-slate-200">
                            {u.displayName || u.email || "Unnamed User"}
                          </div>
                          <div className="text-[11px] text-slate-500 font-mono">
                            {u.id.slice(0, 13)}...
                          </div>
                        </div>
                      </div>
                    </td>
                    <td className="py-3.5 px-4">
                      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-semibold bg-slate-800 text-slate-300 border border-slate-700">
                        <Shield className="h-3 w-3 text-slate-400" />
                        <span>{u.role || "STUDENT"}</span>
                      </span>
                    </td>
                    <td className="py-3.5 px-4">
                      <span
                        className={`inline-flex items-center px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                          u.status === "ACTIVE"
                            ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                            : "bg-rose-500/10 text-rose-400 border border-rose-500/20"
                        }`}
                      >
                        {u.status || "ACTIVE"}
                      </span>
                    </td>
                    <td className="py-3.5 px-4">
                      <div className="flex flex-col gap-0.5">
                        <div className="flex items-center gap-1.5">
                          <Smartphone className="h-3 w-3 text-slate-500" />
                          <span
                            className={`font-semibold text-[11px] ${
                              u.activeSyncStatus === "IN_PROGRESS"
                                ? "text-sky-400"
                                : u.activeSyncStatus === "PARTIAL_SUCCESS" ||
                                    u.lastSyncStatus === "PARTIAL"
                                  ? "text-amber-400"
                                  : u.activeSyncStatus === "FAILED" ||
                                      u.lastSyncStatus === "FAILED"
                                    ? "text-rose-400"
                                    : u.lastSyncStatus === "SUCCESS"
                                ? "text-emerald-400"
                                : "text-slate-400"
                            }`}
                          >
                            {u.activeSyncStatus === "IN_PROGRESS"
                              ? "SYNCING"
                              : u.activeSyncStatus || u.lastSyncStatus || "IDLE"}
                          </span>
                          {u.activeSyncStatus === "IN_PROGRESS" && (
                            <>
                              <span className="text-[10px] text-sky-300">
                                {Math.min(
                                  100,
                                  Math.round(
                                    ((u.activeSyncProcessedItems ?? 0) /
                                      Math.max(1, u.activeSyncTotalItems ?? 0)) *
                                      100,
                                  ),
                                )}%
                              </span>
                              <div className="mt-1 h-1.5 w-28 overflow-hidden rounded-full bg-slate-800">
                                <div
                                  className="h-full rounded-full bg-sky-400 transition-[width] duration-300"
                                  style={{
                                    width: `${Math.min(
                                      100,
                                      Math.round(
                                        ((u.activeSyncProcessedItems ?? 0) /
                                          Math.max(1, u.activeSyncTotalItems ?? 0)) *
                                          100,
                                      ),
                                    )}%`,
                                  }}
                                />
                              </div>
                            </>
                          )}
                          {(u.lastReportedPendingCount ?? 0) > 0 && (
                            <span className="text-[10px] bg-amber-500/15 text-amber-400 px-1 rounded-sm">
                              {u.lastReportedPendingCount} pending
                            </span>
                          )}
                        </div>
                        <span className="text-[10px] text-slate-500">
                          {u.activeSyncStatus === "IN_PROGRESS"
                            ? `${u.activeSyncProcessedItems ?? 0} of ${u.activeSyncTotalItems ?? 0} processed${u.activeSyncStage ? ` · ${u.activeSyncStage}` : ""}`
                            : u.lastSyncSuccessAt
                            ? `Last sync: ${new Date(
                                u.lastSyncSuccessAt,
                              ).toLocaleDateString()}`
                            : "Never synced"}
                        </span>
                      </div>
                    </td>
                    <td className="py-3.5 px-4 text-slate-400">
                      {new Date(u.createdAt).toLocaleDateString()}
                    </td>
                    <td className="py-3.5 px-4 text-right">
                      <Link
                        href={`/admin/users/${u.id}`}
                        className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-300 hover:text-white transition-colors text-xs font-medium"
                      >
                        <Eye className="h-3.5 w-3.5 text-emerald-400" />
                        <span>Inspect Profile</span>
                      </Link>
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-slate-500">
                    No users matching criteria found.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>

        {/* Pagination Bar */}
        <div className="p-4 border-t border-slate-800 bg-[#0C0E14] flex items-center justify-between text-xs text-slate-400">
          <div>
            Showing{" "}
            <span className="font-semibold text-white">{users.length}</span> of{" "}
            <span className="font-semibold text-white">{meta.total}</span> users
          </div>
          <div className="flex items-center gap-2">
            <button
              onClick={() => setPage((p) => Math.max(1, p - 1))}
              disabled={page <= 1}
              className="p-1.5 rounded-lg border border-slate-800 bg-[#090A0F] text-slate-300 disabled:opacity-40 hover:bg-slate-800"
            >
              <ChevronLeft className="h-4 w-4" />
            </button>
            <span className="px-2 font-medium text-slate-300">
              Page {page} of {meta.totalPages || 1}
            </span>
            <button
              onClick={() =>
                setPage((p) => Math.min(meta.totalPages || 1, p + 1))
              }
              disabled={page >= (meta.totalPages || 1)}
              className="p-1.5 rounded-lg border border-slate-800 bg-[#090A0F] text-slate-300 disabled:opacity-40 hover:bg-slate-800"
            >
              <ChevronRight className="h-4 w-4" />
            </button>
          </div>
        </div>
      </div>
    </div>
  );
}
