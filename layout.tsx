import type { Metadata } from "next";
import "./globals.css";

export const metadata: Metadata = {
  title: "WAXER — your space on the internet",
  description: "Персональные профили, музыка, любимые вещи и заметки."
};

export default function RootLayout({ children }: Readonly<{ children: React.ReactNode }>) {
  return <html lang="ru"><body>{children}</body></html>;
}