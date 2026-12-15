// The site is served by Vercel (glim-notch.vercel.app): pages are prerendered, and /api/numbers asks GitHub for
// the download and star counts on the server, cached for ten minutes.
export default {
  images: {unoptimized: true},
  trailingSlash: true,
  // The repo root has its own package.json (the GNOME extension's tests); the site is its own project.
  turbopack: {root: import.meta.dirname},
};
