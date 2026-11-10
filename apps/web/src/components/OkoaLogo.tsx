import Image from "next/image";
import Link from "next/link";

interface OkoaLogoProps {
  showSubtitle?: boolean;
  size?: "sm" | "md";
}

export function OkoaLogo({
  showSubtitle = false,
  size = "md",
}: OkoaLogoProps) {
  const iconDim = size === "sm" ? 36 : 42;

  return (
    <Link
      href="/"
      className="inline-flex items-center gap-3 rounded-xl focus-visible:outline-2 focus-visible:outline-[#F472B6]"
    >
      <span className="relative flex shrink-0 items-center justify-center overflow-hidden rounded-xl border border-[#262636] bg-[#15151F] shadow-[0_0_20px_rgba(236,72,153,0.22)]">
        <Image
          src="/brand/okoa-sem-icon.png"
          alt="OKOA SEM app icon"
          width={iconDim}
          height={iconDim}
          priority
          className="object-cover"
        />
      </span>
      <span className="flex flex-col leading-tight">
        <span className="text-base font-bold tracking-wider text-white sm:text-lg">
          OKOA <span className="text-[#F472B6]">SEM</span>
        </span>
        {showSubtitle && (
          <span className="text-[11px] font-medium text-[#B7B7C5]">
            Android Focus &amp; Discipline
          </span>
        )}
      </span>
    </Link>
  );
}
