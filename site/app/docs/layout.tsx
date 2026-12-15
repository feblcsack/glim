// SPDX-License-Identifier: GPL-3.0-or-later
import type {Metadata} from 'next';
import {DocsSidebar, DocsTop} from '@/components/DocsChrome';

export const metadata: Metadata = {title: 'Glim Docs'};

export default function DocsLayout({children}: {children: React.ReactNode}) {
  return (
    <div className="docs">
      <DocsTop />
      <div className="docs-body">
        <DocsSidebar />
        {children}
      </div>
    </div>
  );
}
