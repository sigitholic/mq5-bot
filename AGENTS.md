# AGENTS.md

## Cursor Cloud specific instructions

### Project overview

This is a **pure MQL5 project** — an Expert Advisor (EA) for MetaTrader 5 that trades BTCUSD and XAUUSD using Smart Money Concepts (MSS, FVG, Order Blocks) with multi-timeframe analysis (H4/H1/M15). See `README.md` for full details.

### Key constraints

- **MQL5 cannot be compiled or executed on Linux.** It requires the MetaTrader 5 platform and MetaEditor (Windows-only, or Wine). There is no native Linux toolchain, no `make`, no `npm`, no `pip` — zero standard build system.
- The only "build" step is pressing F7 inside MetaEditor after copying files into the MT5 `MQL5/` data folder.
- There are **no automated tests, no CI/CD pipeline, no linter, and no package manager** in this codebase.
- External dependencies are limited to MT5's built-in standard library (`Trade\Trade.mqh`, `Trade\PositionInfo.mqh`, `Trade\SymbolInfo.mqh`), which ship with every MT5 installation.

### What you can do in a Cloud Agent environment

1. **Static validation**: Run a Python-based syntax checker (`python3 /tmp/mql5_validator.py` or equivalent inline script) to verify bracket matching, include guard presence, class structure, and internal include resolution. This is the closest equivalent to "lint" for MQL5 in a headless Linux environment.
2. **Code review / refactoring**: All `.mq5` / `.mqh` files can be read and edited normally.
3. **File structure verification**: Ensure `Include/` and `Experts/` directories match the expected layout and all `#include` paths resolve.

### What you CANNOT do in a Cloud Agent environment

- Compile `.mq5` to `.ex5` (requires MetaEditor).
- Run the EA or backtest it (requires MetaTrader 5 with a broker connection).
- Run any kind of automated test suite (none exists).

### File layout

```
Experts/SMCTradingBot.mq5       # Main EA entry point
Include/RiskManager.mqh         # Risk management, ATR-based stops, position sizing
Include/MTFAnalyzer.mqh         # Multi-timeframe confluence analysis
Include/SMC/Structures.mqh      # Shared data structures (SFVG, SOrderBlock, SMSS, SSwingPoint)
Include/SMC/MSSDetector.mqh     # Market Structure Shift detector
Include/SMC/FVGDetector.mqh     # Fair Value Gap detector
Include/SMC/OrderBlockDetector.mqh  # Order Block detector
```
