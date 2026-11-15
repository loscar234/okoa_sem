import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  images: {
    unoptimized: true,
  },
  async rewrites() {
    const apiUrl =
      process.env.NEXT_PUBLIC_API_URL?.trim() || "http://127.0.0.1:3000";
    return [
      {
        source: "/auth/admin/:path*",
        destination: `${apiUrl}/auth/admin/:path*`,
      },
      {
        source: "/admin/auth/:path*",
        destination: `${apiUrl}/admin/auth/:path*`,
      },
    ];
  },
};

export default nextConfig;
