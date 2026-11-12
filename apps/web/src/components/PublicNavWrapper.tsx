"use client";

import { usePathname } from "next/navigation";
import { Navbar } from "@/components/Navbar";

export function PublicNavbar() {
  const pathname = usePathname();
  if (pathname?.startsWith("/admin")) {
    return null;
  }
  return <Navbar />;
}
