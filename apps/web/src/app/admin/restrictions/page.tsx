"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  ShieldAlert,
  Search,
  RefreshCw,
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  Smartphone,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminMeta, AdminRestriction } from "@/lib/admin-types";

export default function AdminRestrictionsPage() {
  const [restrictions, setRestrictions] = useState<AdminRestriction[]>([]);
  const [meta, setMeta] = useState<AdminMeta>({
    total: 0,
    page: 1,
    limit: 15,
    totalPages: 1,
  });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Filters
  const [eventType, setEventType] = useState("");
  const [page, setPage] = useState(1);

  const fetchRestrictions = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getRestrictions({
        page,
        limit: 15,
        eventType: eventType || undefined,
      });
      setRestrictions(res.restrictions);
      setMeta(res.meta);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load restriction events"));
    } finally {
      setLoading(false);
    }
  }, [page, eventType]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchRestrictions();
    });
  }, [fetchRestrictions]);

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-white">
            Restriction & Enforcement Monitor
          </h1>
          <p className="text-xs text-slate-400 mt-1">
            Task-based blocks, step-gated restrictions, and 7:00 AM
            unplanned-day lockdowns.
          </p>
        </div>
        <button
          onClick={fetchRestrictions}
          disabled={loading}
          className="inline-flex items-center gap-2 px-3.5 py-2 rounded-xl bg-slate-800/80 hover:bg-slate-700 text-slate-300 hover:text-white border border-slate-700/80 text-xs font-medium transition-colors"
        >
          <RefreshCw
            className={`h-3.5 w-3.5 ${loading ? "animate-spin" : ""}`}
          />
          <span>Refresh</span>
        </button>
      </div>

      {/* Filters */}
      <div className="p-4 rounded-2xl bg-[#10121A] border border-slate-800/80 flex items-center justify-between">
        <div className="flex items-center gap-3">
          <select
            value={eventType}
            onChange={(e) => {
              setEventType(e.target.value);
              setPage(1);
            }}
            className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-300 focus:outline-hidden focus:border-emerald-500/60"
          >
            <option value="">All Event Types</option>
            <option value="TASK_BLOCK">TASK_BLOCK</option>
            <option value="MOVEMENT_GATE">MOVEMENT_GATE</option>
            <option value="UNPLANNED_LOCKDOWN">UNPLANNED_LOCKDOWN</option>
          </select>
        </div>
      </div>

      {error && (
        <div className="p-4 rounded-xl bg-rose-500/10 border border-rose-500/25 flex items-center gap-3 text-xs text-rose-300">
          <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
          <span className="flex-1">{error}</span>
          <button
            type="button"
            onClick={fetchRestrictions}
            className="rounded-lg border border-rose-400/30 px-2.5 py-1.5 text-rose-200 hover:bg-rose-400/10"
          >
            Retry
          </button>
        </div>
      )}

      {/* Restrictions Table */}
      <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800 bg-[#0C0E14] text-slate-400 font-medium">
                <th className="py-3 px-4">Event Type</th>
                <th className="py-3 px-4">Student</th>
                <th className="py-3 px-4">Outcome</th>
                <th className="py-3 px-4">Reason / Context</th>
                <th className="py-3 px-4">Restricted Apps</th>
                <th className="py-3 px-4 text-right">Occurred At</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/60">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-12 text-center text-slate-500">
                    <RefreshCw className="h-6 w-6 animate-spin text-emerald-400 mx-auto mb-2" />
                    <span>Loading restriction events...</span>
                  </td>
                </tr>
              ) : restrictions.length > 0 ? (
                restrictions.map((r: AdminRestriction) => (
                  <tr
                    key={r.id}
                    className="hover:bg-slate-800/30 transition-colors"
                  >
                    <td className="py-3.5 px-4 font-semibold text-slate-200">
                      {r.eventType}
                    </td>
                    <td className="py-3.5 px-4">
                      <Link
                        href={`/admin/users/${r.userId}`}
                        className="text-emerald-400 hover:underline"
                      >
                        {r.user?.email || r.user?.displayName || r.userId}
                      </Link>
                    </td>
                    <td className="py-3.5 px-4">
                      <span
                        className={`inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                          r.outcome === "ACTIVATED"
                            ? "bg-amber-500/10 text-amber-400 border border-amber-500/20"
                            : r.outcome === "RELEASED"
                              ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                              : r.outcome === "OVERRIDDEN"
                                ? "bg-purple-500/10 text-purple-400 border border-purple-500/20"
                                : "bg-slate-800 text-slate-300"
                        }`}
                      >
                        {r.outcome}
                      </span>
                    </td>
                    <td className="py-3.5 px-4 text-slate-300 max-w-sm truncate">
                      {r.reason || "Enforcement engine policy"}
                    </td>
                    <td className="py-3.5 px-4 text-slate-400">
                      <div className="flex items-center gap-1.5">
                        <Smartphone className="h-3 w-3 text-slate-500" />
                        <span>{r.restrictedCount ?? 0} packages</span>
                      </div>
                    </td>
                    <td className="py-3.5 px-4 text-right text-slate-500 font-mono">
                      {new Date(r.occurredAt).toLocaleString()}
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-slate-500">
                    No restriction events recorded.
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
            <span className="font-semibold text-white">
              {restrictions.length}
            </span>{" "}
            of <span className="font-semibold text-white">{meta.total}</span>{" "}
            events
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
