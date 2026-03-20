//+------------------------------------------------------------------+
//|                                              SMCTradingBot.mq5    |
//|                        SMC Trading Bot - Professional Grade       |
//|                        BTCUSD & XAUUSD | MSS, FVG, Order Blocks   |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property link      ""
#property version   "1.00"
#property strict

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <RiskManager.mqh>
#include <MTFAnalyzer.mqh>

//+------------------------------------------------------------------+
//| Input Parameters                                                  |
//+------------------------------------------------------------------+
input group "=== Symbol Settings ==="
input string   InpSymbol1         = "BTCUSD";      // Primary Symbol
input string   InpSymbol2         = "XAUUSD";      // Secondary Symbol
input bool     InpTradeBTCUSD     = true;          // Trade BTCUSD
input bool     InpTradeXAUUSD     = true;          // Trade XAUUSD

input group "=== Risk Management ==="
input double   InpRiskPercent     = 1.0;           // Risk Per Trade (%)
input double   InpATRMultiplier   = 2.0;           // ATR Multiplier for SL
input double   InpTrailingActivation = 2.5;       // Trailing Stop Activation (x ATR)
input double   InpTrailingDistance   = 2.0;       // Trailing Stop Distance (x ATR)
input int      InpATRPeriod       = 14;            // ATR Period
input double   InpMaxLotSize      = 1.0;           // Max Lot Size
input int      InpMaxPositions    = 2;             // Max Open Positions (per symbol)

input group "=== SMC Settings ==="
input int      InpSwingStrength   = 5;             // MSS Swing Strength
input int      InpMinConfluence    = 2;             // Min MTF Confluence (2-3)
input bool     InpRequireFVG       = true;          // Require FVG/OB for Entry
input int      InpMagicNumber     = 123456;        // Magic Number

input group "=== Trade Filters ==="
input int      InpMinBarsBetween  = 3;             // Min Bars Between Trades
input bool     InpTradeNewBar     = true;          // Trade on New Bar Only
input bool     InpNextCandleEntry = true;          // Enter at Next Candle Open (not mid-candle)

//+------------------------------------------------------------------+
//| Global Variables                                                 |
//+------------------------------------------------------------------+
CTrade         g_trade;
CPositionInfo  g_positionInfo;
CRiskManager   g_riskBTC;
CRiskManager   g_riskXAU;
CMTFAnalyzer   g_mtfBTC;
CMTFAnalyzer   g_mtfXAU;
datetime       g_lastBarTimeBTC = 0;
datetime       g_lastBarTimeXAU = 0;
datetime       g_lastTradeTimeBTC = 0;
datetime       g_lastTradeTimeXAU = 0;
// Next candle entry: pending signals from previous bar
datetime       g_pendingSignalBarBTC = 0;
int            g_pendingSignalTypeBTC = 0;  // 0=none, 1=buy, 2=sell
datetime       g_pendingSignalBarXAU = 0;
int            g_pendingSignalTypeXAU = 0;

//+------------------------------------------------------------------+
//| Expert initialization function                                    |
//+------------------------------------------------------------------+
int OnInit()
{
   g_trade.SetExpertMagicNumber(InpMagicNumber);
   g_trade.SetDeviationInPoints(30);
   g_trade.SetTypeFilling(ORDER_FILLING_IOC);

   // Initialize Risk Manager for BTCUSD
   if(InpTradeBTCUSD)
   {
      g_riskBTC.SetSymbol(InpSymbol1);
      g_riskBTC.SetTimeframe(PERIOD_M15);
      g_riskBTC.SetRiskPercent(InpRiskPercent);
      g_riskBTC.SetATRMultiplier(InpATRMultiplier);
      g_riskBTC.SetTrailingActivationMult(InpTrailingActivation);
      g_riskBTC.SetTrailingDistanceMult(InpTrailingDistance);
      g_riskBTC.SetATRPeriod(InpATRPeriod);
      g_riskBTC.SetMaxLotSize(InpMaxLotSize);
      if(!g_riskBTC.Init())
      {
         Print("Error initializing RiskManager for ", InpSymbol1);
         return INIT_FAILED;
      }
      g_mtfBTC.SetSymbol(InpSymbol1);
   }

   // Initialize Risk Manager for XAUUSD
   if(InpTradeXAUUSD)
   {
      g_riskXAU.SetSymbol(InpSymbol2);
      g_riskXAU.SetTimeframe(PERIOD_M15);
      g_riskXAU.SetRiskPercent(InpRiskPercent);
      g_riskXAU.SetATRMultiplier(InpATRMultiplier);
      g_riskXAU.SetTrailingActivationMult(InpTrailingActivation);
      g_riskXAU.SetTrailingDistanceMult(InpTrailingDistance);
      g_riskXAU.SetATRPeriod(InpATRPeriod);
      g_riskXAU.SetMaxLotSize(InpMaxLotSize);
      if(!g_riskXAU.Init())
      {
         Print("Error initializing RiskManager for ", InpSymbol2);
         return INIT_FAILED;
      }
      g_mtfXAU.SetSymbol(InpSymbol2);
   }

   Print("SMC Trading Bot initialized. Risk: ", InpRiskPercent, "%, ATR Mult: ", InpATRMultiplier);
   return INIT_SUCCEEDED;
}

//+------------------------------------------------------------------+
//| Expert deinitialization function                                  |
//+------------------------------------------------------------------+
void OnDeinit(const int reason)
{
   Print("SMC Trading Bot stopped. Reason: ", reason);
}

//+------------------------------------------------------------------+
//| Expert tick function                                              |
//+------------------------------------------------------------------+
void OnTick()
{
   // Update trailing stops on every tick
   if(InpTradeBTCUSD)
      g_riskBTC.UpdateTrailingStops(InpMagicNumber);
   if(InpTradeXAUUSD)
      g_riskXAU.UpdateTrailingStops(InpMagicNumber);

   if(InpTradeBTCUSD)
      ProcessSymbol(InpSymbol1, g_riskBTC, g_mtfBTC, g_lastBarTimeBTC, g_lastTradeTimeBTC,
                    g_pendingSignalBarBTC, g_pendingSignalTypeBTC);
   if(InpTradeXAUUSD)
      ProcessSymbol(InpSymbol2, g_riskXAU, g_mtfXAU, g_lastBarTimeXAU, g_lastTradeTimeXAU,
                    g_pendingSignalBarXAU, g_pendingSignalTypeXAU);
}

//+------------------------------------------------------------------+
//| Process trading logic for a symbol                                 |
//+------------------------------------------------------------------+
void ProcessSymbol(string symbol, CRiskManager &riskMgr, CMTFAnalyzer &mtfAnalyzer,
                   datetime &lastBarTime, datetime &lastTradeTime,
                   datetime &pendingSignalBar, int &pendingSignalType)
{
   datetime currentBarTime = iTime(symbol, PERIOD_M15, 0);
   bool isNewBar = (currentBarTime != lastBarTime);

   // New bar filter: skip mid-candle if TradeNewBar is on
   if(InpTradeNewBar && !isNewBar)
      return;

   // Check max positions
   if(CountPositions(symbol) >= InpMaxPositions)
      return;

   // Min bars between trades
   if(lastTradeTime > 0)
   {
      int barsSince = Bars(symbol, PERIOD_M15, lastTradeTime, TimeCurrent());
      if(barsSince < InpMinBarsBetween)
         return;
   }

   // Check risk
   if(!riskMgr.CanOpenTrade())
      return;

   // --- Next Candle Entry: Execute pending signal at open of new bar ---
   if(InpNextCandleEntry && isNewBar && pendingSignalType != 0 && pendingSignalBar == lastBarTime)
   {
      double openPrice = iOpen(symbol, PERIOD_M15, 0);
      if(pendingSignalType == 1)
      {
         if(OpenBuyAtPrice(symbol, riskMgr, openPrice))
            lastTradeTime = TimeCurrent();
      }
      else if(pendingSignalType == 2)
      {
         if(OpenSellAtPrice(symbol, riskMgr, openPrice))
            lastTradeTime = TimeCurrent();
      }
      // Clear pending after attempt (success or fail) to avoid stale signals
      pendingSignalType = 0;
      pendingSignalBar = 0;
   }

   lastBarTime = currentBarTime;

   // Run MTF analysis
   mtfAnalyzer.Analyze();

   double price = SymbolInfoDouble(symbol, SYMBOL_BID);
   double zoneHigh, zoneLow;

   // BUY Signal
   if(MathAbs(mtfAnalyzer.GetConfluenceScore()) >= InpMinConfluence &&
      mtfAnalyzer.HasBullishConfluence())
   {
      bool hasEntryZone = mtfAnalyzer.GetBuyEntryZone(zoneHigh, zoneLow);
      if(!InpRequireFVG || hasEntryZone)
      {
         if(!hasEntryZone || (price >= zoneLow && price <= zoneHigh))
         {
            if(InpNextCandleEntry)
            {
               pendingSignalType = 1;
               pendingSignalBar = currentBarTime;
            }
            else if(OpenBuy(symbol, riskMgr))
            {
               lastTradeTime = TimeCurrent();
            }
         }
      }
   }

   // SELL Signal
   if(MathAbs(mtfAnalyzer.GetConfluenceScore()) >= InpMinConfluence &&
      mtfAnalyzer.HasBearishConfluence())
   {
      bool hasEntryZone = mtfAnalyzer.GetSellEntryZone(zoneHigh, zoneLow);
      if(!InpRequireFVG || hasEntryZone)
      {
         if(!hasEntryZone || (price >= zoneLow && price <= zoneHigh))
         {
            if(InpNextCandleEntry)
            {
               pendingSignalType = 2;
               pendingSignalBar = currentBarTime;
            }
            else if(OpenSell(symbol, riskMgr))
            {
               lastTradeTime = TimeCurrent();
            }
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Open BUY position (at current ask)                                 |
//+------------------------------------------------------------------+
bool OpenBuy(string symbol, CRiskManager &riskMgr)
{
   double price = SymbolInfoDouble(symbol, SYMBOL_ASK);
   return OpenBuyAtPrice(symbol, riskMgr, price);
}

//+------------------------------------------------------------------+
//| Open BUY at specified price (for next candle entry)                |
//+------------------------------------------------------------------+
bool OpenBuyAtPrice(string symbol, CRiskManager &riskMgr, double entryPrice)
{
   double sl = riskMgr.GetStopLossBuy(entryPrice);
   double lots = riskMgr.CalculateLotSizeByRisk(entryPrice, sl);

   if(lots < SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN))
   {
      Print("Lot size too small for ", symbol);
      return false;
   }

   if(g_trade.Buy(lots, symbol, entryPrice, sl, 0, "SMC Buy"))
   {
      Print("BUY opened: ", symbol, " Lots: ", lots, " Entry: ", entryPrice, " SL: ", sl);
      return true;
   }
   Print("BUY failed: ", symbol, " Error: ", GetLastError());
   return false;
}

//+------------------------------------------------------------------+
//| Open SELL position (at current bid)                                |
//+------------------------------------------------------------------+
bool OpenSell(string symbol, CRiskManager &riskMgr)
{
   double price = SymbolInfoDouble(symbol, SYMBOL_BID);
   return OpenSellAtPrice(symbol, riskMgr, price);
}

//+------------------------------------------------------------------+
//| Open SELL at specified price (for next candle entry)               |
//+------------------------------------------------------------------+
bool OpenSellAtPrice(string symbol, CRiskManager &riskMgr, double entryPrice)
{
   double sl = riskMgr.GetStopLossSell(entryPrice);
   double lots = riskMgr.CalculateLotSizeByRisk(entryPrice, sl);

   if(lots < SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN))
   {
      Print("Lot size too small for ", symbol);
      return false;
   }

   if(g_trade.Sell(lots, symbol, entryPrice, sl, 0, "SMC Sell"))
   {
      Print("SELL opened: ", symbol, " Lots: ", lots, " Entry: ", entryPrice, " SL: ", sl);
      return true;
   }
   Print("SELL failed: ", symbol, " Error: ", GetLastError());
   return false;
}

//+------------------------------------------------------------------+
//| Count positions for symbol                                         |
//+------------------------------------------------------------------+
int CountPositions(string symbol)
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(g_positionInfo.SelectByIndex(i))
      {
         if(g_positionInfo.Symbol() == symbol && g_positionInfo.Magic() == InpMagicNumber)
            count++;
      }
   }
   return count;
}
