// SPDX-License-Identifier: GPL-3.0-or-later

//! Low tide: while you present, share your screen or watch something full screen, the island draws back to a thin
//! line at the top and only what cannot wait comes through. Each platform reports what it sees; this decides.

use serde::{Deserialize, Serialize};

/// What a platform sees on the display the island is on.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct Sight {
    /// The app in front covers the whole display (a video, a game, a full-screen space).
    pub fullscreen: bool,
    /// A presentation is running (Keynote, PowerPoint, Impress, Google Slides in present mode).
    pub presenting: bool,
    /// The screen is being shared or recorded.
    pub sharing: bool,
}

/// Which of those draw the tide back: the user's settings.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct Rules {
    pub enabled: bool,
    pub on_fullscreen: bool,
    pub on_presenting: bool,
    pub on_sharing: bool,
}

impl Default for Rules {
    fn default() -> Self {
        Self { enabled: true, on_fullscreen: true, on_presenting: true, on_sharing: true }
    }
}

/// Whether the island is at low tide.
pub fn is_low(sight: &Sight, rules: &Rules) -> bool {
    rules.enabled
        && ((rules.on_fullscreen && sight.fullscreen)
            || (rules.on_presenting && sight.presenting)
            || (rules.on_sharing && sight.sharing))
}

/// Kinds of alert Cove shows.
#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "snake_case")]
pub enum Alert {
    Call,
    AgentAsks,
    BatteryCritical,
    Meeting,
    Bottle,
    Notification,
    Volume,
    Brightness,
    CapsLock,
    Charging,
    Media,
    Other,
}

/// Whether `alert` comes through at low tide. When sharing, nothing private does: a notification or a bottle could
/// show on the shared screen, so only a call, an agent's question and a critical battery break through.
pub fn breaks_through(alert: Alert, sight: &Sight) -> bool {
    match alert {
        Alert::Call | Alert::AgentAsks | Alert::BatteryCritical => true,
        Alert::Meeting => !sight.sharing,
        _ => false,
    }
}

/// Fullscreen apps that are presentations, by bundle id, desktop id or exe name (lowercase).
pub fn is_presentation_app(id: &str) -> bool {
    let id = id.to_ascii_lowercase();
    ["com.apple.iwork.keynote", "com.microsoft.powerpoint", "powerpnt.exe", "libreoffice-impress", "org.libreoffice.impress"]
        .iter()
        .any(|known| id == *known)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn low_only_when_a_rule_matches() {
        let rules = Rules::default();
        assert!(!is_low(&Sight::default(), &rules));
        assert!(is_low(&Sight { fullscreen: true, ..Sight::default() }, &rules));
        let off = Rules { on_fullscreen: false, ..Rules::default() };
        assert!(!is_low(&Sight { fullscreen: true, ..Sight::default() }, &off));
        assert!(!is_low(&Sight { sharing: true, ..Sight::default() }, &Rules { enabled: false, ..Rules::default() }));
    }

    #[test]
    fn only_urgent_breaks_through() {
        let present = Sight { presenting: true, ..Sight::default() };
        let share = Sight { sharing: true, ..Sight::default() };
        assert!(breaks_through(Alert::AgentAsks, &share));
        assert!(breaks_through(Alert::Meeting, &present));
        assert!(!breaks_through(Alert::Meeting, &share));
        assert!(!breaks_through(Alert::Notification, &present));
        assert!(!breaks_through(Alert::Bottle, &present));
    }

    #[test]
    fn knows_presentation_apps() {
        assert!(is_presentation_app("com.apple.iWork.Keynote"));
        assert!(is_presentation_app("POWERPNT.EXE"));
        assert!(!is_presentation_app("com.apple.Safari"));
    }
}
