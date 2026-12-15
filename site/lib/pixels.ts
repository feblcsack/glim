// SPDX-License-Identifier: GPL-3.0-or-later
// Pixel drawings for the site: Glim (exported from the Mac app by `Cove --export-glim`) and 12×12 icons for each
// thing the island keeps.
import glim from '../public/glim.json';

export type Sprite = string[];
export const GLIM = glim as unknown as {size: number; palette: Record<string, string>; moods: {name: string; label: string; frames: Sprite[]}[]};

/** Pip's old mood names still work: they map onto Glim's. */
const ALIASES: Record<string, string> = {sleep: 'asleep', focus: 'focused', peek: 'surprised', bottle: 'curious'};

export function glimFrames(mood: string): Sprite[] {
  const name = ALIASES[mood] ?? mood;
  return GLIM.moods.find(m => m.name === name)?.frames ?? GLIM.moods[0].frames;
}

/** Letters: K ink, S sea glass, D deep sea, W white, C coral, Y sand, B sky. */
export const ICON_PALETTE: Record<string, string> = {
  K: '#0E1A20', S: '#5ED3B1', D: '#2E8F76', W: '#FFFFFF', C: '#E5766B', Y: '#E6B65C', B: '#7FB4D6', G: '#9AA7AD',
};

export const ICONS: Record<string, Sprite> = {
  music: [
    '............', '.....KKKKKK.', '.....KSSSSK.', '.....K....K.', '.....K....K.', '.....K....K.',
    '.....K....K.', '..KKKK..KKKK', '.KSSSK.KSSSK', '.KSSSK.KSSSK', '..KKK...KKK.', '............'],
  timer: [
    '....KKKK....', '.....KK.....', '...KKKKKK...', '..KSSSSSSK..', '.KSSSKSSSSK.', '.KSSSKSSSSK.',
    '.KSSSKKKSSK.', '.KSSSSSSSSK.', '.KSSSSSSSSK.', '..KSSSSSSK..', '...KKKKKK...', '............'],
  calendar: [
    '..K.....K...', '.KKKKKKKKKK.', '.KCCCCCCCCK.', '.KKKKKKKKKK.', '.KWWWWWWWWK.', '.KWKWWKWWKK.',
    '.KWWWWWWWWK.', '.KWKWWKWSSK.', '.KWWWWWWSSK.', '.KWWWWWWWWK.', '.KKKKKKKKKK.', '............'],
  clipboard: [
    '....KKKK....', '..KKKYYKKK..', '..KYYYYYYK..', '..KWWWWWWK..', '..KWKKKKWK..', '..KWWWWWWK..',
    '..KWKKKWWK..', '..KWWWWWWK..', '..KWKKKKWK..', '..KWWWWWWK..', '..KKKKKKKK..', '............'],
  bottle: [
    '.....YY.....', '.....KK.....', '....KBBK....', '....KBBK....', '...KBBBBK...', '..KBWWWWBK..',
    '..KBWKKWBK..', '..KBWWWWBK..', '..KBBBBBBK..', '..KBBBBBBK..', '...KKKKKK...', '............'],
  harbor: [
    '.....KK.....', '....KYYK....', '....KKKK....', '....KCCK....', '....KWWK....', '...KCCCCK...',
    '...KWWWWK...', '...KCCCCK...', '..KWWWWWWK..', '.SSSSSSSSSS.', 'SDSSDSSDSSDS', '............'],
  agents: [
    '............', 'KKKKKKKKKKKK', 'KGGGGGGGGGGK', 'KKKKKKKKKKKK', 'KK.........K', 'K.KK.......K',
    'K...KK.....K', 'K.KK.......K', 'K.....SSSS.K', 'K..........K', 'KKKKKKKKKKKK', '............'],
  tide: [
    '............', '............', '............', '...SS.......', '..SSSS...SS.', '.SSDDSS.SSSS',
    'SSDDDDSSSDDS', 'DDDDDDDDDDDD', 'DSDDSDDDSDDS', 'DDDDDDDDDDDD', '............', '............'],
};
