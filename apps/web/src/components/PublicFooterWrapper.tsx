"use client";

import { usePathname } from "next/navigation";
import { Footer } from "@/components/Footer";

export function PublicFooter() {
  const pathname = usePathname();
  if (pathname?.startsWith("/admin")) {
    return null;
  }
  return <Footer />;
}
