# CivicAI — Making Government Understandable for Everyone

A SwiftUI iPhone app for the **Congressional App Challenge**. It turns dense
legislation into plain English, with adjustable reading levels, impact analysis,
neutral pros/cons, bill comparison, an AI Q&A chat, a real representative finder,
a visual bill tracker, a media-bias detector, and a gamified civics quiz.

- **Platform:** iOS 17+ (iPhone)
- **Framework:** 100% SwiftUI, MVVM architecture
- **Live data:** Real bills and real members of Congress from the official
  **Congress.gov API** (119th Congress, 2025–2026).

---

## ⭐️ What's real vs. what's curated

| Feature | Where the data comes from |
|---|---|
| Recent bills feed, bill lookup, summaries, sponsor, status/tracker | **Live** from Congress.gov |
| Representative Finder (senators + House members by ZIP) | **Live** from Congress.gov |
| Two bundled example laws (Laken Riley Act H.R. 29, One Big Beautiful Bill Act H.R. 1) | Real laws + hand-written neutral analysis (works offline) |
| Impact / Pros & Cons / Media-Bias for *arbitrary* live bills | Shown for the bundled examples; needs an AI model key to auto-generate for any bill |

The app works fully offline on the two bundled real laws. Add a free key (below)
to unlock live browsing of every bill and real reps for any ZIP.

---

## 🔑 Setup

CivicAI gets its **facts from a local dataset** and uses **GPT only to explain**.

### 1. Add the bill dataset (required — this is what makes search work)
`bills.csv` contains all 16,737 real 119th-Congress bills. Add it to the app:

1. In Xcode's left sidebar, right-click the **CivicAITest** yellow folder → **Add Files to "CivicAITest"…**
2. Select **`bills.csv`** (it's already sitting in the project folder).
3. Make sure **Copy items if needed** is checked and **Add to targets: CivicAITest** is ✅.
4. Click **Add**.

To confirm it's in the build: click the blue project icon → target → **Build Phases → Copy Bundle Resources** → `bills.csv` should be listed.

### 2. (Optional) keys in `PreviewData.swift`

| What | Source | Key |
|------|--------|-----|
| 5 reading levels + impact / pros-cons / media / Q&A | **OpenAI (GPT)** | `AIService.apiKey` — https://platform.openai.com/api-keys |
| Representatives by ZIP | **Congress.gov** | `CongressService.apiKey` — https://api.congress.gov/sign-up/ |

The app works with **no keys** — it searches the CSV and shows the real bill,
title, description, and status. Add the OpenAI key to turn on the AI reading
levels and analysis.

### How search works
Type a bill number like **`HR1234`**, **`S5`**, or **`HB1`**. The dataset uses
LegiScan codes where a House *bill* is `HB` and `HR` is a House *resolution*, so
the app automatically tries `HB1234` first when you type `HR1234`. GPT then
explains the real bill — it's handed the real number/title/description, so it
can't invent a wrong bill.

The app is powered by GPT (model `gpt-4o-mini`). It analyzes **any** bill you
type — summary, 5 reading levels, impact, pros/cons, media-bias, and Q&A — and
looks up representatives by ZIP.

1. Get a key at **https://platform.openai.com/api-keys**.
2. In Xcode open **`PreviewData.swift`** and find this line near the top:

   ```swift
   static let apiKey = "PASTE_YOUR_OPENAI_KEY"
   ```

   Replace it with your key:

   ```swift
   static let apiKey = "sk-...yourkey..."
   ```

3. (Optional) change the model on the next line (`static let model = "gpt-4o-mini"`).
4. Build & run. The dashboard shows **GPT** in the corner; typing any bill
   (e.g. `HR 1`) runs a live analysis.

> No key yet? The app still runs on the two bundled real laws (Laken Riley Act,
> One Big Beautiful Bill Act) and prompts you to add a key.

> ⚠️ **GPT can be wrong.** Generated summaries, statuses, and especially
> representative names may contain errors — the app shows an "AI-generated"
> disclaimer. Always verify facts at congress.gov. (We moved off the live
> Congress.gov API because its firewall was timing out requests from the
> Simulator; GPT reaches `api.openai.com`, which works.)

---

## ▶️ How to run it

You're already building in the **CivicAITest** project, so you just need to
rebuild after these files were updated:

1. In Xcode press **⌘R** (Run). All 15 Swift files are already in the project.
2. Pick an iPhone simulator at the top if one isn't selected.

If you ever start a fresh project, create a SwiftUI **App**, delete the starter
`ContentView.swift`, and drag all 15 `.swift` files from `Source/` into the
project (check *Copy items if needed* and *Add to target*). Set **Minimum
Deployments → iOS 17.0**.

---

## 🎬 Suggested 3-minute demo flow
1. Launch → animated gold emblem with the light-sweep, fades to the dashboard.
2. **Bills tab:** the live "Recently updated in Congress" row — tap one to load
   its real summary and status. Then type `HR 29` → **Simplify** and slide the
   **Explain-Like-I'm-15** levels on the Laken Riley Act.
3. Tap **Impact**, **Pros & Cons**, **Compare**, **Ask CivicAI**, **Media Bias**.
4. **Tracker tab:** the bill's real progress (Introduced → … → Signed).
5. **Reps tab:** type your ZIP → real senators & representatives with portraits.
6. **Learn tab:** take the quiz → score + badges.

---

## 🎨 Design notes
- Refined gold/brown palette: soft warm-paper backgrounds (no yellow), an
  antique-amber gold accent, calm green/clay for positive/concern, and proper
  light + dark mode. Gradients are now used only on the emblem.
- The `CivicAILogo` (capitol dome + scales of justice + AI spark) is pure
  SwiftUI vector shapes, reused on the splash, headers, and nav bar.
- Everything theme-related lives in `Theme.swift`.

## 🗂 Files
`Theme.swift`, `CivicAIApp.swift`, `SplashView.swift`, `MainNavigationView.swift`,
`Models.swift`, `PreviewData.swift` (incl. live `CongressService`), `DashboardView.swift`,
`ImpactView.swift`, `ProsConsView.swift`, `ComparisonView.swift`, `ChatQAView.swift`,
`RepFinderView.swift`, `BillTrackerView.swift`, `MediaBiasView.swift`, `LearningView.swift`.

## Data source
Bill and member data: **Congress.gov API** (Library of Congress),
https://api.congress.gov/ — public, official U.S. legislative data.
