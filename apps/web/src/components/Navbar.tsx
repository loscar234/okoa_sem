"use client";

import Link from "next/link";
import { usePathname } from "next/navigation";
import { Download } from "lucide-react";
import { PRIMARY_NAV_ITEMS } from "@/config/navigation";
import { OkoaLogo } from "./OkoaLogo";
import { MobileNav } from "./MobileNav";

export function Navbar() {
  const pathname = usePathname();

  return (
    <header className="sticky top-0 z-40 border-b border-[#262636]/90 bg-[#08080D]/90 backdrop-blur-md">
      <div className="relative mx-auto flex max-w-6xl items-center justify-between gap-4 px-4 py-3.5 sm:px-6 lg:px-8">
        <OkoaLogo showSubtitle size="sm" />

        <nav
          aria-label="Primary navigation"
          className="hidden items-center gap-1 md:flex"
        >
          {PRIMARY_NAV_ITEMS.map((item) => {
            const isActive = pathname === item.href;
            return (
              <Link
                key={item.href}
                href={item.href}
                aria-current={isActive ? "page" : undefined}
                className={`rounded-full px-3.5 py-2 text-sm font-medium transition-colors ${
                  isActive
                    ? "bg-[#EC4899]/15 text-[#F472B6]"
                    : "text-[#B7B7C5] hover:bg-[#15151F] hover:text-white"
                }`}
              >
                {item.label}
              </Link>
            );
          })}
        </nav>

        <div className="flex items-center gap-3">
          <Link
            href="/download"
            className="hidden min-h-10 items-center justify-center gap-2 rounded-full bg-gradient-to-r from-[#EC4899] to-[#FF1493] px-4 py-2 text-sm font-semibold text-white shadow-[0_0_20px_rgba(236,72,153,0.3)] transition-transform hover:scale-[1.02] sm:inline-flex"
          >
            <Download className="h-4 w-4" aria-hidden="true" />
            Get APK
          </Link>
          <MobileNav />
        </div>
      </div>
    </header>
  );
}
