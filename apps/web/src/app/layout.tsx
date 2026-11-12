import type { Metadata } from "next";
import { Geist, Geist_Mono } from "next/font/google";
import { PublicNavbar } from "@/components/PublicNavWrapper";
import { PublicFooter } from "@/components/PublicFooterWrapper";
import "./globals.css";

const geistSans = Geist({
  variable: "--font-geist-sans",
  subsets: ["latin"],
});

const geistMono = Geist_Mono({
  variable: "--font-geist-mono",
  subsets: ["latin"],
});

export const metadata: Metadata = {
  metadataBase: new URL(
    process.env.NEXT_PUBLIC_SITE_URL?.trim() || "https://okoasem.app"
  ),
  title: {
    default: "OKOA SEM — Android Academic Focus & Commitment Enforcement",
    template: "%s | OKOA SEM",
  },
  description:
    "Official OKOA SEM Android application download portal. Enforce study schedules, block distracting apps on-device, track physical movement targets, and stay accountable.",
  icons: {
    icon: "/brand/okoa-sem-icon.png",
    apple: "/brand/okoa-sem-icon.png",
  },
  openGraph: {
    type: "website",
    siteName: "OKOA SEM",
    title: "OKOA SEM — Android Academic Focus & Commitment Enforcement",
    description:
      "Download OKOA SEM for Android: scheduled time windows, native app blocking, hardware step tracking, and offline-first focus enforcement.",
  },
};

export default function RootLayout({
  children,
}: Readonly<{
  children: React.ReactNode;
}>) {
  return (
    <html
      lang="en"
      className={`${geistSans.variable} ${geistMono.variable} h-full antialiased`}
    >
      <body className="flex min-h-screen flex-col bg-[#08080D] text-white selection:bg-[#EC4899]/30 selection:text-white">
        <a
          href="#main-content"
          className="sr-only focus:not-sr-only focus:fixed focus:left-4 focus:top-4 focus:z-50 focus:rounded-full focus:bg-[#EC4899] focus:px-4 focus:py-2 focus:text-sm focus:font-semibold focus:text-white"
        >
          Skip to main content
        </a>
        <PublicNavbar />
        <main id="main-content" className="flex-1">
          {children}
        </main>
        <PublicFooter />
      </body>
    </html>
  );
}
