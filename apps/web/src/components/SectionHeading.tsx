import { Badge } from "./Badge";

interface SectionHeadingProps {
  headingId?: string;
  eyebrow?: string;
  title: string;
  description?: string;
  align?: "left" | "center";
  eyebrowVariant?: "pink" | "cyan" | "neutral";
}

export function SectionHeading({
  headingId,
  eyebrow,
  title,
  description,
  align = "left",
  eyebrowVariant = "pink",
}: SectionHeadingProps) {
  const alignClass =
    align === "center" ? "mx-auto max-w-2xl text-center" : "max-w-2xl";

  return (
    <div className={alignClass}>
      {eyebrow && (
        <div className={align === "center" ? "mb-3 flex justify-center" : "mb-3"}>
          <Badge variant={eyebrowVariant}>{eyebrow}</Badge>
        </div>
      )}
      <h2
        id={headingId}
        className="text-2xl font-bold tracking-tight text-white sm:text-3xl"
      >
        {title}
      </h2>
      {description && (
        <p className="mt-3 text-base leading-relaxed text-[#B7B7C5]">
          {description}
        </p>
      )}
    </div>
  );
}
