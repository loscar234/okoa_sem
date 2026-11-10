export interface NavItem {
  label: string;
  href: string;
}

export const PRIMARY_NAV_ITEMS: readonly NavItem[] = [
  { label: "Home", href: "/" },
  { label: "Features", href: "/features" },
  { label: "How It Works", href: "/how-it-works" },
  { label: "Download", href: "/download" },
  { label: "Support", href: "/support" },
] as const;

export const FOOTER_NAV_ITEMS: readonly NavItem[] = [
  { label: "Home", href: "/" },
  { label: "Features", href: "/features" },
  { label: "How It Works", href: "/how-it-works" },
  { label: "Download", href: "/download" },
  { label: "Privacy Policy", href: "/privacy" },
  { label: "Support", href: "/support" },
] as const;
