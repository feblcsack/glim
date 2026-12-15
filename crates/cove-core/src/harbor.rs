// SPDX-License-Identifier: GPL-3.0-or-later

//! Harbor: Cove on your other computers, on the same network, sharing the clipboard and the files tray.
//!
//! Every platform does the networking its own way (Bonjour on macOS, Avahi on Linux, DNS-SD on Windows), all under
//! the service type [`SERVICE`] over TCP; what goes over the wire is defined here so they all agree:
//!
//! 1. Each Cove keeps one X25519 key pair ([`Identity`]).
//! 2. On connect each side sends a [`Hello`] in the clear: its name, system and public key, as one frame.
//! 3. Both derive the same session key (HKDF-SHA256 over the shared secret, salted with both public keys in order)
//!    and the same six digit [`code`]. The first time, both notches show the code and the user confirms they match;
//!    from then on the peer's public key is remembered and the code is not asked again.
//! 4. Every later frame is a [`Message`] as JSON, sealed with ChaCha20-Poly1305: 12 random bytes of nonce, then the
//!    ciphertext and its tag.
//!
//! A frame is a 4 byte big-endian length, then that many bytes, at most [`MAX_FRAME`].

use base64::Engine;
use base64::engine::general_purpose::STANDARD as B64;
use chacha20poly1305::aead::{Aead, KeyInit};
use chacha20poly1305::{ChaCha20Poly1305, Key, Nonce};
use hkdf::Hkdf;
use rand_core::{OsRng, RngCore};
use serde::{Deserialize, Serialize};
use sha2::Sha256;
use x25519_dalek::{PublicKey, StaticSecret};

/// The DNS-SD service type.
pub const SERVICE: &str = "_cove-harbor._tcp";
/// The protocol's version, in [`Hello`].
pub const VERSION: u32 = 1;
/// The largest frame: a 24 MB file and its encoding.
pub const MAX_FRAME: usize = 34 * 1024 * 1024;
/// The largest file sent whole.
pub const MAX_FILE: usize = 24 * 1024 * 1024;
const SALT: &[u8] = b"cove-harbor-v1";

#[derive(Debug, Clone, PartialEq, Eq)]
pub enum Error {
    BadKey,
    BadFrame,
    /// Sealed with another key, or changed on the way.
    Tampered,
}

/// This computer's key pair, as base64 for storing (the secret in the system's keychain where there is one).
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Identity {
    pub secret: String,
    pub public: String,
}

impl Identity {
    pub fn generate() -> Self {
        let secret = StaticSecret::random_from_rng(OsRng);
        let public = PublicKey::from(&secret);
        Self { secret: B64.encode(secret.to_bytes()), public: B64.encode(public.as_bytes()) }
    }
}

/// What each side says first.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Hello {
    pub version: u32,
    /// The computer's name, as its owner calls it.
    pub name: String,
    /// "macos", "windows" or "linux".
    pub os: String,
    pub public: String,
}

/// A session with one peer: the key both sides derived, and the code to compare.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Session {
    pub key: String,
    pub code: String,
}

fn key32(text: &str) -> Result<[u8; 32], Error> {
    B64.decode(text).ok().and_then(|v| v.try_into().ok()).ok_or(Error::BadKey)
}

/// The session between `mine` and the peer's public key. Both sides get the same key and code.
pub fn session(mine: &Identity, peer_public: &str) -> Result<Session, Error> {
    let secret = StaticSecret::from(key32(&mine.secret)?);
    let mine_public = key32(&mine.public)?;
    let peer = key32(peer_public)?;
    let shared = secret.diffie_hellman(&PublicKey::from(peer));
    if !shared.was_contributory() {
        return Err(Error::BadKey);
    }
    // Salt with both keys in a fixed order, so either side derives the same.
    let (a, b) = if mine_public <= peer { (mine_public, peer) } else { (peer, mine_public) };
    let mut salt = SALT.to_vec();
    salt.extend_from_slice(&a);
    salt.extend_from_slice(&b);
    let hk = Hkdf::<Sha256>::new(Some(&salt), shared.as_bytes());
    let mut key = [0u8; 32];
    let mut digits = [0u8; 4];
    hk.expand(b"key", &mut key).map_err(|_| Error::BadKey)?;
    hk.expand(b"code", &mut digits).map_err(|_| Error::BadKey)?;
    Ok(Session { key: B64.encode(key), code: code(u32::from_be_bytes(digits)) })
}

/// Six digits, grouped as "123 456" for reading aloud.
pub fn code(n: u32) -> String {
    let n = n % 1_000_000;
    format!("{:03} {:03}", n / 1000, n % 1000)
}

/// Seals `plain` with the session key: nonce, then ciphertext and tag.
pub fn seal(key: &str, plain: &[u8]) -> Result<Vec<u8>, Error> {
    let cipher = ChaCha20Poly1305::new(Key::from_slice(&key32(key)?));
    let mut nonce = [0u8; 12];
    OsRng.fill_bytes(&mut nonce);
    let sealed = cipher.encrypt(Nonce::from_slice(&nonce), plain).map_err(|_| Error::BadFrame)?;
    let mut out = nonce.to_vec();
    out.extend(sealed);
    Ok(out)
}

/// Opens a frame sealed with `seal`.
pub fn open(key: &str, frame: &[u8]) -> Result<Vec<u8>, Error> {
    if frame.len() < 12 + 16 {
        return Err(Error::BadFrame);
    }
    let cipher = ChaCha20Poly1305::new(Key::from_slice(&key32(key)?));
    cipher.decrypt(Nonce::from_slice(&frame[..12]), &frame[12..]).map_err(|_| Error::Tampered)
}

/// What peers send each other once sealed.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
#[serde(tag = "type", rename_all = "snake_case")]
pub enum Message {
    /// Text copied on the peer.
    Clip { text: String },
    /// A file dropped on the peer's tray: its name and bytes as base64.
    File { name: String, data: String },
    /// The user confirmed the code on their side.
    Paired,
    /// Still there.
    Ping,
}

/// A frame for `payload`: its length, then it.
pub fn frame(payload: &[u8]) -> Result<Vec<u8>, Error> {
    if payload.len() > MAX_FRAME {
        return Err(Error::BadFrame);
    }
    let mut out = (payload.len() as u32).to_be_bytes().to_vec();
    out.extend_from_slice(payload);
    Ok(out)
}

/// The length a frame header announces, if it is one Cove takes.
pub fn frame_length(header: [u8; 4]) -> Result<usize, Error> {
    let n = u32::from_be_bytes(header) as usize;
    if n > MAX_FRAME { Err(Error::BadFrame) } else { Ok(n) }
}

/// A file name safe to save in the tray: no folders, no hidden files, nothing empty.
pub fn safe_name(name: &str) -> String {
    let base = name.rsplit(['/', '\\']).next().unwrap_or_default();
    let cleaned: String = base
        .chars()
        .filter(|c| !c.is_control() && !matches!(c, ':' | '*' | '?' | '"' | '<' | '>' | '|'))
        .collect();
    let cleaned = cleaned.trim().trim_start_matches('.').to_owned();
    if cleaned.is_empty() { "file".into() } else { cleaned.chars().take(120).collect() }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn both_sides_agree() {
        let (a, b) = (Identity::generate(), Identity::generate());
        let sa = session(&a, &b.public).unwrap();
        let sb = session(&b, &a.public).unwrap();
        assert_eq!(sa, sb);
        assert_eq!(sa.code.len(), 7);
    }

    #[test]
    fn a_third_party_gets_another_code() {
        let (a, b, c) = (Identity::generate(), Identity::generate(), Identity::generate());
        assert_ne!(session(&a, &b.public).unwrap().key, session(&a, &c.public).unwrap().key);
    }

    #[test]
    fn seals_and_opens() {
        let (a, b) = (Identity::generate(), Identity::generate());
        let key = session(&a, &b.public).unwrap().key;
        let msg = serde_json::to_vec(&Message::Clip { text: "hello".into() }).unwrap();
        let sealed = seal(&key, &msg).unwrap();
        assert_eq!(open(&key, &sealed).unwrap(), msg);
        let mut bent = sealed.clone();
        bent[20] ^= 1;
        assert_eq!(open(&key, &bent), Err(Error::Tampered));
        let other = session(&a, &Identity::generate().public).unwrap().key;
        assert_eq!(open(&other, &sealed), Err(Error::Tampered));
    }

    #[test]
    fn rejects_bad_keys_and_frames() {
        let a = Identity::generate();
        assert_eq!(session(&a, "not base64"), Err(Error::BadKey));
        assert_eq!(session(&a, &B64.encode([0u8; 32])), Err(Error::BadKey));
        assert_eq!(open(&B64.encode([1u8; 32]), &[0; 10]), Err(Error::BadFrame));
        assert_eq!(frame_length((MAX_FRAME as u32 + 1).to_be_bytes()), Err(Error::BadFrame));
        assert_eq!(frame(b"ab").unwrap(), vec![0, 0, 0, 2, b'a', b'b']);
    }

    #[test]
    fn names_are_made_safe() {
        assert_eq!(safe_name("../../etc/passwd"), "passwd");
        assert_eq!(safe_name("C:\\Users\\x\\.ssh"), "ssh");
        assert_eq!(safe_name("   "), "file");
        assert_eq!(safe_name("photo 1.jpg"), "photo 1.jpg");
    }

    #[test]
    fn codes_are_six_digits() {
        assert_eq!(code(7), "000 007");
        assert_eq!(code(123_456_789), "456 789");
    }
}
