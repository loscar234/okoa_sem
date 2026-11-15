"use client";

import React, { useState } from "react";
import {
  FileSpreadsheet,
  Download,
  Calendar,
  ShieldAlert,
  Users,
  CheckSquare,
  CreditCard,
  Database,
  Layers,
  ArrowRight,
} from "lucide-react";
import { adminApi, adminFetchBlob } from "@/lib/admin-api";

const REPORT_CARDS = [
  {
    type: "all",
    title: "Comprehensive Executive Report",
    description:
      "All-in-one multi-worksheet workbook with Summary, Users, Tasks, Restrictions, Payments, and Sync telemetry.",
    icon: Layers,
    badge: "Multi-Worksheet",
  },
  {
    type: "users",
    title: "User Directory & Account Status",
    description:
      "Student accounts, registration dates, account status (ACTIVE/SUSPENDED), and last login timestamps.",
    icon: Users,
    badge: "Users",
  },
  {
    type: "tasks",
    title: "Tasks & Execution Audit",
    description:
      "Scheduled window vs actual execution timestamps, physical step targets, and completion rates.",
    icon: CheckSquare,
    badge: "Tasks",
  },
  {
    type: "restrictions",
    title: "Enforcement & Gating History",
    description:
      "Task blocks, movement gating, 7:00 AM unplanned-day lockdowns, and override reasons.",
    icon: ShieldAlert,
    badge: "Enforcement",
  },
  {
    type: "payments",
    title: "Daraja Overrides Financial Ledger",
    description:
      "M-Pesa KES 20 transactions, receipt numbers, checkout IDs, initiation vs confirmation timestamps.",
    icon: CreditCard,
    badge: "Finance",
  },
  {
    type: "sync",
    title: "Device Synchronization Telemetry",
    description:
      "Sync batch outcomes, processed mutation counts, client-reported pending counts, and device health.",
    icon: Database,
    badge: "Telemetry",
  },
];

export default function AdminReportsPage() {
  const [selectedType, setSelectedType] = useState("all");
  const [startDate, setStartDate] = useState("");
  const [endDate, setEndDate] = useState("");
  const [downloading, setDownloading] = useState(false);
  const [downloadError, setDownloadError] = useState<string | null>(null);

  const handleDownload = async (typeToDownload?: string) => {
    const reportType = typeToDownload || selectedType;
    setDownloading(true);
    setDownloadError(null);

    const exportUrl = adminApi.getExportUrl({
      type: reportType,
      startDate: startDate || undefined,
      endDate: endDate || undefined,
    });

    try {
      const blob = await adminFetchBlob(exportUrl);
      const a = document.createElement("a");
      a.href = URL.createObjectURL(blob);
      a.download = `okoa_sem_${reportType}_report.xlsx`;
      document.body.appendChild(a);
      a.click();
      a.remove();
      URL.revokeObjectURL(a.href);
    } catch (error) {
      setDownloadError(
        error instanceof Error ? error.message : "Report download failed.",
      );
    } finally {
      setDownloading(false);
    }
  };

  return (
    <div className="space-y-8 max-w-7xl mx-auto">
      {/* Header */}
      <div>
        <h1 className="text-2xl font-bold tracking-tight text-white">
          Excel Telemetry & Compliance Reports
        </h1>
        <p className="text-xs text-slate-400 mt-1">
          Export verified platform data into sanitized Microsoft Excel (.xlsx)
          workbooks with formula injection defense.
        </p>
      </div>

      {/* Date Filter & Control Bar */}
      <div className="p-5 rounded-2xl bg-[#10121A] border border-slate-800/80 flex flex-col md:flex-row items-start md:items-center justify-between gap-4">
        <div className="flex flex-wrap items-center gap-4 text-xs">
          <div>
            <label className="block text-[11px] font-medium text-slate-400 mb-1">
              Start Date
            </label>
            <input
              type="date"
              value={startDate}
              onChange={(e) => setStartDate(e.target.value)}
              className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-200 focus:outline-hidden focus:border-emerald-500/60"
            />
          </div>
          <div>
            <label className="block text-[11px] font-medium text-slate-400 mb-1">
              End Date
            </label>
            <input
              type="date"
              value={endDate}
              onChange={(e) => setEndDate(e.target.value)}
              className="px-3 py-2 bg-[#090A0F] border border-slate-800 rounded-xl text-xs text-slate-200 focus:outline-hidden focus:border-emerald-500/60"
            />
          </div>
        </div>

        <button
          onClick={() => void handleDownload()}
          disabled={downloading}
          className="w-full md:w-auto inline-flex items-center justify-center gap-2 px-5 py-2.5 rounded-xl bg-emerald-500 hover:bg-emerald-600 active:bg-emerald-700 text-slate-950 font-semibold text-xs transition-colors shadow-lg shadow-emerald-500/10"
        >
          <Download className="h-4 w-4" />
          <span>
            {downloading
              ? "Preparing Workbook..."
              : "Download Selected Report (.xlsx)"}
          </span>
        </button>
        {downloadError && (
          <p className="text-xs text-rose-400" role="alert">
            {downloadError}
          </p>
        )}
      </div>

      {/* Report Cards Grid */}
      <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
        {REPORT_CARDS.map((card) => {
          const Icon = card.icon;
          const isSelected = selectedType === card.type;

          return (
            <div
              key={card.type}
              onClick={() => setSelectedType(card.type)}
              className={`p-5 rounded-2xl border cursor-pointer transition-all flex flex-col justify-between ${
                isSelected
                  ? "bg-[#141824] border-emerald-500/60 shadow-md shadow-emerald-500/5 ring-1 ring-emerald-500/40"
                  : "bg-[#10121A] border-slate-800/80 hover:border-slate-700/80"
              }`}
            >
              <div>
                <div className="flex items-center justify-between mb-3">
                  <div className="p-2.5 rounded-xl bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
                    <Icon className="h-5 w-5" />
                  </div>
                  <span className="text-[10px] uppercase font-bold tracking-wider px-2 py-0.5 rounded-full bg-slate-800 text-slate-300">
                    {card.badge}
                  </span>
                </div>
                <h3 className="text-sm font-bold text-white mb-1.5">
                  {card.title}
                </h3>
                <p className="text-xs text-slate-400 leading-relaxed">
                  {card.description}
                </p>
              </div>

              <div className="mt-5 pt-4 border-t border-slate-800/80 flex items-center justify-between text-xs">
                <span
                  className={`font-semibold ${
                    isSelected ? "text-emerald-400" : "text-slate-500"
                  }`}
                >
                  {isSelected ? "Selected" : "Click to Select"}
                </span>
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation();
                    void handleDownload(card.type);
                  }}
                  className="p-1.5 rounded-lg bg-slate-800 hover:bg-slate-700 text-slate-300 hover:text-white transition-colors"
                  title="Direct Download"
                >
                  <Download className="h-3.5 w-3.5" />
                </button>
              </div>
            </div>
          );
        })}
      </div>
    </div>
  );
}
