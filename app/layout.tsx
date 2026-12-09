import type { Metadata } from 'next';
import './globals.css';
import { Header } from '@/components/Header';
export const metadata: Metadata = { title: 'Youintu — Твоя платформа', description: 'Твоя платформа. Твои видео. Твой мир.' };
export default function RootLayout({ children }: Readonly<{children: React.ReactNode}>) {
  return <html lang="ru"><body><Header />{children}<footer className="footer">© {new Date().getFullYear()} Youintu · Твоя платформа. Твои видео. Твой мир.</footer></body></html>;
}
