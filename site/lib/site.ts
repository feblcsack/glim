// SPDX-License-Identifier: GPL-3.0-or-later
export const VERSION = '1.1.0';
export const OWNER = 'feblcsack';
export const NAME = 'glim';
export const REPO = `https://github.com/${OWNER}/${NAME}`;
export const RELEASES = `${REPO}/releases/latest`;
export const LINUX_INSTALL = `curl -fsSL https://raw.githubusercontent.com/${OWNER}/${NAME}/main/get.sh | bash`;
/** Always the newest release's disk image: the asset keeps its name from release to release. */
export const DOWNLOADS = {
  macos: `${REPO}/releases/latest/download/Glim.dmg`,
  /** Windows setup, copied under a fixed name by the release workflow. */
  windows: RELEASES, // becomes the direct Glim-Setup.exe link once a release carries it
};
export type Os = 'macos' | 'windows' | 'linux';
export function detectOs(): Os {
  if (typeof navigator === 'undefined') return 'macos';
  const p = `${navigator.platform} ${navigator.userAgent}`.toLowerCase();
  // A phone or tablet can't run Glim: show the Mac's download, the app people most often look for from one.
  if (/android|iphone|ipad|ipod|mobile/.test(p)) return 'macos';
  if (p.includes('win')) return 'windows';
  if (p.includes('linux') || p.includes('x11')) return 'linux';
  return 'macos';
}
