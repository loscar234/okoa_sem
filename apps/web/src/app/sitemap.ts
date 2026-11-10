import type { MetadataRoute } from "next";

export default function sitemap(): MetadataRoute.Sitemap {
  const baseUrl =
    process.env.NEXT_PUBLIC_SITE_URL?.trim().replace(/\/+$/, "") ||
    "https://okoasem.app";

  const routes = [
    "",
    "/features",
    "/how-it-works",
    "/download",
    "/privacy",
    "/support",
  ];

  return routes.map((route) => ({
    url: `${baseUrl}${route}`,
    changeFrequency: route === "/download" ? "weekly" : "monthly",
    priority: route === "" || route === "/download" ? 1 : 0.8,
  }));
}
