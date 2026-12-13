mod brightness;

use std::io::{BufRead, Write};
use std::sync::{Arc, Mutex};

fn main() {
    let mut args = std::env::args();
    let _bin = args.next();
    match args.next().as_deref() {
        Some("brightness") => brightness_cmd(),
        _ => {
            eprintln!("usage: elix-core brightness");
            std::process::exit(2);
        }
    }
}

fn print_state(out: &Mutex<std::io::Stdout>) {
    let (backend, percent) = match brightness::get() {
        Some(p) => ("backlight", p),
        None => ("none", -1),
    };
    print_line(out, &format!("{{\"type\":\"state\",\"backend\":\"{backend}\",\"percent\":{percent}}}"));
}

fn print_error(out: &Mutex<std::io::Stdout>, error: &str) {
    let error = error.replace('\\', "\\\\").replace('"', "\\\"");
    print_line(out, &format!("{{\"type\":\"error\",\"error\":\"{error}\"}}"));
}

fn print_line(out: &Mutex<std::io::Stdout>, line: &str) {
    let mut out = out.lock().unwrap();
    let _ = writeln!(out, "{line}");
    let _ = out.flush();
}

fn brightness_cmd() {
    let out = Arc::new(Mutex::new(std::io::stdout()));

    print_state(&out);
    {
        let out = Arc::clone(&out);
        std::thread::spawn(move || watch(&out));
    }

    let stdin = std::io::stdin();
    for line in stdin.lock().lines() {
        let line = match line {
            Ok(l) => l,
            Err(_) => break,
        };
        let msg: serde_json::Value = match serde_json::from_str(&line) {
            Ok(m) => m,
            Err(_) => continue,
        };
        if let Some(pct) = msg.get("set").and_then(|v| v.as_i64()) {
            match brightness::set(pct as i32) {
                Ok(_) => print_state(&out),
                Err(e) => print_error(&out, &e),
            }
        } else if msg.get("get").is_some() {
            print_state(&out);
        }
    }
}

fn watch(out: &Arc<Mutex<std::io::Stdout>>) {
    unsafe {
        let fd = libc::inotify_init1(libc::IN_CLOEXEC);
        if fd < 0 {
            return;
        }
        let mut watched = false;
        for file in brightness::backlight_files(std::path::Path::new(brightness::BACKLIGHT)) {
            let path = match std::ffi::CString::new(file.to_string_lossy().into_owned()) {
                Ok(c) => c,
                Err(_) => continue,
            };
            if libc::inotify_add_watch(fd, path.as_ptr(), libc::IN_MODIFY) >= 0 {
                watched = true;
            }
        }
        if !watched {
            libc::close(fd);
            return;
        }
        let mut buf = [0u8; 4096];
        loop {
            let n = libc::read(fd, buf.as_mut_ptr() as *mut libc::c_void, buf.len());
            if n <= 0 {
                break;
            }
            print_state(out);
        }
        libc::close(fd);
    }
}
