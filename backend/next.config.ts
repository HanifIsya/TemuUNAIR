import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Backend murni API: tidak ada halaman UI.
  poweredByHeader: false,
  reactStrictMode: true,
  // pg & bcryptjs dijalankan di runtime Node, jangan di-bundle.
  serverExternalPackages: ["pg", "bcryptjs"],
};

export default nextConfig;
