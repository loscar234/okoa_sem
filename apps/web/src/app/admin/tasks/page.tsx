"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  CheckSquare,
  Search,
  RefreshCw,
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  Clock,
  Eye,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminMeta, AdminTask } from "@/lib/admin-types";

export default function AdminTasksPage() {
  const [tasks, setTasks] = useState<AdminTask[]>([]);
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
  const [page, setPage] = useState(1);

  const fetchTasks = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getTasks({
        page,
        limit: 15,
        search: search.trim() || undefined,
        status: status || undefined,
      });
      setTasks(res.tasks);
      setMeta(res.meta);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load tasks"));
    } finally {
      setLoading(false);
    }
  }, [page, search, status]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchTasks();
    });
  }, [fetchTasks]);

  const handleSearchSubmit = (e: React.FormEvent) => {
    e.preventDefault();
    setPage(1);
    fetchTasks();
  };

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-white">
            Tasks Inspector
          </h1>
          <p className="text-xs text-slate-400 mt-1">
            Scheduled task windows, actual start/end execution, and physical
            movement goals.
          </p>
        </div>
        <button
          onClick={fetchTasks}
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
            placeholder="Search task title or description..."
            className="w-full pl-10 pr-4 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-100 placeholder-slate-600 focus:outline-hidden focus:border-emerald-500/60"
          />
        </form>

        <select
          value={status}
          onChange={(e) => {
            setStatus(e.target.value);
            setPage(1);
          }}
          className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-300 focus:outline-hidden focus:border-emerald-500/60"
        >
          <option value="">All Statuses</option>
          <option value="PENDING">PENDING</option>
          <option value="COMPLETED">COMPLETED</option>
          <option value="ABANDONED">ABANDONED</option>
        </select>
      </div>

      {error && (
        <div className="p-4 rounded-xl bg-rose-500/10 border border-rose-500/25 flex items-center gap-3 text-xs text-rose-300">
          <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
          <span className="flex-1">{error}</span>
          <button type="button" onClick={fetchTasks} className="rounded-lg border border-rose-400/30 px-2.5 py-1.5 text-rose-200 hover:bg-rose-400/10">Retry</button>
        </div>
      )}

      {/* Tasks Table */}
      <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800 bg-[#0C0E14] text-slate-400 font-medium">
                <th className="py-3 px-4">Task</th>
                <th className="py-3 px-4">Student</th>
                <th className="py-3 px-4">Scheduled Window</th>
                <th className="py-3 px-4">Actual Execution Window</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4 text-right">Actions</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/60">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-12 text-center text-slate-500">
                    <RefreshCw className="h-6 w-6 animate-spin text-emerald-400 mx-auto mb-2" />
                    <span>Loading tasks...</span>
                  </td>
                </tr>
              ) : tasks.length > 0 ? (
                tasks.map((t: AdminTask) => (
                  <tr
                    key={t.id}
                    className="hover:bg-slate-800/30 transition-colors"
                  >
                    <td className="py-3.5 px-4">
                      <div className="font-semibold text-slate-200">
                        {t.title}
                      </div>
                      {t.description && (
                        <p className="text-[11px] text-slate-400 truncate max-w-xs">
                          {t.description}
                        </p>
                      )}
                    </td>
                    <td className="py-3.5 px-4 text-slate-400">
                      {t.user?.email || t.user?.displayName || t.userId}
                    </td>
                    <td className="py-3.5 px-4 text-slate-400">
                      {t.startTime
                        ? `${t.startTime} (${t.durationMinutes} min)`
                        : "Floating / Unscheduled"}
                    </td>
                    <td className="py-3.5 px-4">
                      <div className="flex flex-col text-[11px]">
                        <span className="text-emerald-400">
                          Start:{" "}
                          {t.actualStartTime
                            ? new Date(t.actualStartTime).toLocaleTimeString()
                            : "—"}
                        </span>
                        <span className="text-slate-400">
                          End:{" "}
                          {t.actualEndTime
                            ? new Date(t.actualEndTime).toLocaleTimeString()
                            : "—"}
                        </span>
                      </div>
                    </td>
                    <td className="py-3.5 px-4">
                      <span className="inline-flex px-2 py-0.5 rounded-full text-[10px] font-semibold bg-slate-800 text-slate-300">
                        {t.status || "PENDING"}
                      </span>
                    </td>
                    <td className="py-3.5 px-4 text-right">
                      <Link
                        href={`/admin/tasks/${t.id}`}
                        className="inline-flex items-center gap-1.5 px-2.5 py-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-300 hover:text-white transition-colors text-xs font-medium"
                      >
                        <Eye className="h-3.5 w-3.5 text-emerald-400" />
                        <span>Inspect</span>
                      </Link>
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-slate-500">
                    No tasks matching criteria found.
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
            <span className="font-semibold text-white">{tasks.length}</span> of{" "}
            <span className="font-semibold text-white">{meta.total}</span> tasks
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
