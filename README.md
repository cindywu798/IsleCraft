# 🏝️ IsleCraft — Handcrafted Hex-Island Tabletop Strategy for iPad & iPhone

**IsleCraft** is a native SwiftUI hexagonal-island tabletop strategy game crafted for iPad (landscape-first wooden tabletop) and iPhone, featuring **multi-persona offline AI agents** and **optional Bring-Your-Own LLM Agents** (Google Gemini, OpenAI, Anthropic Claude, or local Ollama / OpenAI-compatible endpoints).

## ✨ Key Features

- **Authentic 19-Hex Island Rules Engine**:
  - Exact 19 hex tiles, 54 intersections, 72 road edges, and 9 non-overlapping coastal harbors (`3:1` generic + five `2:1` resource harbors).
  - Fair Random Island generator guaranteeing red high-probability tokens (`6` and `8`) are never adjacent, plus a Classic Balanced preset.
  - Complete ruleset: snake-order setup with 2nd-outpost resource payouts, 2d6 resource production, 7-roll discard & Bandit relocation/stealing, exact DFS Longest Trade Route (`+2 VP`, including enemy settlement splitting), Largest Guard (`+2 VP`), and the full 25-card Progress Deck (Island Guard, Monument VP, Road Charter, Harvest Bounty, Trade Decree).
- **Add AI Agents to Any Seat (3–4 Players)**:
  - **6 Built-in Offline Strategy AI Personas**: *Baron Otto* (Road Baron), *Lady Isolde* (Harbor Diplomat), *Scholar Wei* (Citadel Scholar), *Captain Mara* (Island Corsair), *Artisan Kai* (Expansionist), and *Duchess Lin* (Card Shark), with Casual / Tactician / Master difficulty levels.
  - **Bring Your Own LLM Agent**: Configure any seat with Google Gemini, OpenAI, Anthropic Claude, or a custom OpenAI-compatible server (e.g., local Ollama). API keys are stored only in iOS Keychain.
  - **Live Trade Negotiation & Visible Agent Thought**: Pitch deals with natural-language messages, receive Accept / Decline / Counter-Offer responses with in-character table talk, and expand any agent message to inspect its tactical reasoning. Automatic fallback to the local Strategy AI ensures matches never stall offline.
  - **Flexible Table Presets**: Solo vs 3 AI, Quick Trio, Pass & Play (multi-human + AI), or **All-AI Agent Arena** (Spectator Mode with pause & pace controls).
- **Handcrafted Wooden Tabletop iPad UI**:
  - Bespoke vector terrain tiles, beveled oak bezel, nautical compass ocean, ivory wooden number chits, 3D-styled wooden roads/outposts/citadels, pulsing placement guides, pinch-to-zoom, procedural wooden tabletop audio (`AVAudioEngine`), haptics, and instant **中文 / English** switching.

## 🏗️ Project Architecture

- `IsleCraft/Models/` — `GameModels.swift`, `BoardTopology.swift`
- `IsleCraft/Engine/` — `GameEngine.swift`, `KeychainStore.swift`
- `IsleCraft/AI/` — `LocalStrategyAgent.swift`, `LLMAgentClient.swift`, `AgentOrchestrator.swift`
- `IsleCraft/Audio/` — `SoundEngine.swift`, `HapticsManager.swift`
- `IsleCraft/Views/` — `Theme.swift`, `HexBoardView.swift`, `LobbyView.swift`, `AgentSetupSheet.swift`, `TabletopHUDViews.swift`, `DiplomacyPanelView.swift`, `RulesGuideSheet.swift`, `ContentView.swift`
- `IsleCraftTests/` — `IsleCraftEngineTests.swift` (topology, fair 6/8 spacing, snake draft, robber, full 4-AI match simulation)
- `WebPreview/index.html` — Interactive wooden tabletop web preview

## 🚀 Automated CI/CD & TestFlight

GitHub Actions (`.github/workflows/testflight.yml`) runs on `xcode-27`:
1. Executes `IsleCraftTests` on iPad Simulator.
2. Registers `com.cindy.IsleCraft` via App Store Connect API (`scripts/asc_helper.py`).
3. Compiles Release archive, Cloud-Signs via Apple Cloud Signing (`ExportOptions.plist`), and uploads directly to TestFlight once the App record exists in App Store Connect.
