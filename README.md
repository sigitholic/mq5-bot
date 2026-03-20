# SMC Trading Bot - Professional Grade MQL5 EA

Trading bot profesional untuk **BTCUSD** dan **XAUUSD** menggunakan Smart Money Concepts (SMC) dengan analisis multi-timeframe dan manajemen risiko ketat.

## Fitur Utama

- **Smart Money Concepts (SMC)**
  - **MSS** (Market Structure Shifts) - Deteksi perubahan struktur pasar
  - **FVG** (Fair Value Gaps) - Deteksi celah nilai wajar
  - **Order Blocks** - Zona order institusi

- **Analisis Multi-Timeframe (MTF)**
  - H4 (Higher timeframe) - Trend utama
  - H1 (Medium timeframe) - Konfirmasi
  - M15 (Lower timeframe) - Entry precision

- **Manajemen Risiko**
  - Risiko ketat **1% per trade** (dapat dikonfigurasi)
  - Stop loss berbasis **ATR** (Average True Range)
  - Position sizing otomatis

## Struktur Proyek

```
├── Experts/
│   └── SMCTradingBot.mq5      # Main EA file
├── Include/
│   ├── RiskManager.mqh        # Manajemen risiko & ATR stops
│   ├── MTFAnalyzer.mqh        # Analisis multi-timeframe
│   └── SMC/
│       ├── Structures.mqh     # Struktur data SMC
│       ├── MSSDetector.mqh    # Market Structure Shift
│       ├── FVGDetector.mqh    # Fair Value Gap
│       └── OrderBlockDetector.mqh  # Order Block
└── README.md
```

## Instalasi

1. **Salin file ke folder MetaTrader 5:**
   - `Include/` → `MQL5/Include/`
   - `Experts/SMCTradingBot.mq5` → `MQL5/Experts/`

2. **Compile di MetaEditor:**
   - Buka MetaEditor (F4 dari MT5)
   - Buka `SMCTradingBot.mq5`
   - Tekan F7 untuk compile

3. **Attach ke chart:**
   - Drag EA ke chart BTCUSD atau XAUUSD
   - Atur parameter sesuai kebutuhan
   - Pastikan AutoTrading aktif

## Parameter Input

### Symbol Settings
| Parameter | Default | Deskripsi |
|-----------|---------|-----------|
| InpSymbol1 | BTCUSD | Simbol utama |
| InpSymbol2 | XAUUSD | Simbol sekunder |
| InpTradeBTCUSD | true | Aktifkan trading BTCUSD |
| InpTradeXAUUSD | true | Aktifkan trading XAUUSD |

### Risk Management
| Parameter | Default | Deskripsi |
|-----------|---------|-----------|
| InpRiskPercent | 1.0 | Risiko per trade (%) |
| InpATRMultiplier | 2.0 | Multiplier ATR untuk SL |
| InpATRPeriod | 14 | Periode ATR |
| InpMaxLotSize | 1.0 | Lot maksimum |
| InpMaxPositions | 2 | Posisi maks per simbol |

### SMC Settings
| Parameter | Default | Deskripsi |
|-----------|---------|-----------|
| InpSwingStrength | 5 | Kekuatan swing untuk MSS |
| InpMinConfluence | 2 | Minimum konfluensi MTF (2-3) |
| InpRequireFVG | true | Wajib FVG/OB untuk entry |

## Logika Trading

1. **Analisis MTF:** EA menganalisis struktur pasar di H4, H1, dan M15
2. **Konfluensi:** Sinyal hanya valid jika minimal 2 timeframe align
3. **Entry Zone:** Entry di zona FVG atau Order Block pada M15
4. **Risk:** Lot size dihitung otomatis berdasarkan 1% risk dan jarak SL
5. **Stop Loss:** Berbasis ATR × multiplier (default 2x)

## Persyaratan

- MetaTrader 5
- Akun dengan akses BTCUSD dan/atau XAUUSD
- Spread rendah direkomendasikan

## Disclaimer

Trading forex dan CFD memiliki risiko tinggi. Gunakan hanya dengan modal yang siap hilang. Backtest dan forward test sebelum penggunaan real.
