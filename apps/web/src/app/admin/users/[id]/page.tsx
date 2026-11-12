"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import { useParams, useRouter } from "next/navigation";
import {
  ChevronLeft,
  Users,
  ShieldAlert,
  CheckSquare,
  CreditCard,
  RefreshCw,
  AlertCircle,
  Database,
  Lock,
  Unlock,
  Clock,
  Smartphone,
  Calendar,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type {
  AdminTask,
  AdminPayment,
  AdminRestriction,
  AdminUserDetail,
} from "@/lib/admin-types";

export default function AdminUserProfilePage() {
  const params = useParams();
  const router = useRouter();
  const userId = params?.id as string;

  const [user, setUser] = useState<AdminUserDetail | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);
  const [activeTab, setActiveTab] = useState<
    "account" | "tasks" | "restrictions" | "payments" | "sync"
  >("account");

  // Status Modal
  const [statusModalOpen, setStatusModalOpen] = useState(false);
  const [suspensionReason, setSuspensionReason] = useState("");
  const [statusSubmitting, setStatusSubmitting] = useState(false);

  const fetchUser = useCallback(async () => {
    if (!userId) return;
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getUser(userId);
      setUser(res.user);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load user profile"));
    } finally {
      setLoading(false);
    }
  }, [userId]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchUser();
    });
  }, [fetchUser]);

  const handleStatusToggle = async () => {
    if (!user) return;
    const nextStatus = user.status === "ACTIVE" ? "SUSPENDED" : "ACTIVE";
    try {
      setStatusSubmitting(true);
      await adminApi.updateUserStatus(
        userId,
        nextStatus,
        nextStatus === "SUSPENDED" ? suspensionReason : undefined,
      );
      setStatusModalOpen(false);
      setSuspensionReason("");
      await fetchUser();
    } catch (err: unknown) {
      alert(getErrorMessage(err, "Failed to update account status"));
    } finally {
      setStatusSubmitting(false);
    }
  };

  if (loading && !user) {
    return (
      <div className="flex flex-col items-center justify-center py-24 gap-3 text-slate-400">
        <RefreshCw className="h-8 w-8 animate-spin text-emerald-400" />
        <p className="text-sm">Loading user profile telemetry...</p>
      </div>
    );
  }

  if (error || !user) {
    return (
      <div className="p-6 rounded-2xl bg-rose-500/10 border border-rose-500/25 max-w-md mx-auto my-12 text-center">
        <AlertCircle className="h-8 w-8 text-rose-400 mx-auto mb-3" />
        <p className="text-sm text-rose-300 font-medium">
          {error || "User not found"}
        </p>
        <Link
          href="/admin/users"
          className="inline-flex items-center gap-2 mt-4 px-4 py-2 rounded-xl bg-slate-800 text-slate-200 text-xs font-semibold"
        >
          <ChevronLeft className="h-4 w-4" />
          <span>Back to Users Directory</span>
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Navigation Breadcrumb */}
      <div className="flex items-center justify-between">
        <Link
          href="/admin/users"
          className="inline-flex items-center gap-1.5 text-xs text-slate-400 hover:text-white transition-colors"
        >
          <ChevronLeft className="h-4 w-4" />
          <span>Back to Users Directory</span>
        </Link>
        <div className="flex items-center gap-3">
          <button
            onClick={() => setStatusModalOpen(true)}
            className={`inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg text-xs font-semibold transition-colors ${
              user.status === "ACTIVE"
                ? "bg-rose-500/15 text-rose-400 border border-rose-500/30 hover:bg-rose-500/25"
                : "bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 hover:bg-emerald-500/25"
            }`}
          >
            {user.status === "ACTIVE" ? (
              <>
                <Lock className="h-3.5 w-3.5" />
                <span>Suspend Account</span>
              </>
            ) : (
              <>
                <Unlock className="h-3.5 w-3.5" />
                <span>Activate Account</span>
              </>
            )}
          </button>
        </div>
      </div>

      {/* Profile Header Card */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 shadow-xs flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div className="flex items-center gap-4">
          <div className="h-14 w-14 rounded-2xl bg-slate-800 border border-slate-700 flex items-center justify-center text-xl font-bold text-slate-200">
            {user.phoneNumber ? user.phoneNumber.slice(-2) : "U"}
          </div>
          <div>
            <div className="flex items-center gap-2.5">
              <h1 className="text-xl font-bold text-white tracking-tight">
                {user.phoneNumber || user.email || "Unnamed User"}
              </h1>
              <span
                className={`inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold ${
                  user.status === "ACTIVE"
                    ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                    : "bg-rose-500/10 text-rose-400 border border-rose-500/20"
                }`}
              >
                {user.status || "ACTIVE"}
              </span>
              <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-slate-800 text-slate-300 border border-slate-700">
                {user.role || "STUDENT"}
              </span>
            </div>
            <p className="text-xs text-slate-500 font-mono mt-1">
              User ID: {user.id}
            </p>
          </div>
        </div>

        <div className="flex items-center gap-4 text-xs text-slate-400 border-t sm:border-t-0 pt-3 sm:pt-0 border-slate-800">
          <div>
            <div className="text-slate-500 text-[10px] uppercase font-semibold">
              Tasks
            </div>
            <div className="font-bold text-white text-base">
              {user.tasks?.length || 0}
            </div>
          </div>
          <div className="h-8 w-px bg-slate-800" />
          <div>
            <div className="text-slate-500 text-[10px] uppercase font-semibold">
              Restrictions
            </div>
            <div className="font-bold text-amber-400 text-base">
              {user.restrictionEvents?.length || 0}
            </div>
          </div>
          <div className="h-8 w-px bg-slate-800" />
          <div>
            <div className="text-slate-500 text-[10px] uppercase font-semibold">
              Overrides
            </div>
            <div className="font-bold text-purple-400 text-base">
              {user.paymentTransactions?.length || 0}
            </div>
          </div>
        </div>
      </div>

      {/* Tabs Bar */}
      <div className="flex border-b border-slate-800/80 gap-6 text-xs font-semibold overflow-x-auto">
        {[
          { key: "account", label: "Account Info", icon: Users },
          { key: "tasks", label: "Tasks Inspector", icon: CheckSquare },
          {
            key: "restrictions",
            label: "Restriction History",
            icon: ShieldAlert,
          },
          { key: "payments", label: "Payments & Overrides", icon: CreditCard },
          { key: "sync", label: "Sync Health", icon: Database },
        ].map((tab) => {
          const Icon = tab.icon;
          const isActive = activeTab === tab.key;
          return (
            <button
              key={tab.key}
              onClick={() =>
                setActiveTab(
                  tab.key as
                    "account" | "tasks" | "restrictions" | "payments" | "sync",
                )
              }
              className={`flex items-center gap-2 py-3 border-b-2 transition-colors whitespace-nowrap ${
                isActive
                  ? "border-emerald-500 text-emerald-400"
                  : "border-transparent text-slate-400 hover:text-slate-200"
              }`}
            >
              <Icon className="h-4 w-4" />
              <span>{tab.label}</span>
            </button>
          );
        })}
      </div>

      {/* Tab 1: Account Information */}
      {activeTab === "account" && (
        <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-6">
          <h2 className="text-sm font-semibold text-white">
            Account Details & Security
          </h2>
          <div className="grid grid-cols-1 md:grid-cols-2 gap-6 text-xs">
            <div>
              <span className="text-slate-500 block">Registered At</span>
              <span className="text-slate-200 font-medium mt-1 block">
                {new Date(user.createdAt).toLocaleString()}
              </span>
            </div>
            <div>
              <span className="text-slate-500 block">
                Last Active / Updated
              </span>
              <span className="text-slate-200 font-medium mt-1 block">
                {new Date(user.updatedAt ?? user.createdAt).toLocaleString()}
              </span>
            </div>
            <div>
              <span className="text-slate-500 block">Last Login Timestamp</span>
              <span className="text-slate-200 font-medium mt-1 block">
                {user.lastLoginAt
                  ? new Date(user.lastLoginAt).toLocaleString()
                  : "Never"}
              </span>
            </div>
            <div>
              <span className="text-slate-500 block">
                Failed Login Attempts
              </span>
              <span className="text-slate-200 font-medium mt-1 block">
                {user.failedLoginAttempts || 0}
              </span>
            </div>
            <div>
              <span className="text-slate-500 block">
                Account Lockout Expiry
              </span>
              <span className="text-slate-200 font-medium mt-1 block">
                {user.lockedUntil
                  ? new Date(user.lockedUntil).toLocaleString()
                  : "None"}
              </span>
            </div>
            <div>
              <span className="text-slate-500 block">Account Status</span>
              <span className="text-slate-200 font-medium mt-1 block">
                {user.status || "ACTIVE"}
              </span>
            </div>
          </div>
        </div>
      )}

      {/* Tab 2: Tasks Inspector */}
      {activeTab === "tasks" && (
        <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
          <div className="p-4 border-b border-slate-800 bg-[#0C0E14] flex items-center justify-between">
            <h2 className="text-xs font-semibold text-white">
              User Tasks & Execution Windows
            </h2>
            <span className="text-xs text-slate-500">
              Total Tasks: {user.tasks?.length || 0}
            </span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-slate-800 text-slate-400 font-medium">
                  <th className="py-3 px-4">Title</th>
                  <th className="py-3 px-4">Scheduled Window</th>
                  <th className="py-3 px-4">Actual Execution Window</th>
                  <th className="py-3 px-4">Target Steps</th>
                  <th className="py-3 px-4">Status</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-800/60">
                {user.tasks?.length > 0 ? (
                  user.tasks.map((task: AdminTask) => (
                    <tr key={task.id} className="hover:bg-slate-800/30">
                      <td className="py-3.5 px-4 font-semibold text-slate-200">
                        {task.title}
                        {task.description && (
                          <p className="text-[11px] text-slate-400 font-normal">
                            {task.description}
                          </p>
                        )}
                      </td>
                      <td className="py-3.5 px-4 text-slate-400">
                        {task.startTime
                          ? `${task.startTime} (${task.durationMinutes} min)`
                          : "Unscheduled / Floating"}
                      </td>
                      <td className="py-3.5 px-4">
                        <div className="flex flex-col text-[11px]">
                          <span className="text-emerald-400">
                            Start:{" "}
                            {task.actualStartTime
                              ? new Date(
                                  task.actualStartTime,
                                ).toLocaleTimeString()
                              : "—"}
                          </span>
                          <span className="text-slate-400">
                            End:{" "}
                            {task.actualEndTime
                              ? new Date(
                                  task.actualEndTime,
                                ).toLocaleTimeString()
                              : "—"}
                          </span>
                        </div>
                      </td>
                      <td className="py-3.5 px-4 text-slate-300">
                        {task.targetSteps
                          ? `${task.targetSteps} steps`
                          : "None"}
                      </td>
                      <td className="py-3.5 px-4">
                        <span className="inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold bg-slate-800 text-slate-300">
                          {task.status || "PENDING"}
                        </span>
                      </td>
                    </tr>
                  ))
                ) : (
                  <tr>
                    <td colSpan={5} className="py-8 text-center text-slate-500">
                      No tasks created by this user yet.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Tab 3: Restriction History */}
      {activeTab === "restrictions" && (
        <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
          <div className="p-4 border-b border-slate-800 bg-[#0C0E14] flex items-center justify-between">
            <h2 className="text-xs font-semibold text-white">
              Enforcement & Restriction History
            </h2>
            <span className="text-xs text-slate-500">
              Total Events: {user.restrictionEvents?.length || 0}
            </span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-slate-800 text-slate-400 font-medium">
                  <th className="py-3 px-4">Event Type</th>
                  <th className="py-3 px-4">Outcome</th>
                  <th className="py-3 px-4">Reason</th>
                  <th className="py-3 px-4">Restricted Apps</th>
                  <th className="py-3 px-4 text-right">Timestamp</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-800/60">
                {user.restrictionEvents?.length > 0 ? (
                  user.restrictionEvents.map((ev: AdminRestriction) => (
                    <tr key={ev.id} className="hover:bg-slate-800/30">
                      <td className="py-3.5 px-4 font-semibold text-slate-200">
                        {ev.eventType}
                      </td>
                      <td className="py-3.5 px-4">
                        <span
                          className={`inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                            ev.outcome === "ACTIVATED"
                              ? "bg-amber-500/10 text-amber-400 border border-amber-500/20"
                              : ev.outcome === "RELEASED"
                                ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                                : "bg-purple-500/10 text-purple-400 border border-purple-500/20"
                          }`}
                        >
                          {ev.outcome}
                        </span>
                      </td>
                      <td className="py-3.5 px-4 text-slate-300">
                        {ev.reason || "Scheduled policy restriction"}
                      </td>
                      <td className="py-3.5 px-4 text-slate-400">
                        {ev.restrictedCount ?? 0} apps restricted
                      </td>
                      <td className="py-3.5 px-4 text-right text-slate-500">
                        {new Date(ev.occurredAt).toLocaleString()}
                      </td>
                    </tr>
                  ))
                ) : (
                  <tr>
                    <td colSpan={5} className="py-8 text-center text-slate-500">
                      No restriction events logged for this user.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Tab 4: Payments & Overrides */}
      {activeTab === "payments" && (
        <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
          <div className="p-4 border-b border-slate-800 bg-[#0C0E14] flex items-center justify-between">
            <h2 className="text-xs font-semibold text-white">
              Daraja Override Transactions (KES 20)
            </h2>
            <span className="text-xs text-slate-500">
              Total Overrides: {user.paymentTransactions?.length || 0}
            </span>
          </div>
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-slate-800 text-slate-400 font-medium">
                  <th className="py-3 px-4">Amount</th>
                  <th className="py-3 px-4">M-Pesa Receipt</th>
                  <th className="py-3 px-4">Status</th>
                  <th className="py-3 px-4">Initiated At</th>
                  <th className="py-3 px-4 text-right">Confirmed At</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-800/60">
                {user.paymentTransactions?.length > 0 ? (
                  user.paymentTransactions.map((tx: AdminPayment) => (
                    <tr key={tx.id} className="hover:bg-slate-800/30">
                      <td className="py-3.5 px-4 font-bold text-emerald-400">
                        KES {tx.amount}
                      </td>
                      <td className="py-3.5 px-4 font-mono text-slate-300">
                        {tx.receiptNumber ||
                          tx.checkoutRequestId?.slice(0, 16) ||
                          "—"}
                      </td>
                      <td className="py-3.5 px-4">
                        <span
                          className={`inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                            tx.status === "COMPLETED"
                              ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                              : tx.status === "FAILED"
                                ? "bg-rose-500/10 text-rose-400 border border-rose-500/20"
                                : "bg-amber-500/10 text-amber-400 border border-amber-500/20"
                          }`}
                        >
                          {tx.status}
                        </span>
                      </td>
                      <td className="py-3.5 px-4 text-slate-400">
                        {new Date(tx.createdAt).toLocaleString()}
                      </td>
                      <td className="py-3.5 px-4 text-right text-slate-500">
                        {tx.confirmedAt
                          ? new Date(tx.confirmedAt).toLocaleString()
                          : "Pending Confirmation"}
                      </td>
                    </tr>
                  ))
                ) : (
                  <tr>
                    <td colSpan={5} className="py-8 text-center text-slate-500">
                      No override payment transactions recorded.
                    </td>
                  </tr>
                )}
              </tbody>
            </table>
          </div>
        </div>
      )}

      {/* Tab 5: Sync Health */}
      {activeTab === "sync" && (
        <div className="space-y-6">
          <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80">
            <h2 className="text-sm font-semibold text-white mb-4">
              Device Sync Telemetry
            </h2>
            <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-4 text-xs">
              <div className="p-3.5 rounded-xl bg-[#090A0F] border border-slate-800">
                <span className="text-slate-500 block">
                  Reported Unsynced Count
                </span>
                <span className="text-lg font-bold text-amber-400 mt-1 block">
                  {user.lastReportedPendingCount ?? 0} mutations
                </span>
              </div>
              <div className="p-3.5 rounded-xl bg-[#090A0F] border border-slate-800">
                <span className="text-slate-500 block">Last Sync Status</span>
                <span
                  className={`text-lg font-bold mt-1 block ${
                    user.lastSyncStatus === "SUCCESS"
                      ? "text-emerald-400"
                      : "text-slate-300"
                  }`}
                >
                  {user.lastSyncStatus || "IDLE"}
                </span>
              </div>
              <div className="p-3.5 rounded-xl bg-[#090A0F] border border-slate-800">
                <span className="text-slate-500 block">Last Sync Attempt</span>
                <span className="text-xs font-medium text-slate-300 mt-1 block">
                  {user.lastSyncAttemptAt
                    ? new Date(user.lastSyncAttemptAt).toLocaleString()
                    : "None"}
                </span>
              </div>
              <div className="p-3.5 rounded-xl bg-[#090A0F] border border-slate-800">
                <span className="text-slate-500 block">Last Sync Success</span>
                <span className="text-xs font-medium text-slate-300 mt-1 block">
                  {user.lastSyncSuccessAt
                    ? new Date(user.lastSyncSuccessAt).toLocaleString()
                    : "None"}
                </span>
              </div>
            </div>
          </div>
        </div>
      )}

      {/* Account Status Modal */}
      {statusModalOpen && (
        <div className="fixed inset-0 z-50 flex items-center justify-center bg-black/70 backdrop-blur-xs p-4">
          <div className="bg-[#10121A] border border-slate-800 rounded-2xl p-6 max-w-md w-full shadow-2xl space-y-4">
            <h3 className="text-base font-bold text-white">
              {user.status === "ACTIVE"
                ? "Confirm Account Suspension"
                : "Reactivate Account"}
            </h3>
            <p className="text-xs text-slate-400">
              {user.status === "ACTIVE"
                ? "Suspending this account will immediately revoke access to the OKOA SEM mobile app and disable synchronization."
                : "Reactivating this account will restore access and allow the student to resume synchronization."}
            </p>

            {user.status === "ACTIVE" && (
              <div>
                <label className="block text-xs font-medium text-slate-300 mb-1.5">
                  Reason for Suspension (Audit Log)
                </label>
                <textarea
                  required
                  rows={3}
                  value={suspensionReason}
                  onChange={(e) => setSuspensionReason(e.target.value)}
                  placeholder="e.g. Disciplinary hold, investigation into bypass attempts..."
                  className="w-full p-2.5 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-100 placeholder-slate-600 focus:outline-hidden focus:border-rose-500"
                />
              </div>
            )}

            <div className="flex items-center justify-end gap-3 pt-2">
              <button
                type="button"
                onClick={() => setStatusModalOpen(false)}
                disabled={statusSubmitting}
                className="px-3.5 py-2 rounded-xl bg-slate-800 hover:bg-slate-700 text-slate-300 text-xs font-medium"
              >
                Cancel
              </button>
              <button
                type="button"
                onClick={handleStatusToggle}
                disabled={statusSubmitting}
                className={`px-4 py-2 rounded-xl text-xs font-semibold text-white transition-colors ${
                  user.status === "ACTIVE"
                    ? "bg-rose-500 hover:bg-rose-600"
                    : "bg-emerald-500 hover:bg-emerald-600 text-slate-950 font-bold"
                }`}
              >
                {statusSubmitting ? "Updating..." : "Confirm Status Change"}
              </button>
            </div>
          </div>
        </div>
      )}
    </div>
  );
}
