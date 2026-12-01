import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "Word Shift",
  description: "Transforme un mot, une lettre à la fois."
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return (
    <html lang="fr">
      <body>{children}</body>
    </html>
  );
}
