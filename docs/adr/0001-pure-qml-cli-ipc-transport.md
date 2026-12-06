# 0001. Pure QML Plasmoid with CLI IPC Transport

Status: accepted

We use a pure QML Plasma 6 Plasmoid (`Plasma5Support.DataSource` with `engine: "executable"`) invoking `codexbar-linux --snapshot` behind a single `BackendBridge.qml` seam, keeping `SnapshotModel.mjs` transport-agnostic.

## Considered Options

- **Pure QML + CLI IPC (`codexbar-linux --snapshot`)**: Uses `Plasma5Support.DataSource` to execute the lightweight IPC-only `QCoreApplication` mode of `codexbar-linux`. Zero C++ compilation, zero Qt/Plasma ABI lock-in across rolling Arch updates, and instant deployment with `kpackagetool6`.
- **C++ QML Extension Plugin (`QLocalSocket`)**: Connects directly to `$XDG_RUNTIME_DIR/codexbar-linux/desktop.sock` without spawning a subprocess every 5 seconds. Requires `cmake`, `extra-cmake-modules`, local compilation, and QML module installation across Qt minor upgrades.

## Consequences

- Spawns one short-lived IPC client process per poll interval (default 5 seconds); GUI and daemon launches must be detached (`setsid -f`) so `DataSource` never blocks on long-lived windows.
- `SnapshotModel.mjs` depends only on standard ES modules and receives raw JSON strings, so replacing `BackendBridge.qml` with a C++ `QLocalSocket` plugin later requires no changes to `CompactView.qml`, `FullView.qml`, or domain parsing.
- Revisit and promote to a C++ plugin if KDE drops `plasma5support` or if 5-second subprocess polling produces measurable CPU overhead.
