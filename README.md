# ffagame

Roblox FFA game synced with [Rojo](https://github.com/rojo-rbx/rojo).

## Setup

Install tools (once):

```bash
aftman install
```

## Build a place file

```bash
rojo build -o "ffagame.rbxlx"
```

Open `ffagame.rbxlx` in Roblox Studio.

## Live sync

In the project folder:

```bash
rojo serve
```

In Studio: connect the Rojo plugin to `localhost:34872`.

## Layout

| Path | Roblox location |
|------|-----------------|
| `src/shared` | `ReplicatedStorage.Shared` (ModuleScripts) |
| `src/server` | `ServerScriptService.Server` (Scripts) |
| `src/client` | `StarterPlayer.StarterPlayerScripts.Client` (LocalScripts) |

Scripts use Rojo naming: `*.server.luau`, `*.client.luau`, and plain `*.luau` modules in `shared`.

## Movement (client)

- **Dash:** `Q` — 20 stamina, directional (WASD), roll after dash
- **Double jump:** Space in air — 10 stamina, 2s cooldown (status chip)
- **Run:** Walk speed ramps to 26, FOV 70→80, run anim speed scales

Requires Studio UI (`StarterGui.Main.Canvas.StaminaHolder`, `StatusFrame`) and assets under `ReplicatedStorage.Assets`.
