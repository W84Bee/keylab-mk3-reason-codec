# Device fragments

Each device lives in exactly two files:

- `device_name.lua` for page labels
- `device_name.remotemap` for the matching Remote scope

Folder layout:

- `reason/instruments`
- `reason/effects`
- `reason/utilities`
- `reason/players`
- `community/instruments`
- `community/effects`
- `community/utilities`
- `community/players`

Rules:

1. One device per pair of files.
2. Lua fragments must only contain one `DEVICE_PAGE_LABELS` entry.
3. Remotemap fragments must only contain one complete `Scope ...` block.
4. Keep page labels short enough to fit the soft-button display.
5. Banked page rules:
   - 1-7 pages: `Page`
   - 8-14 pages: `Page` + `Page2`
   - 15-21 pages: `Page` + `Page2` + `Page3`
6. Every device must provide both files with the same basename.

The build script recursively gathers all device fragments under `src/devices`.
