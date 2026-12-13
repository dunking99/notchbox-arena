import type { Metadata } from "next";
import type { ReactNode } from "react";
import "./globals.css";

export const metadata: Metadata = {
  title: "NotchBox Design Lab — Claude Weekly Usage",
  description: "Twelve distinct visual studies for a calm, glanceable Claude weekly-usage tile in NotchBox.",
};

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en">
      <body>{children}</body>
    </html>
  );
}
