# Todo Bar

A macOS menu bar app that shows Todoist to-dos and completes or reopens them in one click. It leaves out everything else: no favorites, no workspaces, no project tree. The interface is in French.

![Todo Bar panel with sample to-dos](docs/screenshot.png)

## Technologies Used

- Swift, SwiftUI and AppKit: panel and menu bar item
- Todoist API v1: reading and completing to-dos
- macOS Keychain: storage of the API token
- Swift Testing: unit tests

## Display Order

1. Today, with overdue to-dos
2. Inbox
3. Other projects

In each section, the most recently created to-do comes first. Labels keep their Todoist color.

The "Faits" tab lists the to-dos completed in the last 12 weeks, last completed first. Clicking one reopens it in Todoist. Single occurrences of recurring to-dos are not listed, because the Todoist endpoint leaves them out.

## Setup

Requires macOS 15 or later and Xcode.

1. Run `./build.sh`. It builds the app and installs it in `~/Applications`.
2. Open Todo Bar and click its icon in the menu bar.
3. Paste a Todoist API token (Todoist > Settings > Integrations > Developer).

The token is sent only to `api.todoist.com`. "Oublier la clé API" in the options menu removes it from the Keychain.

## Commands

- `./build.sh`: release build, icon, signature and installation
- `swift test`: unit tests

Todo Bar is an unofficial project, not affiliated with Doist.
