"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  Users,
  CheckSquare,
  ShieldAlert,
  CreditCard,
  RefreshCw,
  TrendingUp,
  Activity,
  AlertCircle,
  Database,
  ArrowUpRight,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminDashboardStats, AdminActivity } from "@/lib/admin-types";

export default function AdminDashboardPage() {
  const [stats, setStats] = useState<AdminDashboardStats | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchStats = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const data = await adminApi.getDashboardStats();
      setStats(data);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load dashboard metrics"));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchStats();
    });
  }, [fetchStats]);

  if (loading && !stats) {
    return (
      <div className="flex flex-col items-center justify-center py-24 gap-3 text-slate-400">
        <RefreshCw className="h-8 w-8 animate-spin text-emerald-400" />
        <p className="text-sm">Loading executive dashboard...</p>
      </div>
    );
  }

  if (error && !stats) {
    return (
      <div className="p-6 rounded-2xl bg-rose-500/10 border border-rose-500/25 flex flex-col items-center text-center gap-3 max-w-md mx-auto my-12">
        <AlertCircle className="h-8 w-8 text-rose-400" />
        <p className="text-sm text-rose-300 font-medium">{error}</p>
        <button
          onClick={fetchStats}
          className="px-4 py-2 bg-slate-800 hover:bg-slate-700 text-slate-200 rounded-lg text-xs font-semibold"
        >
          Retry Connection
        </button>
      </div>
    );
  }

  const { users, tasks, restrictions, payments, sync, recentActivity, trends } =
    stats || {
      users: { total: 0, activeToday: 0, suspended: 0 },
      tasks: { total: 0, completedToday: 0 },
      restrictions: { total: 0, today: 0 },
      payments: { totalAmountKes: 0, count: 0, overridesTodayCount: 0 },
      sync: {
        activeSyncedDevices: 0,
        totalProcessedMutations: 0,
        totalBatchLogs: 0,
        recentFailures: 0,
      },
      recentActivity: [],
      trends: { taskCreations14Days: [], restrictions14Days: [] },
    };

  return (
    <div className="space-y-8 max-w-7xl mx-auto">
      {/* Top Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-white">
            System Executive Dashboard
          </h1>
          <p className="text-xs text-slate-400 mt-1">
            Real-time telemetry, enforcement compliance, and Daraja financial
            ledger.
          </p>
        </div>
        <button
          onClick={fetchStats}
          disabled={loading}
          className="inline-flex items-center gap-2 px-3.5 py-2 rounded-xl bg-slate-800/80 hover:bg-slate-700 text-slate-300 hover:text-white border border-slate-700/80 text-xs font-medium transition-colors"
        >
          <RefreshCw
            className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
          />
          <span>Refresh Telemetry</span>
        </button>
      </div>

      {/* Primary Stat Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        {/* Users Card */}
        <div className="p-5 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col justify-between shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-400">
              Total Users
            </span>
            <div className="p-2 rounded-xl bg-blue-500/10 text-blue-400 border border-blue-500/20">
              <Users className="h-4 w-4" />
            </div>
          </div>
          <div className="mt-4">
            <div className="text-3xl font-bold text-white tracking-tight">
              {users.total}
            </div>
            <div className="flex items-center gap-2 mt-2 text-xs">
              <span className="text-emerald-400 font-medium">
                {users.activeToday} active today
              </span>
              {users.suspended > 0 && (
                <span className="text-rose-400 font-medium">
                  • {users.suspended} suspended
                </span>
              )}
            </div>
          </div>
        </div>

        {/* Tasks Card */}
        <div className="p-5 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col justify-between shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-400">
              Total Tasks
            </span>
            <div className="p-2 rounded-xl bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
              <CheckSquare className="h-4 w-4" />
            </div>
          </div>
          <div className="mt-4">
            <div className="text-3xl font-bold text-white tracking-tight">
              {tasks.total}
            </div>
            <div className="mt-2 text-xs text-slate-400">
              <span className="text-emerald-400 font-medium">
                {tasks.completedToday} completed today
              </span>
            </div>
          </div>
        </div>

        {/* Restrictions Card */}
        <div className="p-5 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col justify-between shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-400">
              Restriction Events
            </span>
            <div className="p-2 rounded-xl bg-amber-500/10 text-amber-400 border border-amber-500/20">
              <ShieldAlert className="h-4 w-4" />
            </div>
          </div>
          <div className="mt-4">
            <div className="text-3xl font-bold text-white tracking-tight">
              {restrictions.total}
            </div>
            <div className="mt-2 text-xs text-slate-400">
              <span className="text-amber-400 font-medium">
                {restrictions.today} recorded today
              </span>
            </div>
          </div>
        </div>

        {/* Payments Card */}
        <div className="p-5 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col justify-between shadow-xs">
          <div className="flex items-center justify-between">
            <span className="text-xs font-medium text-slate-400">
              Override Revenue
            </span>
            <div className="p-2 rounded-xl bg-purple-500/10 text-purple-400 border border-purple-500/20">
              <CreditCard className="h-4 w-4" />
            </div>
          </div>
          <div className="mt-4">
            <div className="text-3xl font-bold text-white tracking-tight">
              KES {payments.totalAmountKes.toLocaleString()}
            </div>
            <div className="mt-2 text-xs text-slate-400">
              <span className="text-purple-400 font-medium">
                {payments.count} verified overrides (KES 20 ea)
              </span>
            </div>
          </div>
        </div>
      </div>

      {/* Sync Health & Telemetry Strip */}
      <div className="p-4 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col sm:flex-row items-center justify-between gap-4">
        <div className="flex items-center gap-3">
          <div className="p-2.5 rounded-xl bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
            <Database className="h-5 w-5" />
          </div>
          <div>
            <div className="text-sm font-semibold text-slate-200">
              Offline-to-Online Sync Pipeline
            </div>
            <div className="text-xs text-slate-400">
              Durable mutation outbox with backend idempotency and partial batch
              safety.
            </div>
          </div>
        </div>
        <div className="flex items-center gap-6 text-xs">
          <div>
            <span className="text-slate-400">Active Sync Devices: </span>
            <span className="font-semibold text-white">
              {sync.activeSyncedDevices}
            </span>
          </div>
          <div>
            <span className="text-slate-400">Processed Mutations: </span>
            <span className="font-semibold text-emerald-400">
              {sync.totalProcessedMutations}
            </span>
          </div>
          <div>
            <span className="text-slate-400">Batches Logged: </span>
            <span className="font-semibold text-slate-200">
              {sync.totalBatchLogs}
            </span>
          </div>
        </div>
      </div>

      {/* 14-Day Activity Trends (SVG Chart) */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <TrendingUp className="h-4 w-4 text-emerald-400" />
            <h2 className="text-sm font-semibold text-white">
              14-Day Activity & Enforcement Trends
            </h2>
          </div>
          <div className="flex items-center gap-4 text-xs">
            <div className="flex items-center gap-1.5">
              <div className="h-2.5 w-2.5 rounded-full bg-emerald-500" />
              <span className="text-slate-400">Tasks Created</span>
            </div>
            <div className="flex items-center gap-1.5">
              <div className="h-2.5 w-2.5 rounded-full bg-amber-500" />
              <span className="text-slate-400">Restrictions Triggered</span>
            </div>
          </div>
        </div>

        {/* SVG Sparkline/Bar Chart */}
        <div className="h-44 w-full pt-4">
          {trends.taskCreations14Days?.length > 0 ? (
            <div className="h-full flex items-end gap-2 px-2">
              {trends.taskCreations14Days.map(
                (item: { date: string; count: number }, idx: number) => {
                  const restCount =
                    trends.restrictions14Days?.[idx]?.count || 0;
                  const max = Math.max(
                    ...trends.taskCreations14Days.map(
                      (t: { count: number }) => t.count,
                    ),
                    ...trends.restrictions14Days.map(
                      (r: { count: number }) => r.count,
                    ),
                    1,
                  );
                  const taskH = Math.max(
                    6,
                    Math.round((item.count / max) * 100),
                  );
                  const restH = Math.max(
                    6,
                    Math.round((restCount / max) * 100),
                  );

                  return (
                    <div
                      key={item.date}
                      className="flex-1 flex flex-col items-center gap-1 group relative h-full justify-end"
                    >
                      <div className="w-full flex items-end justify-center gap-1 h-32">
                        <div
                          style={{ height: `${taskH}%` }}
                          className="w-1/2 max-w-[12px] bg-emerald-500/70 hover:bg-emerald-400 rounded-t-sm transition-all"
                          title={`Tasks: ${item.count}`}
                        />
                        <div
                          style={{ height: `${restH}%` }}
                          className="w-1/2 max-w-[12px] bg-amber-500/70 hover:bg-amber-400 rounded-t-sm transition-all"
                          title={`Restrictions: ${restCount}`}
                        />
                      </div>
                      <span className="text-[10px] text-slate-500 group-hover:text-slate-300">
                        {item.date.slice(5)}
                      </span>
                    </div>
                  );
                },
              )}
            </div>
          ) : (
            <div className="h-full flex items-center justify-center text-xs text-slate-500">
              No trend data recorded yet in telemetry windows.
            </div>
          )}
        </div>
      </div>

      {/* Recent Activity Table */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
        <div className="flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Activity className="h-4 w-4 text-emerald-400" />
            <h2 className="text-sm font-semibold text-white">
              Recent Platform Activity
            </h2>
          </div>
          <Link
            href="/admin/restrictions"
            className="text-xs text-emerald-400 hover:text-emerald-300 flex items-center gap-1 font-medium"
          >
            <span>View All Restrictions</span>
            <ArrowUpRight className="h-3.5 w-3.5" />
          </Link>
        </div>

        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800 text-slate-400 font-medium">
                <th className="pb-3 px-3">Type</th>
                <th className="pb-3 px-3">User</th>
                <th className="pb-3 px-3">Details</th>
                <th className="pb-3 px-3">Status / Outcome</th>
                <th className="pb-3 px-3 text-right">Timestamp</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/60">
              {recentActivity.length > 0 ? (
                recentActivity.map((act: AdminActivity) => (
                  <tr
                    key={act.id}
                    className="hover:bg-slate-800/30 transition-colors"
                  >
                    <td className="py-3 px-3 font-medium text-slate-300">
                      {act.type}
                    </td>
                    <td className="py-3 px-3 text-slate-400">
                      {act.userPhone || act.userId || "—"}
                    </td>
                    <td className="py-3 px-3 text-slate-300 max-w-xs truncate">
                      {act.title || act.reason || "—"}
                    </td>
                    <td className="py-3 px-3">
                      <span
                        className={`inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                          act.outcome === "ACTIVATED"
                            ? "bg-amber-500/10 text-amber-400 border border-amber-500/20"
                            : act.outcome === "RELEASED"
                              ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                              : act.outcome === "OVERRIDDEN"
                                ? "bg-purple-500/10 text-purple-400 border border-purple-500/20"
                                : "bg-slate-800 text-slate-300"
                        }`}
                      >
                        {act.outcome || act.status || "COMPLETED"}
                      </span>
                    </td>
                    <td className="py-3 px-3 text-right text-slate-500">
                      {new Date(
                        act.timestamp ?? act.createdAt,
                      ).toLocaleTimeString([], {
                        hour: "2-digit",
                        minute: "2-digit",
                        second: "2-digit",
                      })}
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={5} className="py-8 text-center text-slate-500">
                    No recent activity recorded today.
                  </td>
                </tr>
              )}
            </tbody>
          </table>
        </div>
      </div>
    </div>
  );
}
