# Royal Palace 3D

**Developed by DJ Nightmare**

Be the first to play all of your cards to become the ruler of the Palace! A 3D tabletop adaptation of the classic **Palace** card game featuring built-in AI bots, guided hints, candlelit 3D palace visuals, and 100% open-source CC0/OFL assets.

## Features
- **2–6 Players**: Play against 1 to 5 built-in bots (1 standard 52-card deck for 2 players; 2 decks / 104 cards for 3–6 players).
- **3 Bot Skill Levels**: *Casual*, *Royal Guard*, and *Grandmaster*.
- **Full Palace Rules**:
  - **Setup**: 3 blind face-down cards + 6 hand cards; choose 3 strong cards to place face-up on your Palace.
  - **Ascending Play (`3 → A`)**: Play equal or higher than the top card of the Discard pile, including stacking multiple cards of the same rank.
  - **Auto-Refill**: Automatically draws back up to 3 cards while the Draw pile has cards.
  - **`2` (Reset)**: Playable on any card — resets the pile down to `2`.
  - **`10` (Burn + Extra Turn)**: Playable on any card — removes the Discard pile from the game, draws up to 3, and grants another turn.
  - **Four of a Kind**: Four consecutive cards of the same rank clears the Discard pile; the next player plays any card.
  - **Endgame Phases**: Clear your **Hand** → **Face-Up** → **Blind Face-Down** cards to win.
- **Beginner-Friendly UX**: Glowing legal-card highlights, Royal Hint coach (`H`), Quick Rules overlay (`R`), 3 camera views (`C`), speed control, and customizable card backs.

## Controls
- **Left Click**: Select/deselect glowing cards (click additional cards of the same rank to stack)
- **Double Click / `Space`**: Play selected card(s) (or confirm Palace setup)
- **`H`**: Royal Hint (highlights and explains the strongest legal play)
- **`R`**: Toggle Quick Rules reference
- **`C`**: Cycle camera views (*Royal Seat*, *Overview*, *Close-Up*)

## Open-Source Licenses
- Source code is licensed under the **MIT License** (see `LICENSE`).
- All bundled 3D models, PBR textures, HDRI, playing cards, fonts, and sound effects are **CC0 Public Domain** or **SIL OFL 1.1** (see `ASSETS_LICENSES.md`).

(Note: Because the game uses Vulkan 1.3, make sure GPU drivers are reasonably up to date on older integrated graphics.)

Minimum Requirements
OS: Windows 10 (64-bit)
Processor: Dual-core 64-bit CPU (Intel Core i3-6100 / AMD Ryzen 3 2200G or equivalent)
Memory: 4 GB RAM
Graphics: Vulkan 1.3–compatible GPU with 1 GB VRAM (e.g., Intel UHD Graphics 630, AMD Radeon Vega 8/11 integrated, NVIDIA GTX 750 Ti / GT 1030, or AMD RX 550)
Storage: 250 MB available space (151 MB for the standalone .exe)
Display: 1280 × 720 resolution (16:9 landscape)
Input: Mouse (keyboard optional for shortcuts)



Recommended Requirements
OS: Windows 10 or Windows 11 (64-bit)
Processor: Quad-core 64-bit CPU (Intel Core i5 / AMD Ryzen 5 or equivalent)
Memory: 8 GB RAM
Graphics: Dedicated Vulkan 1.3 GPU with 2 GB+ VRAM (e.g., NVIDIA GTX 1050 Ti / GTX 1650 or AMD RX 570 / RX 6400 — smooth 60 FPS at 1080p with MSAA & SSAO)
Storage: 300 MB available space (SSD recommended for faster startup)
Display: 1920 × 1080 (Full HD 1080p landscape)
Audio: Any Windows-compatible sound output
