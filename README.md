# Elix Shell

Elix is a Quickshell desktop shell and a modular Hyprland configuration. The
Hyprland config is documented separately in [hypr/README.md](hypr/README.md).

## Run from a checkout

Requirements:

- Quickshell with the Qt Quick, Wayland, Networking, Bluetooth, MPRIS, and
  StatusNotifier features used by this shell.
- NetworkManager and BlueZ for Wi-Fi and Bluetooth radio control.
- Hyprland and `hyprctl` for the included configuration and window-aware
  screenshot picker.
- Rust and Cargo to build the brightness helper.
- Python 3 with `dbus-python` and PyGObject (`gi`) for Bluetooth pairing.
- `grim`, `wl-copy`, and `notify-send` for screenshots. `satty` is optional
  and is only used by screenshot edit actions.

Build the helper from the repository root:

```sh
cargo build --release --manifest-path core/Cargo.toml
```

Run the shell directly from the checkout:

```sh
quickshell --no-duplicate --path "$PWD/shell.qml"
```

The brightness helper is generated at `core/target/release/elix-core`; Cargo's
`target/` directory is intentionally not committed. For the Hyprland setup,
copy `hypr/` into `~/.config/hypr/` and follow [its README](hypr/README.md).

For Wi-Fi UI development without a Wi-Fi adapter, set `ELIX_WIFI_MOCK=1` in
the environment before starting Quickshell. Mock networks are disabled by
default.
