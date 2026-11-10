import type { ReactNode } from "react";

type BadgeVariant = "pink" | "cyan" | "success" | "warning" | "neutral";

interface BadgeProps {
  children: ReactNode;
  variant?: BadgeVariant;
  className?: string;
}

const VARIANT_CLASSES: Record<BadgeVariant, string> = {
  pink: "border-[#F472B6]/35 bg-[#EC4899]/15 text-[#F472B6]",
  cyan: "border-[#00E5FF]/35 bg-[#00E5FF]/10 text-[#00E5FF]",
  success: "border-[#00E676]/35 bg-[#00E676]/10 text-[#00E676]",
  warning: "border-[#FFB300]/35 bg-[#FFB300]/10 text-[#FFB300]",
  neutral: "border-[#262636] bg-[#1E1E2C] text-[#B7B7C5]",
};

export function Badge({
  children,
  variant = "neutral",
  className = "",
}: BadgeProps) {
  return (
    <span
      className={`inline-flex items-center gap-1.5 rounded-full border px-3 py-1 text-xs font-semibold tracking-wide ${VARIANT_CLASSES[variant]} ${className}`}
    >
      {children}
    </span>
  );
}
