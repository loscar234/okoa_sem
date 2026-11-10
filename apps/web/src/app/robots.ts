import type { MetadataRoute } from "next";

export default function robots(): MetadataRoute.Robots {
  const baseUrl =
    process.env.NEXT_PUBLIC_SITE_URL?.trim().replace(/\/+$/, "") ||
    "https://okoasem.app";

  return {
    rules: {
      userAgent: "*",
      allow: ["/", "/features", "/how-it-works", "/download", "/privacy", "/support"],
    },
    sitemap: `${baseUrl}/sitemap.xml`,
  };
}
