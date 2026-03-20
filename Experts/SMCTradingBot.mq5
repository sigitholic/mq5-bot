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
   if(InpTradeBTCUSD)
      ProcessSymbol(InpSymbol1, g_riskBTC, g_mtfBTC, g_lastBarTimeBTC, g_lastTradeTimeBTC);

   if(InpTradeXAUUSD)
      ProcessSymbol(InpSymbol2, g_riskXAU, g_mtfXAU, g_lastBarTimeXAU, g_lastTradeTimeXAU);
}

//+------------------------------------------------------------------+
//| Process trading logic for a symbol                                 |
//+------------------------------------------------------------------+
void ProcessSymbol(string symbol, CRiskManager &riskMgr, CMTFAnalyzer &mtfAnalyzer,
                   datetime &lastBarTime, datetime &lastTradeTime)
{
   // New bar filter
   datetime currentBarTime = iTime(symbol, PERIOD_M15, 0);
   if(InpTradeNewBar && currentBarTime == lastBarTime)
      return;
   lastBarTime = currentBarTime;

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

   // Run MTF analysis
   mtfAnalyzer.Analyze();

   // Check risk
   if(!riskMgr.CanOpenTrade())
      return;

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
            if(OpenBuy(symbol, riskMgr))
               lastTradeTime = TimeCurrent();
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
            if(OpenSell(symbol, riskMgr))
               lastTradeTime = TimeCurrent();
         }
      }
   }
}

//+------------------------------------------------------------------+
//| Open BUY position                                                  |
//+------------------------------------------------------------------+
bool OpenBuy(string symbol, CRiskManager &riskMgr)
{
   double price = SymbolInfoDouble(symbol, SYMBOL_ASK);
   double sl = riskMgr.GetStopLossBuy(price);
   double lots = riskMgr.CalculateLotSizeByRisk(price, sl);

   if(lots < SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN))
   {
      Print("Lot size too small for ", symbol);
      return false;
   }

   if(g_trade.Buy(lots, symbol, price, sl, 0, "SMC Buy"))
   {
      Print("BUY opened: ", symbol, " Lots: ", lots, " SL: ", sl);
      return true;
   }
   Print("BUY failed: ", symbol, " Error: ", GetLastError());
   return false;
}

//+------------------------------------------------------------------+
//| Open SELL position                                                 |
//+------------------------------------------------------------------+
bool OpenSell(string symbol, CRiskManager &riskMgr)
{
   double price = SymbolInfoDouble(symbol, SYMBOL_BID);
   double sl = riskMgr.GetStopLossSell(price);
   double lots = riskMgr.CalculateLotSizeByRisk(price, sl);

   if(lots < SymbolInfoDouble(symbol, SYMBOL_VOLUME_MIN))
   {
      Print("Lot size too small for ", symbol);
      return false;
   }

   if(g_trade.Sell(lots, symbol, price, sl, 0, "SMC Sell"))
   {
      Print("SELL opened: ", symbol, " Lots: ", lots, " SL: ", sl);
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
