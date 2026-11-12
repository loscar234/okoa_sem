"use client";

import React, { useEffect, useState, useCallback } from "react";
import {
  Settings,
  ShieldCheck,
  Smartphone,
  Trash2,
  RefreshCw,
  AlertCircle,
  Key,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminAccount, AdminSession } from "@/lib/admin-types";

export default function AdminSettingsPage() {
  const [admin, setAdmin] = useState<AdminAccount | null>(null);
  const [sessions, setSessions] = useState<AdminSession[]>([]);
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  const fetchSettings = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const [meRes, sessRes] = await Promise.all([
        adminApi.getMe(),
        adminApi.getSessions(),
      ]);
      setAdmin(meRes.admin);
      setSessions(sessRes.sessions);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load settings"));
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchSettings();
    });
  }, [fetchSettings]);

  const handleRevokeSession = async (sessionId: string) => {
    if (!confirm("Are you sure you want to revoke this session?")) return;
    try {
      await adminApi.revokeSession(sessionId);
      await fetchSettings();
    } catch (err: unknown) {
      alert(getErrorMessage(err, "Failed to revoke session"));
    }
  };

  if (loading && !admin) {
    return (
      <div className="flex flex-col items-center justify-center py-24 gap-3 text-slate-400">
        <RefreshCw className="h-8 w-8 animate-spin text-emerald-400" />
        <p className="text-sm">Loading security settings...</p>
      </div>
    );
  }

  return (
    <div className="space-y-8 max-w-4xl mx-auto">
      {/* Page Header */}
      <div>
        <h1 className="text-2xl font-bold tracking-tight text-white">
          Security & Session Settings
        </h1>
        <p className="text-xs text-slate-400 mt-1">
          Administrator profile, password policies, and active login sessions.
        </p>
      </div>

      {error && (
        <div className="p-4 rounded-xl bg-rose-500/10 border border-rose-500/25 flex items-center gap-3 text-xs text-rose-300">
          <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
          <span>{error}</span>
        </div>
      )}

      {/* Admin Profile Details */}
      <div className="p-6 rounded-2xl bg-[#10121A] border border-slate-800/80 space-y-4">
        <div className="flex items-center gap-2 text-sm font-semibold text-white">
          <ShieldCheck className="h-5 w-5 text-emerald-400" />
          <span>Current Administrator Profile</span>
        </div>
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4 text-xs pt-2">
          <div>
            <span className="text-slate-500 block">Email Address</span>
            <span className="text-slate-200 font-medium mt-1 block">
              {admin?.email}
            </span>
          </div>
          <div>
            <span className="text-slate-500 block">Display Name</span>
            <span className="text-slate-200 font-medium mt-1 block">
              {admin?.name || "System Administrator"}
            </span>
          </div>
          <div>
            <span className="text-slate-500 block">Assigned Role</span>
            <span className="text-emerald-400 font-semibold mt-1 block">
              {admin?.role || "ADMIN"}
            </span>
          </div>
          <div>
            <span className="text-slate-500 block">Admin ID</span>
            <span className="text-slate-400 font-mono text-[11px] mt-1 block">
              {admin?.id}
            </span>
          </div>
        </div>
      </div>

      {/* Active Admin Sessions */}
      <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
        <div className="p-4 border-b border-slate-800 bg-[#0C0E14] flex items-center justify-between">
          <div className="flex items-center gap-2">
            <Smartphone className="h-4 w-4 text-emerald-400" />
            <h2 className="text-xs font-semibold text-white">
              Active Login Sessions
            </h2>
          </div>
          <span className="text-xs text-slate-500">
            {sessions.length} active session{sessions.length === 1 ? "" : "s"}
          </span>
        </div>

        <div className="divide-y divide-slate-800/60">
          {sessions.length > 0 ? (
            sessions.map((sess: AdminSession) => (
              <div
                key={sess.id}
                className="p-4 flex items-center justify-between text-xs hover:bg-slate-800/20 transition-colors"
              >
                <div>
                  <div className="font-semibold text-slate-200 flex items-center gap-2">
                    <span>{sess.ipAddress || "::1"}</span>
                    <span className="text-[10px] px-2 py-0.2 rounded-full bg-slate-800 text-slate-400">
                      Active
                    </span>
                  </div>
                  <p className="text-[11px] text-slate-500 font-mono mt-0.5 truncate max-w-md">
                    {sess.userAgent || "Browser session"}
                  </p>
                  <p className="text-[10px] text-slate-500 mt-1">
                    Logged in: {new Date(sess.createdAt).toLocaleString()}
                  </p>
                </div>

                <button
                  onClick={() => handleRevokeSession(sess.id)}
                  className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-rose-500/10 text-rose-400 border border-rose-500/20 hover:bg-rose-500/20 transition-colors text-xs font-medium"
                >
                  <Trash2 className="h-3.5 w-3.5" />
                  <span>Revoke</span>
                </button>
              </div>
            ))
          ) : (
            <div className="p-8 text-center text-slate-500 text-xs">
              No additional active sessions found.
            </div>
          )}
        </div>
      </div>
    </div>
  );
}
