import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // Produce .next/standalone so the Docker image only needs the server bundle.
  output: "standalone",
  poweredByHeader: false,
  reactStrictMode: true,
};

export default nextConfig;
