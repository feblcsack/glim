// SPDX-License-Identifier: GPL-3.0-or-later
import type {Metadata, Viewport} from 'next';
import localFont from 'next/font/local';
import {Transition} from '@/components/Transition';
import {Glass} from '@/components/Glass';
import './tokens.css';
import './globals.css';

const geist = localFont({src: '../public/fonts/Geist.woff2', variable: '--font-ui', weight: '100 900', display: 'swap'});
const mono = localFont({src: '../public/fonts/GeistMono-Regular.woff2', variable: '--font-code', display: 'swap'});
const pixel = localFont({src: '../public/fonts/DepartureMono-Regular.woff2', variable: '--font-figure', display: 'swap'});

export const metadata: Metadata = {
  title: 'Glim · a jellyfish in your notch',
  metadataBase: new URL('https://glim-notch.vercel.app'),
  icons: {icon: '/icon-64.png', apple: '/apple-touch-icon.png'},
  description: 'Glim is a free notch app for Mac: music and lyrics, focus, your day, a shelf for files, Claude Code and Codex, weather, and 8-bit eyes that show what you are up to.',
  openGraph: {title: 'Glim', description: 'A jellyfish in your notch. Free for Mac.', type: 'website', images: ['/og.png']},
};

export const viewport: Viewport = {themeColor: '#0B0F12'};

export default function RootLayout({children}: {children: React.ReactNode}) {
  return (
    <html lang="en" className={`${geist.variable} ${mono.variable} ${pixel.variable}`}>
      <body>{children}<Transition /><Glass /></body>
    </html>
  );
}
