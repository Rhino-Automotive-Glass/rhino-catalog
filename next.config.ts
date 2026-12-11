import type { NextConfig } from "next";

const nextConfig: NextConfig = {
  // The old rhino-catalog.vercel.app address sends every page to the same path on
  // catalog.app.rhinoautoglass.mx, in the shared zone where one sign-in
  // covers every Rhino app. /api/* stays served here: a CORS preflight cannot
  // follow a redirect. Temporary (307), so browsers don't cache it for good.
  async redirects() {
    return [
      {
        source: "/:path((?!api/).*)",
        has: [{ type: "host", value: "rhino-catalog\\.vercel\\.app" }],
        destination: "https://catalog.app.rhinoautoglass.mx/:path*",
        permanent: false,
      },
    ];
  },
  images: {
    qualities: [75, 90],
    localPatterns: [
      {
        pathname: "/api/catalog-image",
      },
      {
        pathname: "/brands/**",
      },
      {
        pathname: "/uploads/products/**",
      },
      {
        pathname: "/rhino-logo.png",
      },
      {
        pathname: "/parabrisas-medallones-van-camioneta-autobuses.webp",
      },
    ],
    remotePatterns: [
      {
        protocol: "https",
        hostname: "*.public.blob.vercel-storage.com",
      },
    ],
  },
};

export default nextConfig;
