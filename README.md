<div align="center">
  <img src="docs/icon-preview.png" width="128" height="128" alt="Vellum App Icon" />
  <h1>Vellum 2.0</h1>
  <p><strong>Archival Notes & Low-Latency Ink for iPad & iPhone</strong></p>
  <p>100% Native Swift & SwiftUI · Works with <strong>ALL Generic Pencils & Apple Pencil</strong> · Zero Subscriptions · Local-First · Sideload-Ready (iOS 16+)</p>
</div>

## What's New in Vellum 2.0 (Complete Rebuild)
- **Universal Generic Stylus Engine:** Works seamlessly with **Baseus, Goojodoq, ESR, Adonit, Logitech Crayon, passive disc/rubber styluses, finger drawing, AND Apple Pencil**! Includes configurable **Palm Rejection Contact Radius (`10–36 pt`)** using `touch.majorRadius` AND **Velocity-Simulated Pressure** so even a \$15 generic stylus produces natural calligraphic strokes!
- **Native `UIScrollView` Dual-Layer Ink Engine:** Replaces SwiftUI `ScrollView` to eliminate scroll-hijacking mid-stroke. Silky momentum pinch-to-zoom (`0.4×–5.0×`) + 2-finger pan + dedicated 120Hz live-stroke overlay.
- **Two-Tier Studio Toolbar:** Primary dock (top or bottom!) + contextual quick ribbon with tactile nib-size dots, 6 quick color wells, Favorite Pen chips, and 1-tap Stylus Mode switcher (`All` / `Generic` / `Apple`).
- **Working Magnified Zoom Window:** GoodNotes-style auto-advancing writing strip for neat micro-handwriting.
- **Scribble-to-Erase Gesture:** Scratch back-and-forth over ink to erase instantly.
- **Rich Interactive Overlays:** Draggable/resizable text boxes with font families (`Sans / Serif / Mono / Soft`), size, B/I/U, bullets, checklists; draggable/scalable/rotatable stickers, stamps, images, hyperlinks & comments.
- **Collapsible Page Thumbnail Strip** + **Audio Live Mini-Player** + **Live Function Grapher** inside Math Studio + **Live Vector Template Previews** in New Notebook Studio.
- **Fixed Deep-Linking & Navigation:** Working iPhone Study Hub routing, exact page jumping from Search & Hyperlinks, clickable Folders, 1-tap Quick Note, and Move-to-Folder context menu.

---

## Why Vellum? (Competitive Research Findings)

Before designing Vellum, we researched **CollaNote**, **GoodNotes 6**, **Notability**, **FreeNotes**, and **Noteful** along with real student and power-user feedback across iPadOS communities:

| App | What Users Love | Pain Points Vellum Fixes |
| --- | --- | --- |
| **GoodNotes 6** | Handwriting OCR search, templates, smart shapes, study sets | Bloated floating popups interrupting writing, undo/redo eating paper space, overheating/battery drain, subscription pricing |
| **Notability** | Audio-synced handwriting, transcription, clean vertical scroll | Subscription fatigue, limited brush variety, no full multi-layer stack |
| **CollaNote** | Generous tools, Secret Tape, calculators, flashcards | Page limits on free plan, coarse stabilization presets ("soft-fluid-silky" instead of continuous control) |
| **FreeNotes** | Lightweight PDF markup, formula lasso solving | Missing dedicated hand/pan mode and gated premium tools |
| **Noteful** | Cool thermals, smooth layers, study tape, zero bloat | Lacks on-device handwriting OCR indexing |

**Vellum unites the best of all five** with zero ads, zero accounts, zero subscriptions, and zero restricted entitlements — so it installs cleanly via SideStore, AltStore, eSign, Feather, Sideloadly, TrollStore, and LiveContainer.

---

## Visual Identity & Design System

- **Brand:** *Vellum* — translucent archival paper meets precision fountain ink.
- **App Icon:** Folded vellum parchment sheet transforming into a fountain pen nib with brushed brass and sapphire accents over deep midnight indigo.
- **Palette:**
  - Light: Warm Alabaster (`#F5F2EB`), Pure Paper (`#FFFFFF`), Archival Charcoal Ink (`#1A1A1F`), Sapphire (`#2B50EC`), Brass (`#C88A2E`)
  - Dark: Obsidian (`#0F1115`), Charcoal Paper (`#181B21`), Chalk (`#F2EFE9`), Luminous Sapphire (`#5E81FF`), Warm Gold (`#E5AD54`)
- **Typography:** New York serif for editorial titles & covers + SF Pro for crisp toolbars + SF Mono for formulas, timestamps, and zoom readouts.

---

## Complete Feature Overview

### 1. Best-in-Class Low-Latency Handwriting Engine
- Built directly on UIKit `coalescedTouches` + `predictedTouches` for ultra-low perceived latency.
- Incremental offscreen bitmap caching keeps iPad cool at **120Hz ProMotion**.
- Full **Apple Pencil** support: pressure (`force`), tilt (`altitudeAngle`), direction (`azimuthAngle`), hover preview reticle (`UIHoverGestureRecognizer`), double-tap, and **Apple Pencil Pro barrel roll + squeeze** (guarded for iOS 17.5+).
- **Smart Palm Rejection:** toggle Apple Pencil-only drawing while keeping two-finger tap Undo and three-finger tap Redo.
- **10 Handcrafted Brushes:** Fountain, Ballpoint, Fine Liner, Gel Pen, Graphite Pencil (tilt shading + grain), Brush, Calligraphy Chisel (roll-reactive), Multiply Highlighter, Neon Glow, and Dashed Ink.
- **Continuous Stroke Stabilization (0–92%)** — fine-tune exact smoothing instead of rigid presets.
- **Hold-to-Snap Smart Shapes:** pause at the end of a stroke to snap crisp lines, arrows, double-arrows, rectangles, rounded rects, circles/ellipses, triangles, diamonds, and stars.
- **Precision Erasers:** Whole Stroke, **Precision Partial** (geometric segment splitting!), and Highlighter-Only.
- **Lasso Tool:** select handwriting to move, duplicate, recolor, delete, **OCR → Text**, or **Solve Math**.
- **Drafting Ruler:** draggable/rotatable translucent ruler with metric/imperial ticks, haptic `0°/45°/90°` detents, and edge snapping.
- **Full Layers Stack:** add, delete, toggle visibility, lock, and adjust opacity per layer.
- **Favorite Pen Presets** & full custom color picker.

### 2. Notebooks, Pages, Templates & Infinite Whiteboard
- **Unlimited** notebooks, folders, tags, and pages.
- **22 Vector Paper Templates:** Blank, Narrow/College/Wide Ruled, Fine/Graph/Engineering Grid, Dot Grid, Isometric, Cornell, 2-Column, 3-Column, Daily Schedule, Weekly Planner, Habit Tracker, Meeting Notes, Checklist, Storyboard, Music Staff, Guitar Tab, Flashcard Grid, and Kanban Board.
- **8 Paper Tones:** Bright, Alabaster, Vellum, Sage, Sepia, Blueprint, Charcoal, and Midnight.
- **14 Luxury Tactile Covers** with spine binding, editorial rules, and bookmark ribbon.
- **Infinite Canvas Whiteboard Mode** for freeform mind-mapping and systems design.
- **Pages Organizer:** drag to reorder, duplicate, delete, bookmark, and swap templates per page.

### 3. PDF & Document Annotation
- Import PDFs via the Files app directly into a notebook with every page pre-rendered.
- Insert photos via `PhotosPicker` onto any page.
- Highlight, write, add comment pins, and export **clean multi-page annotated PDFs**, high-res PNGs, or Markdown!

### 4. Audio Recording Synced with Ink
- Record lectures & meetings in the background (`AVAudioRecorder`) with live animated waveform metering.
- **Every pen stroke remembers the exact recording ID and timestamp.**
- Use **Audio Seek** mode to tap any stroke and jump straight to that moment — strokes glow as playback passes them!
- Variable playback speed (`0.75×` – `2.0×`), ±15s skip, and optional **on-device Apple Speech transcription** with tappable timestamps.

### 5. Search & Organization
- Nested folders, custom tags, Favorites, Recents, Whiteboards, and PDFs filters.
- **Global Search** across notebook titles, typed text boxes, comments, audio transcripts, and **on-device Apple Vision OCR** (`VNRecognizeTextRequest`).

### 6. Study, Recall & AI Productivity Tools
- **Active Recall Reveal Tape:** drag opaque masking tape over answers/formulas; tap to peek/reveal or toggle Reveal All / Hide All.
- **Flashcards & SM-2 Spaced Repetition:** animated 3D flip review (`Again / Hard / Good / Easy`), mastery bars, manual decks, and **auto-generate decks from notes**.
- **Built-in Focus Timer (Pomodoro)**.
- **Offline Math Solver & Calculator:** recursive-descent expression parser + linear equation solver (`2x + 5 = 17 → x = 6`).
- **Stickers, Custom Stamps & Cross-Notebook Hyperlinks**.
- **Local-First Study AI Assistant:** powered by Apple `NaturalLanguage` for private offline summaries, note cleanup, quiz generation, and flashcards (plus optional user-supplied OpenAI-compatible API endpoint in Settings!).

### 7. Additional Premium Features
- Adaptive **iPad `NavigationSplitView`** + **iPhone `TabView`**.
- **Side-by-Side Split Reference View** inside the editor.
- **Presentation Mode** with ephemeral glowing laser pointer trail.
- **Face ID / Touch ID + Salted SHA-256 Passcode Lock** for both App Lock and individual notebooks.
- **Light & Dark Mode** carefully calibrated for readability.
- **Customizable Toolbar** (show/hide tools) + **Local-First JSON Library Backup / Restore**.

---

## Project Structure

```
Vellum/
├── .github/workflows/build-unsigned-ipa.yml   # Automated macOS unsigned IPA build
├── project.yml                                # XcodeGen manifest
├── Vellum.xcodeproj/                          # Complete Xcode project
├── docs/icon-preview.png                      # 512px preview of app icon
└── Vellum/
    ├── App/VellumApp.swift                    # Entry point & biometric lock gate
    ├── Theme/VellumTheme.swift                # Editorial colors, typography, haptics
    ├── Models/
    │   ├── NoteModels.swift                   # Notebooks, pages, strokes, layers, cards
    │   └── AppSettings.swift                  # Persisted preferences & toolbar config
    ├── Services/
    │   ├── StorageManager.swift               # Local-first JSON persistence & search
    │   ├── HandwritingOCRService.swift        # On-device Apple Vision OCR
    │   ├── AudioSyncService.swift             # Recording, waveform, playback, Speech STT
    │   ├── PDFDocumentService.swift           # PDF/image import & annotated export
    │   ├── ShapeRecognizer.swift              # Geometric hold-to-snap recognizer
    │   ├── MathEngine.swift                   # Offline evaluator & linear solver
    │   ├── StudyAIService.swift               # Offline NLP + optional remote AI
    │   └── SecurityService.swift              # Face ID & salted SHA-256 passcode
    ├── Canvas/
    │   ├── PaperTemplateRenderer.swift        # 22 vector paper templates
    │   ├── InkRenderer.swift                  # 10 brush engines & reveal tape
    │   ├── VellumCanvasUIView.swift           # Low-latency UIKit ink engine
    │   ├── RulerOverlayView.swift             # Interactive drafting ruler
    │   └── FloatingToolbarView.swift          # Customizable glass floating toolbar
    └── Views/
        ├── ContentView.swift                  # Adaptive iPad SplitView / iPhone Tabs
        ├── LibraryView.swift                  # Luxury bookshelf & covers
        ├── NewNotebookSheet.swift             # Notebook & template studio
        ├── NoteEditorView.swift               # Full-bleed writing workspace
        ├── InspectorPanels.swift              # Layers, Pages, Stickers, Hyperlinks
        ├── AudioDrawerView.swift              # Recording & transcript drawer
        ├── StudyHubView.swift                 # SM-2 flashcards & Pomodoro timer
        ├── SearchView.swift                   # Global search & OCR indexer
        ├── ToolsOverlays.swift                # Math solver, AI sheet, Export sheet
        └── SettingsView.swift                 # Preferences, backup, sideload info
```

---

## Building the Unsigned IPA

### Option A: Automated GitHub Actions (No Mac Required)
This repository includes `.github/workflows/build-unsigned-ipa.yml` which builds `Vellum-unsigned.ipa` and `Vellum-source.zip` on a `macos-latest` GitHub runner:
1. Open the **Actions** tab on GitHub.
2. Select **Build Unsigned IPA** and download the **`Vellum-unsigned-ipa`** artifact (or push a tag like `v1.0.0` to publish a GitHub Release automatically).

### Option B: Build Locally on macOS with Xcode
```bash
# Optional: regenerate project from project.yml
brew install xcodegen
xcodegen generate

# Build unsigned xcarchive
xcodebuild archive \
  -project Vellum.xcodeproj \
  -scheme Vellum \
  -configuration Release \
  -sdk iphoneos \
  -destination 'generic/platform=iOS' \
  -archivePath build/Vellum.xcarchive \
  CODE_SIGN_IDENTITY="" CODE_SIGNING_REQUIRED=NO CODE_SIGNING_ALLOWED=NO

# Pack unsigned IPA
mkdir -p build/Payload
cp -R build/Vellum.xcarchive/Products/Applications/Vellum.app build/Payload/
rm -rf build/Payload/Vellum.app/_CodeSignature
cd build && zip -r -y Vellum-unsigned.ipa Payload
```

---

## Sideloading Installation Guides

Vellum intentionally uses **zero restricted entitlements** (no CloudKit, no App Groups, no Push Notifications, no SiriKit), making it 100% compatible with every free and on-device sideloading tool:

### 1. SideStore / AltStore (Recommended for Free Apple ID)
1. Download `Vellum-unsigned.ipa` to your iPhone or iPad.
2. Open **SideStore** (or **AltStore**) → **My Apps** → tap **`+`**.
3. Select `Vellum-unsigned.ipa`. It signs cleanly with your free Apple ID (refreshes every 7 days over Wi-Fi / WireGuard).
4. Note: Because Vellum uses zero App Groups, it will not consume extra App IDs!

### 2. LiveContainer (Bypass the 3-App Free Limit)
1. Install **LiveContainer** (or **LiveContainer + SideStore**) via SideStore/AltStore/Impactor.
2. Open LiveContainer → tap **`+`** → import `Vellum-unsigned.ipa`.
3. Select **Vellum** and launch. All notebooks persist inside LiveContainer's Documents container.

### 3. eSign / Feather (Enterprise / Free Cert + DNS Bypass)
1. Set up your preferred signing certificate (`.p12` + `.mobileprovision`) and anti-revoke DNS profile if using a public enterprise certificate.
2. Open **eSign** (or **Feather**) → **Files** → Import `Vellum-unsigned.ipa` → **Import to App Library**.
3. Go to **Apps** → tap **Vellum** → **Signature** → **Install**.
4. Trust the developer profile in **Settings → General → VPN & Device Management** if prompted.

### 4. Sideloadly / Impactor (USB from Windows or macOS)
1. Connect your iPhone/iPad via USB and open **Sideloadly** or **Impactor**.
2. Drag `Vellum-unsigned.ipa` into the window, enter your Apple ID, and click **Start / Install**.
3. Enable **Developer Mode** (Settings → Privacy & Security → Developer Mode) and trust your Apple ID in VPN & Device Management.

### 5. TrollStore (Permanent Install on Supported iOS)
1. Share `Vellum-unsigned.ipa` directly to **TrollStore** and tap **Install**. No 7-day refresh required.

### Backing Up Your Notes (iCloud Drive / Files)
Vellum enables `UIFileSharingEnabled`, so your entire library lives visibly in:
**Files app → On My iPad / iPhone → Vellum → VellumLibrary**
You can also export a single portable `.vellum.json` backup anytime from **Settings → Export Full Library Backup**.

---

## License

MIT License — Free to build, modify, and sideload for personal study and productivity.
