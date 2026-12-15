// Static export for GitHub Pages: `npm run build` writes out/. NEXT_PUBLIC_BASE_PATH is /cove there.
const base = process.env.NEXT_PUBLIC_BASE_PATH ?? '';

export default {
  output: 'export',
  basePath: base,
  images: {unoptimized: true},
  trailingSlash: true,
  // The repo root has its own package.json (the GNOME extension's tests); the site is its own project.
  turbopack: {root: import.meta.dirname},
};
