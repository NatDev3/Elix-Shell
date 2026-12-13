//! Adapted from serpantinum-core's brightness.rs (AGPL-3.0-or-later):

use std::path::{Path, PathBuf};

pub const BACKLIGHT: &str = "/sys/class/backlight";

fn read_number(path: &Path) -> Option<i64> {
    std::fs::read_to_string(path).ok()?.trim().parse().ok()
}

/// A backlight device with its current and maximum brightness
#[derive(Debug, Clone, PartialEq)]
pub struct Device {
    pub dir: PathBuf,
    pub current: i64,
    pub max: i64,
}

impl Device {
    fn read(dir: PathBuf) -> Option<Device> {
        let current = read_number(&dir.join("brightness"))?;
        let max = read_number(&dir.join("max_brightness")).filter(|m| *m > 0)?;
        Some(Device { dir, current, max })
    }

    pub fn percent(&self) -> i32 {
        (self.current as f64 * 100.0 / self.max as f64).round() as i32
    }

    /// The raw value for an absolute percentage
    pub fn target(&self, percent: i32) -> i64 {
        (percent.clamp(0, 100) as f64 / 100.0 * self.max as f64).round() as i64
    }

    pub fn name(&self) -> String {
        self.dir.file_name().map(|n| n.to_string_lossy().into_owned()).unwrap_or_default()
    }
}

/// The first readable backlight, in directory order as brightnessctl takes it
pub fn backlight(root: &Path) -> Option<Device> {
    std::fs::read_dir(root).ok()?.flatten().find_map(|e| Device::read(e.path()))
}

/// The backlight's brightness files, to watch for changes
pub fn backlight_files(root: &Path) -> Vec<PathBuf> {
    std::fs::read_dir(root).into_iter().flatten().flatten().map(|e| e.path().join("brightness")).collect()
}

/// Writes the raw value to the device, or asks logind to when the file is not writable
pub fn write_backlight(device: &Device, value: i64) -> Result<(), String> {
    let file = device.dir.join("brightness");
    // Direct write first; logind when not permitted. No access check
    // needed: a failed write falls through to logind.
    if std::fs::write(&file, value.to_string()).is_ok() {
        return Ok(());
    }
    let bus = zbus::blocking::Connection::system().map_err(|e| e.to_string())?;
    let set = |session: &zbus::zvariant::ObjectPath| -> zbus::Result<()> {
        bus.call_method(
            Some("org.freedesktop.login1"),
            session,
            Some("org.freedesktop.login1.Session"),
            "SetBrightness",
            &("backlight", device.name(), value as u32),
        )?;
        Ok(())
    };
    let auto = zbus::zvariant::ObjectPath::from_static_str_unchecked("/org/freedesktop/login1/session/auto");
    if set(&auto).is_ok() {
        return Ok(());
    }
    // Started outside a session, the helper has no "auto" session; the user's display session will do
    let user = zbus::blocking::Proxy::new(
        &bus,
        "org.freedesktop.login1",
        "/org/freedesktop/login1/user/self",
        "org.freedesktop.login1.User",
    )
    .map_err(|e| e.to_string())?;
    let (_, session): (String, zbus::zvariant::OwnedObjectPath) =
        user.get_property("Display").map_err(|e| e.to_string())?;
    set(&session).map_err(|e| e.to_string())
}

/// The brightness now, in percent; `None` when there is nothing to read
pub fn get() -> Option<i32> {
    backlight(Path::new(BACKLIGHT)).map(|d| d.percent())
}

/// Sets an absolute percentage; the percentage reached, or an error
pub fn set(percent: i32) -> Result<i32, String> {
    let device = backlight(Path::new(BACKLIGHT)).ok_or("no backlight")?;
    let value = device.target(percent);
    write_backlight(&device, value)?;
    Ok(Device::read(device.dir.clone()).map(|d| d.percent()).unwrap_or(percent.clamp(0, 100)))
}

#[cfg(test)]
mod tests {
    use super::*;

    fn device(current: i64, max: i64) -> Device {
        Device { dir: PathBuf::from("/x/intel_backlight"), current, max }
    }

    #[test]
    fn percentages_round_like_brightnessctl() {
        assert_eq!(device(0, 255).percent(), 0);
        assert_eq!(device(128, 255).percent(), 50);
        assert_eq!(device(19393, 19393).percent(), 100);
        assert_eq!(device(10, 255).target(50), 128);
        assert_eq!(device(10, 255).target(100), 255);
    }

    #[test]
    fn the_first_readable_backlight_is_used() {
        let dir = tempfile::tempdir().unwrap();
        std::fs::create_dir_all(dir.path().join("broken")).unwrap();
        let good = dir.path().join("acpi_video0");
        std::fs::create_dir_all(&good).unwrap();
        std::fs::write(good.join("brightness"), "7\n").unwrap();
        std::fs::write(good.join("max_brightness"), "10\n").unwrap();
        assert_eq!(backlight(dir.path()), Some(Device { dir: good, current: 7, max: 10 }));
        assert_eq!(backlight(&dir.path().join("missing")), None);
    }
}
