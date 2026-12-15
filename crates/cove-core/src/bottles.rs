// SPDX-License-Identifier: GPL-3.0-or-later

//! Messages in a bottle: notes to yourself that wash up in the notch when something happens, a time, an app opening
//! or a Wi-Fi network joined. Each platform watches its own apps and networks and asks `due` with what it saw.

use serde::{Deserialize, Serialize};

/// How many bottles are kept, read ones included until cleared.
pub const CAPACITY: usize = 100;
/// The longest note, in characters.
pub const MAX_TEXT: usize = 280;

/// When a bottle washes up.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Trigger {
    /// At this moment (ms since the epoch).
    At { ms: i64 },
    /// The next time this app comes to the front: matched on its id (bundle id, desktop id or exe name) or its
    /// name, case ignored.
    App { app: String },
    /// The next time this Wi-Fi network is joined, by its name.
    Wifi { ssid: String },
}

#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Bottle {
    pub id: u64,
    pub text: String,
    pub trigger: Trigger,
    pub created_ms: i64,
    /// When it washed up, or None while it is still out at sea.
    pub landed_ms: Option<i64>,
}

/// What a platform saw happen.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "kind", rename_all = "snake_case")]
pub enum Happening {
    /// Time passed: now is this.
    Tick { now_ms: i64 },
    /// This app came to the front.
    App { id: String, name: String, now_ms: i64 },
    /// This Wi-Fi network was joined.
    Wifi { ssid: String, now_ms: i64 },
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(default)]
pub struct Bottles {
    items: Vec<Bottle>,
    next_id: u64,
}

#[derive(Debug, Clone, Copy, PartialEq, Eq)]
pub enum AddError {
    Empty,
    Full,
}

impl Bottles {
    pub fn items(&self) -> &[Bottle] {
        &self.items
    }

    /// Bottles still at sea, soonest timed ones first.
    pub fn at_sea(&self) -> impl Iterator<Item = &Bottle> {
        self.items.iter().filter(|b| b.landed_ms.is_none())
    }

    /// Throws a new bottle; its id.
    pub fn add(&mut self, text: &str, trigger: Trigger, now_ms: i64) -> Result<u64, AddError> {
        let text: String = text.trim().chars().take(MAX_TEXT).collect();
        let trigger = match trigger {
            Trigger::App { app } if app.trim().is_empty() => return Err(AddError::Empty),
            Trigger::Wifi { ssid } if ssid.trim().is_empty() => return Err(AddError::Empty),
            Trigger::App { app } => Trigger::App { app: app.trim().to_owned() },
            Trigger::Wifi { ssid } => Trigger::Wifi { ssid: ssid.trim().to_owned() },
            at => at,
        };
        if text.is_empty() {
            return Err(AddError::Empty);
        }
        if self.items.len() >= CAPACITY {
            // Make room by forgetting the oldest read bottle; refuse when every one is still at sea.
            let Some(oldest) = self.items.iter().position(|b| b.landed_ms.is_some()) else {
                return Err(AddError::Full);
            };
            self.items.remove(oldest);
        }
        self.next_id += 1;
        let id = self.next_id;
        self.items.push(Bottle { id, text, trigger, created_ms: now_ms, landed_ms: None });
        Ok(id)
    }

    /// The bottles that wash up with `happening`, marked as landed; their ids, oldest first.
    pub fn due(&mut self, happening: &Happening) -> Vec<u64> {
        let now = match happening {
            Happening::Tick { now_ms } | Happening::App { now_ms, .. } | Happening::Wifi { now_ms, .. } => *now_ms,
        };
        let mut landed = Vec::new();
        for bottle in self.items.iter_mut().filter(|b| b.landed_ms.is_none()) {
            let lands = match (&bottle.trigger, happening) {
                (Trigger::At { ms }, _) => *ms <= now,
                (Trigger::App { app }, Happening::App { id, name, .. }) => {
                    id.eq_ignore_ascii_case(app) || name.eq_ignore_ascii_case(app)
                }
                (Trigger::Wifi { ssid }, Happening::Wifi { ssid: joined, .. }) => ssid == joined,
                _ => false,
            };
            if lands {
                bottle.landed_ms = Some(now);
                landed.push(bottle.id);
            }
        }
        landed
    }

    pub fn remove(&mut self, id: u64) -> bool {
        let before = self.items.len();
        self.items.retain(|b| b.id != id);
        self.items.len() != before
    }

    /// Forgets every bottle that has landed.
    pub fn clear_landed(&mut self) {
        self.items.retain(|b| b.landed_ms.is_none());
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn washes_up_on_time() {
        let mut b = Bottles::default();
        let id = b.add("Call the bank", Trigger::At { ms: 1000 }, 0).unwrap();
        assert!(b.due(&Happening::Tick { now_ms: 999 }).is_empty());
        assert_eq!(b.due(&Happening::Tick { now_ms: 1000 }), vec![id]);
        assert!(b.due(&Happening::Tick { now_ms: 2000 }).is_empty());
    }

    #[test]
    fn washes_up_on_app_and_wifi() {
        let mut b = Bottles::default();
        let figma = b.add("Export the icons", Trigger::App { app: "Figma".into() }, 0).unwrap();
        let office = b.add("Water the plant", Trigger::Wifi { ssid: "Studio 5G".into() }, 0).unwrap();
        assert!(b.due(&Happening::App { id: "com.apple.Safari".into(), name: "Safari".into(), now_ms: 1 }).is_empty());
        assert_eq!(b.due(&Happening::App { id: "com.figma.Desktop".into(), name: "figma".into(), now_ms: 2 }), vec![figma]);
        assert!(b.due(&Happening::Wifi { ssid: "studio 5g".into(), now_ms: 3 }).is_empty());
        assert_eq!(b.due(&Happening::Wifi { ssid: "Studio 5G".into(), now_ms: 4 }), vec![office]);
    }

    #[test]
    fn refuses_empty_notes() {
        let mut b = Bottles::default();
        assert_eq!(b.add("  ", Trigger::At { ms: 0 }, 0), Err(AddError::Empty));
        assert_eq!(b.add("hi", Trigger::App { app: " ".into() }, 0), Err(AddError::Empty));
    }

    #[test]
    fn keeps_room_by_forgetting_read_ones() {
        let mut b = Bottles::default();
        for i in 0..CAPACITY {
            b.add(&format!("n{i}"), Trigger::At { ms: 0 }, 0).unwrap();
        }
        assert_eq!(b.add("more", Trigger::At { ms: 5 }, 0), Err(AddError::Full));
        b.due(&Happening::Tick { now_ms: 1 });
        assert!(b.add("more", Trigger::At { ms: 5 }, 1).is_ok());
        assert_eq!(b.items().len(), CAPACITY);
    }

    #[test]
    fn round_trips_as_json() {
        let mut b = Bottles::default();
        b.add("x", Trigger::Wifi { ssid: "Home".into() }, 0).unwrap();
        let json = serde_json::to_string(&b).unwrap();
        assert!(json.contains("\"kind\":\"wifi\""));
        assert_eq!(serde_json::from_str::<Bottles>(&json).unwrap(), b);
    }
}
