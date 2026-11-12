"use client";

import React, { useEffect, useState } from "react";
import Link from "next/link";
import { usePathname, useRouter } from "next/navigation";
import {
  LayoutDashboard,
  Users,
  CheckSquare,
  ShieldAlert,
  CreditCard,
  FileSpreadsheet,
  FileText,
  Settings,
  LogOut,
  Menu,
  X,
  ShieldCheck,
  RefreshCw,
  ChevronRight,
} from "lucide-react";
import { adminApi } from "@/lib/admin-api";

interface AdminUser {
  id: string;
  email: string;
  name: string;
  role: string;
}

const NAV_ITEMS = [
  { href: "/admin", label: "Dashboard", icon: LayoutDashboard },
  { href: "/admin/users", label: "Users Directory", icon: Users },
  { href: "/admin/tasks", label: "Tasks Inspector", icon: CheckSquare },
  { href: "/admin/restrictions", label: "Restrictions", icon: ShieldAlert },
  { href: "/admin/payments", label: "Payments & Overrides", icon: CreditCard },
  { href: "/admin/reports", label: "Excel Reports", icon: FileSpreadsheet },
  { href: "/admin/audit-logs", label: "Audit Logs", icon: FileText },
  { href: "/admin/settings", label: "Settings", icon: Settings },
];

export default function AdminLayout({
  children,
}: {
  children: React.ReactNode;
}) {
  const pathname = usePathname();
  const router = useRouter();
  const [admin, setAdmin] = useState<AdminUser | null>(null);
  const [loading, setLoading] = useState(true);
  const [sidebarOpen, setSidebarOpen] = useState(false);
  const isLoginPage = pathname === "/admin/login";

  useEffect(() => {
    if (isLoginPage) return;

    let isMounted = true;
    adminApi
      .getMe()
      .then((res) => {
        if (isMounted) {
          setAdmin({
            ...res.admin,
            name: res.admin.name ?? "System Administrator",
            role: res.admin.role ?? "ADMIN",
          });
          setLoading(false);
        }
      })
      .catch(() => {
        if (isMounted) {
          router.replace("/admin/login");
        }
      });

    return () => {
      isMounted = false;
    };
  }, [pathname, isLoginPage, router]);

  const handleLogout = async () => {
    try {
      await adminApi.logout();
    } catch {
      // Continue to redirect regardless
    }
    router.replace("/admin/login");
  };

  if (isLoginPage) {
    return (
      <div className="min-h-screen bg-[#090A0F] text-slate-100 flex flex-col justify-center items-center px-4">
        {children}
      </div>
    );
  }

  if (loading) {
    return (
      <div className="min-h-screen bg-[#090A0F] text-slate-200 flex flex-col items-center justify-center gap-3">
        <RefreshCw className="h-7 w-7 animate-spin text-emerald-400" />
        <p className="text-sm text-slate-400">
          Authenticating OKOA SEM Admin Portal...
        </p>
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#090A0F] text-slate-100 flex">
      {/* Mobile Backdrop */}
      {sidebarOpen && (
        <div
          className="fixed inset-0 z-40 bg-black/60 lg:hidden backdrop-blur-xs"
          onClick={() => setSidebarOpen(false)}
        />
      )}

      {/* Sidebar */}
      <aside
        className={`fixed inset-y-0 left-0 z-50 w-64 bg-[#10121A] border-r border-slate-800/80 flex flex-col transform transition-transform duration-200 ease-in-out lg:translate-x-0 ${
          sidebarOpen ? "translate-x-0" : "-translate-x-full"
        }`}
      >
        {/* Brand */}
        <div className="h-16 px-5 border-b border-slate-800/80 flex items-center justify-between">
          <div className="flex items-center gap-2.5">
            <div className="h-8 w-8 rounded-lg bg-emerald-500/20 border border-emerald-500/30 flex items-center justify-center">
              <ShieldCheck className="h-5 w-5 text-emerald-400" />
            </div>
            <div>
              <div className="font-semibold text-sm tracking-wide text-white">
                OKOA SEM
              </div>
              <div className="text-[10px] uppercase font-bold tracking-wider text-emerald-400">
                Admin Console
              </div>
            </div>
          </div>
          <button
            type="button"
            className="lg:hidden p-1.5 rounded-md text-slate-400 hover:text-white hover:bg-slate-800"
            onClick={() => setSidebarOpen(false)}
            aria-label="Close menu"
          >
            <X className="h-5 w-5" />
          </button>
        </div>

        {/* Navigation */}
        <nav className="flex-1 px-3 py-4 space-y-1 overflow-y-auto">
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const isActive =
              item.href === "/admin"
                ? pathname === "/admin"
                : pathname.startsWith(item.href);

            return (
              <Link
                key={item.href}
                href={item.href}
                onClick={() => setSidebarOpen(false)}
                className={`flex items-center gap-3 px-3 py-2.5 rounded-lg text-sm font-medium transition-colors ${
                  isActive
                    ? "bg-emerald-500/15 text-emerald-400 border border-emerald-500/30 shadow-xs"
                    : "text-slate-400 hover:text-slate-200 hover:bg-slate-800/60"
                }`}
              >
                <Icon
                  className={`h-4 w-4 ${isActive ? "text-emerald-400" : "text-slate-400"}`}
                />
                <span>{item.label}</span>
              </Link>
            );
          })}
        </nav>

        {/* Admin User Footer in Sidebar */}
        <div className="p-3 border-t border-slate-800/80 bg-[#0C0E14]">
          <div className="flex items-center justify-between gap-2 px-2 py-1.5">
            <div className="truncate">
              <p className="text-xs font-medium text-slate-200 truncate">
                {admin?.name || "Administrator"}
              </p>
              <p className="text-[11px] text-slate-400 truncate">
                {admin?.email}
              </p>
            </div>
            <button
              type="button"
              onClick={handleLogout}
              className="p-1.5 rounded-md text-slate-400 hover:text-rose-400 hover:bg-slate-800/60 transition-colors"
              title="Sign Out"
              aria-label="Sign Out"
            >
              <LogOut className="h-4 w-4" />
            </button>
          </div>
        </div>
      </aside>

      {/* Main Container */}
      <div className="flex-1 flex flex-col min-w-0 lg:pl-64">
        {/* Topbar */}
        <header className="h-16 bg-[#10121A]/80 backdrop-blur-md border-b border-slate-800/80 px-4 lg:px-8 flex items-center justify-between sticky top-0 z-30">
          <div className="flex items-center gap-3">
            <button
              type="button"
              className="lg:hidden p-2 rounded-lg text-slate-400 hover:text-white hover:bg-slate-800"
              onClick={() => setSidebarOpen(true)}
              aria-label="Open menu"
            >
              <Menu className="h-5 w-5" />
            </button>
            <div className="flex items-center gap-2 text-xs text-slate-400">
              <span>Admin</span>
              <ChevronRight className="h-3.5 w-3.5 text-slate-600" />
              <span className="font-medium text-slate-200 capitalize">
                {pathname.split("/")[2] || "Dashboard"}
              </span>
            </div>
          </div>

          <div className="flex items-center gap-3">
            <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-emerald-500/10 text-emerald-400 border border-emerald-500/20">
              Live DB
            </span>
            <div className="hidden sm:flex flex-col text-right">
              <span className="text-xs font-medium text-slate-200">
                {admin?.name || admin?.email}
              </span>
              <span className="text-[10px] text-slate-400 uppercase font-semibold">
                {admin?.role || "ADMIN"}
              </span>
            </div>
          </div>
        </header>

        {/* Content Area */}
        <main className="flex-1 p-4 lg:p-8 overflow-y-auto">{children}</main>
      </div>
    </div>
  );
}
