// SPDX-License-Identifier: GPL-3.0-or-later

//! Pip, the pixel hermit crab that lives at the edge of the notch. What it does follows what Cove knows, in a fixed
//! order of importance, so every platform shows the same mood for the same moment. Platforms draw the sprite frames
//! (`design/sprites/pip.png`, 16×16 cells, one row per mood) and ask here which mood and frame to show.

use serde::{Deserialize, Serialize};

/// What Pip is doing.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Mood {
    /// Nothing going on: sits, blinks now and then.
    Idle,
    /// Do Not Disturb, low tide or late at night: tucked into its shell.
    Sleep,
    /// Music playing: sways to it.
    Dance,
    /// A focus session running: still, eyes on the work.
    Focus,
    /// A focus session or an agent's task just finished: a short cheer.
    Cheer,
    /// An agent asks for permission or a call rings: peeks out, looking up at the alert.
    Peek,
    /// A message in a bottle washed up: holds it up.
    Bottle,
}

impl Mood {
    /// The sprite sheet's row for this mood.
    pub fn row(self) -> u32 {
        self as u32
    }

    /// Frames in its row, and how long each shows (ms).
    pub fn frames(self) -> (u32, u32) {
        match self {
            Self::Idle => (4, 600),
            Self::Sleep => (2, 1200),
            Self::Dance => (4, 240),
            Self::Focus => (2, 1500),
            Self::Cheer => (6, 120),
            Self::Peek => (3, 400),
            Self::Bottle => (4, 300),
        }
    }

    /// Whether the mood moves on its own. Only moods that answer something live loop (dance with the music, a
    /// cheer once); idle blinks rarely; the rest hold their first frame still.
    pub fn loops(self) -> bool {
        matches!(self, Self::Dance | Self::Peek)
    }
}

/// What Cove knows right now, as far as Pip cares.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct Scene {
    pub do_not_disturb: bool,
    pub low_tide: bool,
    pub playing: bool,
    pub focusing: bool,
    /// An agent asks, or a call rings.
    pub asked: bool,
    /// A bottle washed up and is not read yet.
    pub bottle: bool,
    /// When something just finished (focus or an agent), in ms since the epoch.
    pub finished_at_ms: Option<i64>,
    /// The local hour, 0..23.
    pub hour: u8,
}

/// How long a cheer lasts.
pub const CHEER_MS: i64 = 2400;

/// The mood for `scene` at `now_ms`, most important first.
pub fn mood(scene: &Scene, now_ms: i64) -> Mood {
    if scene.asked {
        return Mood::Peek;
    }
    if scene.finished_at_ms.is_some_and(|at| (0..CHEER_MS).contains(&(now_ms - at))) {
        return Mood::Cheer;
    }
    if scene.bottle {
        return Mood::Bottle;
    }
    if scene.do_not_disturb || scene.low_tide {
        return Mood::Sleep;
    }
    if scene.focusing {
        return Mood::Focus;
    }
    if scene.playing {
        return Mood::Dance;
    }
    if scene.hour < 6 {
        return Mood::Sleep;
    }
    Mood::Idle
}

/// The frame of `mood` to show `elapsed_ms` after it began. Idle blinks once every few seconds (frames 1..3 are the
/// blink), still moods stay on frame 0, a cheer plays once and rests on its last frame.
pub fn frame(mood: Mood, elapsed_ms: i64) -> u32 {
    let (count, each) = mood.frames();
    let elapsed = elapsed_ms.max(0) as u64;
    let step = (elapsed / u64::from(each)) as u32;
    match mood {
        Mood::Idle => {
            let cycle = step % 10;
            if cycle >= 10 - (count - 1) { cycle - (10 - count) } else { 0 }
        }
        Mood::Cheer | Mood::Bottle => step.min(count - 1),
        _ if mood.loops() => step % count,
        _ => 0,
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn asking_comes_first() {
        let scene = Scene { asked: true, do_not_disturb: true, playing: true, ..Scene::default() };
        assert_eq!(mood(&scene, 0), Mood::Peek);
    }

    #[test]
    fn cheers_then_rests() {
        let scene = Scene { finished_at_ms: Some(1000), playing: true, hour: 12, ..Scene::default() };
        assert_eq!(mood(&scene, 1500), Mood::Cheer);
        assert_eq!(mood(&scene, 1000 + CHEER_MS), Mood::Dance);
    }

    #[test]
    fn sleeps_in_quiet_moments() {
        assert_eq!(mood(&Scene { do_not_disturb: true, hour: 12, ..Scene::default() }, 0), Mood::Sleep);
        assert_eq!(mood(&Scene { hour: 3, ..Scene::default() }, 0), Mood::Sleep);
        assert_eq!(mood(&Scene { hour: 9, ..Scene::default() }, 0), Mood::Idle);
    }

    #[test]
    fn frames_stay_in_range() {
        for mood in [Mood::Idle, Mood::Sleep, Mood::Dance, Mood::Focus, Mood::Cheer, Mood::Peek, Mood::Bottle] {
            for t in (0..20_000).step_by(37) {
                assert!(frame(mood, t) < mood.frames().0, "{mood:?} at {t}");
            }
        }
        assert_eq!(frame(Mood::Focus, 9_999), 0);
        assert_eq!(frame(Mood::Cheer, 99_999), 5);
    }
}
