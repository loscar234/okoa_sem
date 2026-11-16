"use client";

import React, { useEffect, useState, useCallback } from "react";
import Link from "next/link";
import {
  CreditCard,
  RefreshCw,
  AlertCircle,
  ChevronLeft,
  ChevronRight,
  ShieldCheck,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";
import { getErrorMessage } from "@/lib/admin-types";
import type { AdminMeta, AdminPayment } from "@/lib/admin-types";

export default function AdminPaymentsPage() {
  const [payments, setPayments] = useState<AdminPayment[]>([]);
  const [meta, setMeta] = useState<AdminMeta>({
    total: 0,
    page: 1,
    limit: 15,
    totalPages: 1,
  });
  const [loading, setLoading] = useState(true);
  const [error, setError] = useState<string | null>(null);

  // Filters
  const [status, setStatus] = useState("");
  const [page, setPage] = useState(1);

  const fetchPayments = useCallback(async () => {
    try {
      setLoading(true);
      setError(null);
      const res = await adminApi.getPayments({
        page,
        limit: 15,
        status: status || undefined,
      });
      setPayments(res.payments);
      setMeta(res.meta);
    } catch (err: unknown) {
      setError(getErrorMessage(err, "Failed to load financial ledger"));
    } finally {
      setLoading(false);
    }
  }, [page, status]);

  useEffect(() => {
    queueMicrotask(() => {
      void fetchPayments();
    });
  }, [fetchPayments]);

  return (
    <div className="space-y-6 max-w-7xl mx-auto">
      {/* Page Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h1 className="text-2xl font-bold tracking-tight text-white">
            Payments & Paid Overrides
          </h1>
          <p className="text-xs text-slate-400 mt-1">
            Authoritative Daraja STK Push audit ledger. Enforcing KES 20 per
            override and max 3 overrides per task.
          </p>
        </div>
        <button
          onClick={fetchPayments}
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
        <select
          value={status}
          onChange={(e) => {
            setStatus(e.target.value);
            setPage(1);
          }}
          className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-300 focus:outline-hidden focus:border-emerald-500/60"
        >
          <option value="">All Statuses</option>
          <option value="COMPLETED">COMPLETED</option>
          <option value="PENDING">PENDING</option>
          <option value="FAILED">FAILED</option>
        </select>
      </div>

      {error && (
        <div className="p-4 rounded-xl bg-rose-500/10 border border-rose-500/25 flex items-center gap-3 text-xs text-rose-300">
          <AlertCircle className="h-4 w-4 shrink-0 text-rose-400" />
          <span className="flex-1">{error}</span>
          <button type="button" onClick={fetchPayments} className="rounded-lg border border-rose-400/30 px-2.5 py-1.5 text-rose-200 hover:bg-rose-400/10">Retry</button>
        </div>
      )}

      {/* Payments Table */}
      <div className="rounded-2xl bg-[#10121A] border border-slate-800/80 overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full text-left text-xs">
            <thead>
              <tr className="border-b border-slate-800 bg-[#0C0E14] text-slate-400 font-medium">
                <th className="py-3 px-4">Amount</th>
                <th className="py-3 px-4">Student</th>
                <th className="py-3 px-4">Receipt / Checkout ID</th>
                <th className="py-3 px-4">Status</th>
                <th className="py-3 px-4">Initiated Timestamp</th>
                <th className="py-3 px-4 text-right">Confirmed Timestamp</th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-800/60">
              {loading ? (
                <tr>
                  <td colSpan={6} className="py-12 text-center text-slate-500">
                    <RefreshCw className="h-6 w-6 animate-spin text-emerald-400 mx-auto mb-2" />
                    <span>Loading payment transactions...</span>
                  </td>
                </tr>
              ) : payments.length > 0 ? (
                payments.map((p: AdminPayment) => (
                  <tr
                    key={p.id}
                    className="hover:bg-slate-800/30 transition-colors"
                  >
                    <td className="py-3.5 px-4 font-bold text-emerald-400">
                      KES {p.amount.toFixed(2)}
                    </td>
                    <td className="py-3.5 px-4">
                      <Link
                        href={`/admin/users/${p.userId}`}
                        className="text-slate-200 hover:text-emerald-400 transition-colors"
                      >
                        {p.user?.email || p.user?.displayName || p.userId}
                      </Link>
                    </td>
                    <td className="py-3.5 px-4 font-mono text-slate-300">
                      {p.receiptNumber ||
                        p.checkoutRequestId?.slice(0, 18) ||
                        "—"}
                    </td>
                    <td className="py-3.5 px-4">
                      <span
                        className={`inline-flex items-center gap-1 px-2 py-0.5 rounded-full text-[10px] font-semibold ${
                          p.status === "COMPLETED"
                            ? "bg-emerald-500/10 text-emerald-400 border border-emerald-500/20"
                            : p.status === "FAILED"
                              ? "bg-rose-500/10 text-rose-400 border border-rose-500/20"
                              : "bg-amber-500/10 text-amber-400 border border-amber-500/20"
                        }`}
                      >
                        {p.status === "COMPLETED" && (
                          <ShieldCheck className="h-3 w-3" />
                        )}
                        <span>{p.status}</span>
                      </span>
                    </td>
                    <td className="py-3.5 px-4 text-slate-400">
                      {new Date(p.createdAt).toLocaleString()}
                    </td>
                    <td className="py-3.5 px-4 text-right text-slate-500 font-mono">
                      {p.confirmedAt
                        ? new Date(p.confirmedAt).toLocaleString()
                        : "Awaiting Callback"}
                    </td>
                  </tr>
                ))
              ) : (
                <tr>
                  <td colSpan={6} className="py-10 text-center text-slate-500">
                    No payment transactions recorded.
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
            <span className="font-semibold text-white">{payments.length}</span>{" "}
            of <span className="font-semibold text-white">{meta.total}</span>{" "}
            transactions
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
