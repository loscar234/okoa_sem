"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import { useParams } from "next/navigation";
import {
  ChevronLeft,
  CheckSquare,
  Clock,
  Smartphone,
  ShieldAlert,
  RefreshCw,
  AlertCircle,
  Footprints,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminTask } from "@/lib/admin-types";

export default function AdminTaskDetailPage() {
  const params = useParams();
  const taskId = params?.id as string;

  const [task, setTask] = useState<AdminTask | null>(null);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchTask = useCallback(async () => {
    if (!taskId) return;
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getTask(taskId);
      setTask(res.task);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load task details"));
    } finally {
      setLoading(false);
    }
  }, [taskId]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchTask();
    });
  }, [fetchTask]);

  if (loading && !task) {
    return (
      <div className="flex flex-col items-center justify-center py-24 gap-3 text-slate-400">
        <RefreshCw className="h-8 w-8 animate-spin text-emerald-400" />
        <p className="text-sm">Loading task telemetry...</p>
      </div>
    );
  }

  if (error || !task) {
    return (
      <div className="p-6 rounded-2xl bg-rose-500/10 border border-rose-500/25 max-w-md mx-auto my-12 text-center">
        <AlertCircle className="h-8 w-8 text-rose-400 mx-auto mb-3" />
        <p className="text-sm text-rose-300 font-medium">
          {error || "Task not found"}
        </p>
        <Link
          href="/admin/tasks"
          className="inline-flex items-center gap-2 mt-4 px-4 py-2 rounded-xl bg-slate-800 text-slate-200 text-xs font-semibold"
        >
          <ChevronLeft className="h-4 w-4" />
          <span>Back to Tasks Inspector</span>
        </Link>
      </div>
    );
  }

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Navigation */}
      <div>
        <Link
          href="/admin/tasks"
          className="inline-flex items-center gap-1.5 text-xs text-slate-400 hover:text-white transition-colors"
        >
          <ChevronLeft className="h-4 w-4" />
          <span>Back to Tasks Inspector</span>
        </Link>
      </div>

      {/* Task Header */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 shadow-xs flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
        <div>
          <div className="flex items-center gap-2.5">
            <h1 className="text-xl font-bold text-white tracking-tight">
              {task.title}
            </h1>
            <span className="inline-flex px-2.5 py-0.5 rounded-full text-xs font-semibold bg-slate-800 text-slate-300">
              {task.status || "PENDING"}
            </span>
          </div>
          <p className="text-xs text-slate-400 mt-1 max-w-xl">
            {task.description || "No description provided."}
          </p>
          <p className="text-[11px] text-slate-500 font-mono mt-2">
            Task ID: {task.id} • User:{" "}
            <Link
              href={`/admin/users/${task.userId}`}
              className="text-emerald-400 hover:underline"
            >
              {task.user?.email || task.user?.displayName || task.userId}
            </Link>
          </p>
        </div>
      </div>

      {/* Grid: Execution Windows & Movement */}
      <div className="grid grid-cols-1 md:grid-cols-2 gap-6">
        <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
          <div className="flex items-center gap-2 text-sm font-semibold text-white">
            <Clock className="h-4 w-4 text-emerald-400" />
            <span>Scheduled vs Actual Execution</span>
          </div>
          <div className="space-y-3 text-xs">
            <div className="flex justify-between py-2 border-b border-slate-800">
              <span className="text-slate-400">Scheduled Start Time:</span>
              <span className="text-slate-200 font-medium">
                {task.startTime || "Not scheduled"}
              </span>
            </div>
            <div className="flex justify-between py-2 border-b border-slate-800">
              <span className="text-slate-400">Scheduled Duration:</span>
              <span className="text-slate-200 font-medium">
                {task.durationMinutes
                  ? `${task.durationMinutes} minutes`
                  : "None"}
              </span>
            </div>
            <div className="flex justify-between py-2 border-b border-slate-800">
              <span className="text-slate-400">Actual Start Timestamp:</span>
              <span className="text-emerald-400 font-medium">
                {task.actualStartTime
                  ? new Date(task.actualStartTime).toLocaleString()
                  : "Not recorded"}
              </span>
            </div>
            <div className="flex justify-between py-2">
              <span className="text-slate-400">Actual End Timestamp:</span>
              <span className="text-slate-300 font-medium">
                {task.actualEndTime
                  ? new Date(task.actualEndTime).toLocaleString()
                  : "Not recorded"}
              </span>
            </div>
          </div>
        </div>

        <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
          <div className="flex items-center gap-2 text-sm font-semibold text-white">
            <Footprints className="h-4 w-4 text-emerald-400" />
            <span>Target Steps & Movement Config</span>
          </div>
          <div className="space-y-3 text-xs">
            <div className="flex justify-between py-2 border-b border-slate-800">
              <span className="text-slate-400">Target Steps:</span>
              <span className="text-slate-200 font-medium">
                {task.targetSteps ? `${task.targetSteps} steps` : "None"}
              </span>
            </div>
            <div className="flex justify-between py-2 border-b border-slate-800">
              <span className="text-slate-400">Enforce With Time:</span>
              <span className="text-slate-200 font-medium">
                {task.enforceWithTime ? "Yes" : "No"}
              </span>
            </div>
            <div className="flex justify-between py-2">
              <span className="text-slate-400">Daily Schedule ID:</span>
              <span className="text-slate-400 font-mono">
                {task.dailyScheduleId || "None"}
              </span>
            </div>
          </div>
        </div>
      </div>

      {/* Restricted Apps Card */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
        <div className="flex items-center gap-2 text-sm font-semibold text-white">
          <Smartphone className="h-4 w-4 text-amber-400" />
          <span>Configured Restricted Applications</span>
        </div>
        {task.restrictedApps && task.restrictedApps.length > 0 ? (
          <div className="flex flex-wrap gap-2">
            {task.restrictedApps.map((pkg: string) => (
              <span
                key={pkg}
                className="px-2.5 py-1 rounded-lg bg-amber-500/10 border border-amber-500/20 text-amber-300 text-xs font-mono"
              >
                {pkg}
              </span>
            ))}
          </div>
        ) : (
          <p className="text-xs text-slate-500">
            No specific application package restrictions configured.
          </p>
        )}
      </div>
    </div>
  );
}
