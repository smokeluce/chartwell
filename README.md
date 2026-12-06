# Chartwell

<p align="center"><img src="docs/icon.png" width="160" alt="Chartwell icon"></p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-10.13%2B-3D5273?logo=apple&logoColor=white&labelColor=16181B" alt="macOS 10.13+">
  <img src="https://img.shields.io/badge/Swift-4.2-962C1B?logo=swift&logoColor=white&labelColor=16181B" alt="Swift 4.2">
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-1E4D85?labelColor=16181B" alt="MIT License"></a>
  <img src="https://img.shields.io/badge/dependencies-none-1E4D85?labelColor=16181B" alt="No dependencies">
  <a href="https://github.com/smokeluce/chartwell/commits/main"><img src="https://img.shields.io/github/last-commit/smokeluce/chartwell?color=3D5273&labelColor=16181B" alt="Last commit"></a>
</p>

A native macOS app that turns a JSON file of encounter records into clean, form-ready PDF and Word (.docx) documents.

Chartwell reads your records, groups visits by facility, lets you fill in addresses once, and exports a polished log you can hand to someone who needs it in a specific layout. Everything runs locally. Nothing is uploaded. The only network feature is an optional address lookup that you trigger yourself and that sends just a facility name and city.

## Screenshot

![Chartwell main window with the visit card open](docs/screenshot-main.png)

## What it produces

![PDF and Word export of the demo records](docs/export-preview.png)

## Features

- Load a records JSON file and browse every encounter in a searchable table
- Visits are grouped by facility, the way a paper treatment-log form does it
- Click an address once per facility and it fills in everywhere that facility appears
- Printed name option: use the name from the records file, or type your own
- Export to PDF (Core Graphics, no dependencies)
- Export to Word (.docx, built from scratch with a tiny zip writer, no dependencies)
- Filters apply to exports, so you can export a subset
- Starts on built-in demo data (clearly labeled), so nothing personal loads until you open a file
- Remembers the folder of the last file you opened
- Address Book window (Chartwell menu, shift-command-A): search, edit, mark addresses as verified, set one address for several facilities, look up all missing addresses in one pass, quick-add or paste a list, and import or export a backup
- Exports never overwrite an existing file; a duplicate name is saved as "name (2)" instead
- Optional address lookup: a wand icon in an empty Address cell proposes an address from OpenStreetMap. It asks permission first and sends only the facility name and city
- Eye icon on every row: hover for a formatted visit card, click to pin it, or press Space on a selected row
- Version and git build number shown in the window header
- Word tables repeat the facility name and column headings on every page

## Requirements

- macOS 10.13 (High Sierra) or later
- Xcode 10.1 or later to build (Swift 4.2, no third-party packages)

## Build

    git clone https://github.com/smokeluce/chartwell.git
    cd chartwell
    open Chartwell.xcodeproj

Press Cmd+R in Xcode.

## Records format

Chartwell expects a JSON file with a list of encounters. The full field list is in [docs/JSON_FORMAT.md](docs/JSON_FORMAT.md), and [docs/demo_records.json](docs/demo_records.json) is a complete fake example (34 encounters) you can open to try the app. Building the file from your own portal's visit list? See [Creating a records file](docs/JSON_FORMAT.md#creating-a-records-file).

## Privacy

- Your records file is read in place and never copied or sent anywhere
- The only network feature is the optional address lookup (wand icon). It asks before its first use and sends only a facility name and city to the OpenStreetMap public search service, nothing else
- Addresses you enter and your name setting are stored locally in the app's preferences on your Mac
- App Sandbox is turned off so the app can read the records file you choose without extra prompts
- The .gitignore excludes `private/`, `*Medical*.json`, `*Encounters*.json`, and generated `.pdf` and `.docx` files, so real records are hard to commit by accident

## Project layout

    Chartwell/
      AppDelegate.swift         window setup
      MainViewController.swift  main window, table, export actions
      NameOptionView.swift      printed-name control
      Encounter.swift           record model and JSON loading
      Grouping.swift            groups visits by facility
      AddressBook.swift         per-facility addresses
      AddressLookup.swift       optional address lookup (OpenStreetMap)
      AddressBookWindow.swift   address book window (search, edit, verify, import/export)
      Settings.swift            stored options
      PDFExporter.swift         PDF layout
      DocxExporter.swift        Word layout
      ZipWriter.swift           minimal zip writer for .docx
      Theme.swift               colors
      VisitBubble.swift         visit card, drawn icons, eye button
    docs/
      JSON_FORMAT.md
      demo_records.json
    scripts/
      stamp_build.sh            writes the git build number into the built app

## Roadmap

- Ideas and bug reports are welcome via GitHub Issues

## License

MIT. See [LICENSE](LICENSE).
