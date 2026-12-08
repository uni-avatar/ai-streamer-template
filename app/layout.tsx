import type { Metadata } from "next";
import Link from "next/link";
import "./globals.css";

export const metadata: Metadata = {
  title: {
    default: "AI Streamers — live AI host template",
    template: "%s · AI Streamers",
  },
  description:
    "A Next.js template for an AI host list and real-time embedded voice calls.",
};

export default function RootLayout({
  children,
}: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="en">
      <body>
        <header className="site-header">
          <Link href="/" className="brand">
            {/* Plain img keeps the template free of image-domain config. */}
            {/* eslint-disable-next-line @next/next/no-img-element */}
            <img src="/logo.svg" alt="" width={30} height={30} />
            <span>AI Streamers</span>
          </Link>
          <a
            className="header-link"
            href="https://github.com/uni-avatar/ai-streamer-template"
          >
            Template on GitHub
          </a>
        </header>

        {children}

        <footer className="site-footer">
          <span>MIT licensed · uni-avatar</span>
          <span>
            Host data and calls are provided by the uni-avatar embed platform.
          </span>
        </footer>
      </body>
    </html>
  );
}
