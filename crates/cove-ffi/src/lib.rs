// SPDX-License-Identifier: GPL-3.0-or-later

//! Cove's core for the macOS app, so lyrics, the timer, tasks, the tide line, Pip, bottles, low tide, Harbor and the
//! agents' hooks behave there exactly as on Linux and Windows. One C function: `cove_call(method, args)` with args
//! and the answer as JSON (`{"ok": …}` or `{"error": "…"}`), and `cove_free` for the answer. State lives on the
//! Swift side and is passed in and back out, so nothing here is kept between calls.

use std::ffi::{CStr, CString, c_char};

use base64::Engine;
use base64::engine::general_purpose::STANDARD as B64;
use cove_core::agents::{hooks, payload};
use cove_core::bottles::{Bottles, Happening, Trigger};
use cove_core::companion::{self, Scene};
use cove_core::harbor::{self, Identity};
use cove_core::low_tide::{self, Alert, Rules, Sight};
use cove_core::pomodoro::{Pomodoro, PomodoroConfig, TimerState};
use cove_core::reminders::Reminders;
use cove_core::todo::TodoList;
use cove_core::{battery, lrc, tide, track};
use serde::de::DeserializeOwned;
use serde_json::{Value, json};

type Answer = Result<Value, String>;

fn arg<T: DeserializeOwned>(args: &Value, key: &str) -> Result<T, String> {
    serde_json::from_value(args.get(key).cloned().unwrap_or(Value::Null)).map_err(|e| format!("{key}: {e}"))
}

fn opt<T: DeserializeOwned + Default>(args: &Value, key: &str) -> Result<T, String> {
    match args.get(key) {
        None | Some(Value::Null) => Ok(T::default()),
        Some(v) => serde_json::from_value(v.clone()).map_err(|e| format!("{key}: {e}")),
    }
}

fn to(v: impl serde::Serialize) -> Answer {
    serde_json::to_value(v).map_err(|e| e.to_string())
}

fn pomodoro(method: &str, args: &Value) -> Answer {
    let config: PomodoroConfig = opt(args, "config")?;
    let state: TimerState = opt(args, "state")?;
    let now: i64 = arg(args, "now")?;
    let mut timer = Pomodoro::restore(config, state);
    let transition = match method {
        "start" => {
            timer.start(now);
            None
        }
        "pause" => {
            timer.pause(now);
            None
        }
        "stop" => {
            timer.stop();
            None
        }
        "skip" => timer.skip(now),
        "tick" => timer.tick(now),
        "view" => None,
        _ => return Err(format!("pomodoro.{method}?")),
    };
    Ok(json!({
        "state": to(timer.state())?,
        "view": to(timer.view(now))?,
        "finished": transition.map(|t| to(t.finished)).transpose()?,
    }))
}

fn todo(method: &str, args: &Value) -> Answer {
    let mut list: TodoList = opt(args, "list")?;
    let result = match method {
        "add" => to(list.add(&arg::<String>(args, "title")?))?,
        "set_done" => to(list.set_done(arg(args, "id")?, arg(args, "done")?, arg(args, "now")?))?,
        "rename" => to(list.rename(arg(args, "id")?, &arg::<String>(args, "title")?))?,
        "remove" => to(list.remove(arg(args, "id")?))?,
        "clear_done" => {
            list.clear_done();
            Value::Null
        }
        _ => return Err(format!("todo.{method}?")),
    };
    Ok(json!({"list": to(list)?, "result": result}))
}

fn reminders(method: &str, args: &Value) -> Answer {
    let mut list: Reminders = opt(args, "list")?;
    let result = match method {
        "add" => to(list.add(&arg::<String>(args, "text")?, arg(args, "due")?))?,
        "dismiss" => to(list.dismiss(arg(args, "id")?))?,
        _ => return Err(format!("reminders.{method}?")),
    };
    Ok(json!({"list": to(list)?, "result": result}))
}

fn bottles(method: &str, args: &Value) -> Answer {
    let mut list: Bottles = opt(args, "list")?;
    let result = match method {
        "add" => {
            let trigger: Trigger = arg(args, "trigger")?;
            match list.add(&arg::<String>(args, "text")?, trigger, arg(args, "now")?) {
                Ok(id) => json!(id),
                Err(e) => return Err(format!("{e:?}")),
            }
        }
        "due" => to(list.due(&arg::<Happening>(args, "happening")?))?,
        "remove" => to(list.remove(arg(args, "id")?))?,
        "clear_landed" => {
            list.clear_landed();
            Value::Null
        }
        _ => return Err(format!("bottles.{method}?")),
    };
    Ok(json!({"list": to(list)?, "result": result}))
}

fn harbor(method: &str, args: &Value) -> Answer {
    let e = |e: harbor::Error| format!("{e:?}");
    match method {
        "identity" => to(Identity::generate()),
        "session" => to(harbor::session(&arg(args, "identity")?, &arg::<String>(args, "peer")?).map_err(e)?),
        "seal" => {
            let plain = B64.decode(arg::<String>(args, "data")?).map_err(|x| x.to_string())?;
            Ok(json!(B64.encode(harbor::seal(&arg::<String>(args, "key")?, &plain).map_err(e)?)))
        }
        "open" => {
            let sealed = B64.decode(arg::<String>(args, "data")?).map_err(|x| x.to_string())?;
            Ok(json!(B64.encode(harbor::open(&arg::<String>(args, "key")?, &sealed).map_err(e)?)))
        }
        "safe_name" => Ok(json!(harbor::safe_name(&arg::<String>(args, "name")?))),
        "constants" => Ok(json!({"service": harbor::SERVICE, "version": harbor::VERSION,
            "max_frame": harbor::MAX_FRAME, "max_file": harbor::MAX_FILE})),
        _ => Err(format!("harbor.{method}?")),
    }
}

fn agents(method: &str, args: &Value) -> Answer {
    let ai: String = opt(args, "ai")?;
    let payload_v: Value = opt(args, "payload")?;
    let pids: Vec<u32> = opt(args, "pids")?;
    let spec = match ai.as_str() {
        "codex" => &hooks::CODEX,
        _ => &hooks::CLAUDE,
    };
    match method {
        "asks" => Ok(json!(payload::asks(&payload_v))),
        "request" => to(payload::request(&ai, &payload_v, || pids.clone())),
        "event" => to(payload::event_of(Some(ai.as_str()).filter(|a| !a.is_empty()), &payload_v, || pids.clone())),
        "decision" => to(payload::decision(&ai, &arg::<String>(args, "answer")?, &payload_v)),
        "hooked_in" => Ok(json!(hooks::hooked_in(opt::<Option<String>>(args, "text")?.as_deref(), spec))),
        "install" | "uninstall" => {
            let old: Option<String> = opt(args, "text")?;
            let mut settings = hooks::parse(old.as_deref()).map_err(|x| x.to_string())?;
            let changed = if method == "install" {
                let command: String = arg(args, "command")?;
                let extra: Vec<String> = opt(args, "args")?;
                let extra: Vec<&str> = extra.iter().map(String::as_str).collect();
                let hook = hooks::Hook { command: &command, args: &extra };
                hooks::add_hooks(&mut settings, &hook, spec).map_err(|x| x.to_string())?
            } else {
                hooks::remove_hooks(&mut settings, spec)
            };
            let text = hooks::render(&settings, old.as_deref()).map_err(|x| x.to_string())?;
            Ok(json!({"changed": changed, "text": text}))
        }
        _ => Err(format!("agents.{method}?")),
    }
}

fn dispatch(method: &str, args: &Value) -> Answer {
    let (group, name) = method.split_once('.').unwrap_or((method, ""));
    match group {
        "tide" => match name {
            "cells" => to(tide::cells(arg(args, "columns")?, arg(args, "rows")?, arg(args, "level")?, opt(args, "phase")?)),
            _ => Err(format!("{method}?")),
        },
        "lrc" => match name {
            "parse" => to(lrc::parse(&arg::<String>(args, "source")?)),
            "plain" => to(lrc::plain(&arg::<String>(args, "source")?)),
            _ => Err(format!("{method}?")),
        },
        "track" => match name {
            "search_terms" => to(track::search_terms(&arg::<String>(args, "title")?, &arg::<String>(args, "artist")?)),
            _ => Err(format!("{method}?")),
        },
        "battery" => match name {
            "low_level" => to(battery::low_level(arg(args, "before")?, arg(args, "now")?, opt(args, "warned")?)),
            _ => Err(format!("{method}?")),
        },
        "companion" => {
            let scene: Scene = opt(args, "scene")?;
            let now: i64 = arg(args, "now")?;
            let mood = companion::mood(&scene, now);
            let (frames, each) = mood.frames();
            let elapsed: i64 = opt(args, "elapsed")?;
            Ok(json!({"mood": to(mood)?, "row": mood.row(), "frames": frames, "each": each,
                "loops": mood.loops(), "frame": companion::frame(mood, elapsed)}))
        }
        "low_tide" => match name {
            "is_low" => Ok(json!(low_tide::is_low(&opt::<Sight>(args, "sight")?, &opt::<Rules>(args, "rules")?))),
            "breaks_through" => Ok(json!(low_tide::breaks_through(arg::<Alert>(args, "alert")?, &opt::<Sight>(args, "sight")?))),
            "is_presentation_app" => Ok(json!(low_tide::is_presentation_app(&arg::<String>(args, "id")?))),
            _ => Err(format!("{method}?")),
        },
        "pomodoro" => pomodoro(name, args),
        "todo" => todo(name, args),
        "reminders" => reminders(name, args),
        "bottles" => bottles(name, args),
        "harbor" => harbor(name, args),
        "agents" => agents(name, args),
        _ => Err(format!("{method}?")),
    }
}

/// Calls `method` with `args` (JSON). The answer is JSON, `{"ok": …}` or `{"error": "…"}`; free it with
/// `cove_free`. Null pointers or text that is not UTF-8 answer an error.
///
/// # Safety
/// `method` and `args` are null or point to NUL-terminated strings that stay valid for the call.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn cove_call(method: *const c_char, args: *const c_char) -> *mut c_char {
    let read = |p: *const c_char| {
        if p.is_null() {
            None
        } else {
            // SAFETY: the caller promises a NUL-terminated string.
            unsafe { CStr::from_ptr(p) }.to_str().ok()
        }
    };
    let answer = match (read(method), read(args)) {
        (Some(method), Some(args)) => match serde_json::from_str::<Value>(if args.is_empty() { "{}" } else { args }) {
            Ok(args) => std::panic::catch_unwind(|| dispatch(method, &args)).unwrap_or_else(|_| Err("panicked".into())),
            Err(e) => Err(format!("args: {e}")),
        },
        _ => Err("method and args must be UTF-8 text".into()),
    };
    let out = match answer {
        Ok(v) => json!({"ok": v}),
        Err(e) => json!({"error": e}),
    };
    CString::new(out.to_string()).unwrap_or_default().into_raw()
}

/// Frees an answer from `cove_call`.
///
/// # Safety
/// `answer` is null or came from `cove_call` and is freed once.
#[unsafe(no_mangle)]
pub unsafe extern "C" fn cove_free(answer: *mut c_char) {
    if !answer.is_null() {
        // SAFETY: it came from `CString::into_raw` in `cove_call`.
        drop(unsafe { CString::from_raw(answer) });
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    fn call(method: &str, args: Value) -> Value {
        let m = CString::new(method).unwrap();
        let a = CString::new(args.to_string()).unwrap();
        let out = unsafe { cove_call(m.as_ptr(), a.as_ptr()) };
        let v: Value = serde_json::from_str(unsafe { CStr::from_ptr(out) }.to_str().unwrap()).unwrap();
        unsafe { cove_free(out) };
        v
    }

    #[test]
    fn answers_and_errors() {
        assert_eq!(call("tide.cells", json!({"columns": 2, "rows": 1, "level": 1.0}))["ok"], json!([true, true]));
        assert!(call("nope", json!({}))["error"].is_string());
        assert!(call("tide.cells", json!({}))["error"].is_string());
    }

    #[test]
    fn timer_round_trip() {
        let started = call("pomodoro.start", json!({"now": 0}));
        let state = started["ok"]["state"].clone();
        assert_eq!(started["ok"]["view"]["phase"], "focus");
        let later = call("pomodoro.tick", json!({"now": 25 * 60 * 1000 + 1, "state": state}));
        assert_eq!(later["ok"]["finished"], "focus");
    }

    #[test]
    fn bottles_and_tasks() {
        let added = call("bottles.add", json!({"text": "Hi", "trigger": {"kind": "at", "ms": 5}, "now": 0}));
        let list = added["ok"]["list"].clone();
        let due = call("bottles.due", json!({"list": list, "happening": {"kind": "tick", "now_ms": 9}}));
        assert_eq!(due["ok"]["result"], json!([1]));
        let todo = call("todo.add", json!({"title": "Ship Cove"}));
        assert_eq!(todo["ok"]["result"], json!(1));
    }

    #[test]
    fn harbor_round_trip() {
        let a = call("harbor.identity", json!({}))["ok"].clone();
        let b = call("harbor.identity", json!({}))["ok"].clone();
        let sa = call("harbor.session", json!({"identity": a, "peer": b["public"]}))["ok"].clone();
        let sb = call("harbor.session", json!({"identity": b, "peer": a["public"]}))["ok"].clone();
        assert_eq!(sa, sb);
        let sealed = call("harbor.seal", json!({"key": sa["key"], "data": B64.encode("hey")}))["ok"].clone();
        let opened = call("harbor.open", json!({"key": sb["key"], "data": sealed}))["ok"].clone();
        assert_eq!(opened, json!(B64.encode("hey")));
    }

    #[test]
    fn installs_claude_hooks() {
        let out = call("agents.install", json!({"ai": "claude", "text": "{\"model\":\"x\"}", "command": "/bin/sh", "args": ["--agent-hook", "claude"]}));
        let text = out["ok"]["text"].as_str().unwrap();
        assert!(text.contains("PermissionRequest") && text.contains("\"model\""), "{out}");
        assert_eq!(call("agents.hooked_in", json!({"ai": "claude", "text": text}))["ok"], json!(true));
    }
}
