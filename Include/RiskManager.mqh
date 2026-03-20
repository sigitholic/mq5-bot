//+------------------------------------------------------------------+
//|                                                    RiskManager.mqh |
//|                        SMC Trading Bot - Strict Risk Management    |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __RISK_MANAGER_MQH__
#define __RISK_MANAGER_MQH__

#include <Trade\Trade.mqh>
#include <Trade\PositionInfo.mqh>
#include <Trade\SymbolInfo.mqh>

//+------------------------------------------------------------------+
//| CRiskManager - 1% Risk, ATR-based stops, position sizing          |
//+------------------------------------------------------------------+
class CRiskManager
{
private:
   string            m_symbol;
   int               m_timeframe;
   double            m_riskPercent;      // Risk per trade (default 1%)
   double            m_atrMultiplier;     // ATR multiplier for SL
   int               m_atrPeriod;
   double            m_maxLotSize;
   double            m_minLotSize;
   double            m_lotStep;
   CTrade            m_trade;
   CPositionInfo     m_positionInfo;
   CSymbolInfo       m_symbolInfo;

   double            GetATR(int period = 0);
   double            NormalizeLot(double lots);

public:
                     CRiskManager();
                    ~CRiskManager();

   void              SetSymbol(string symbol);
   void              SetTimeframe(int tf) { m_timeframe = tf; }
   void              SetRiskPercent(double percent) { m_riskPercent = MathMax(0.01, MathMin(10.0, percent)); }
   void              SetATRMultiplier(double mult) { m_atrMultiplier = MathMax(0.5, mult); }
   void              SetATRPeriod(int period) { m_atrPeriod = MathMax(5, period); }
   void              SetMaxLotSize(double lots) { m_maxLotSize = lots; }
   void              SetMinLotSize(double lots) { m_minLotSize = lots; }

   bool              Init();

   // Position sizing
   double            CalculateLotSize(double stopLossPoints);
   double            CalculateLotSizeByRisk(double entryPrice, double stopLossPrice);

   // ATR-based stops
   double            GetATRStopDistance();
   double            GetStopLossBuy(double entryPrice);
   double            GetStopLossSell(double entryPrice);

   // Validation
   bool              CanOpenTrade();
   int               GetOpenPositionsCount();
   double            GetAccountRiskExposure();
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CRiskManager::CRiskManager()
{
   m_symbol = _Symbol;
   m_timeframe = PERIOD_H1;
   m_riskPercent = 1.0;
   m_atrMultiplier = 2.0;
   m_atrPeriod = 14;
   m_maxLotSize = 10.0;
   m_minLotSize = 0.01;
   m_lotStep = 0.01;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CRiskManager::~CRiskManager()
{
}

//+------------------------------------------------------------------+
//| Set symbol and refresh info                                       |
//+------------------------------------------------------------------+
void CRiskManager::SetSymbol(string symbol)
{
   m_symbol = symbol;
   if(m_symbolInfo.Name() != m_symbol)
      m_symbolInfo.Name(m_symbol);
}

//+------------------------------------------------------------------+
//| Initialize - get symbol specs                                     |
//+------------------------------------------------------------------+
bool CRiskManager::Init()
{
   if(!m_symbolInfo.Name(m_symbol))
      return false;
   if(!m_symbolInfo.RefreshRates())
      return false;

   m_lotStep = m_symbolInfo.LotsStep();
   m_minLotSize = m_symbolInfo.LotsMin();
   m_maxLotSize = m_symbolInfo.LotsMax();

   m_trade.SetExpertMagicNumber(123456);
   m_trade.SetDeviationInPoints(30);
   m_trade.SetTypeFilling(ORDER_FILLING_IOC);

   return true;
}

//+------------------------------------------------------------------+
//| Get ATR value                                                     |
//+------------------------------------------------------------------+
double CRiskManager::GetATR(int period = 0)
{
   if(period <= 0)
      period = m_atrPeriod;

   int atrHandle = iATR(m_symbol, m_timeframe, period);
   if(atrHandle == INVALID_HANDLE)
      return 0;

   double atr[];
   ArraySetAsSeries(atr, true);
   if(CopyBuffer(atrHandle, 0, 0, 1, atr) < 1)
   {
      IndicatorRelease(atrHandle);
      return 0;
   }

   double value = atr[0];
   IndicatorRelease(atrHandle);
   return value;
}

//+------------------------------------------------------------------+
//| Get ATR-based stop distance in price                              |
//+------------------------------------------------------------------+
double CRiskManager::GetATRStopDistance()
{
   return GetATR() * m_atrMultiplier;
}

//+------------------------------------------------------------------+
//| Get stop loss for BUY (below entry)                               |
//+------------------------------------------------------------------+
double CRiskManager::GetStopLossBuy(double entryPrice)
{
   double atrDist = GetATRStopDistance();
   double sl = entryPrice - atrDist;
   return NormalizeDouble(sl, m_symbolInfo.Digits());
}

//+------------------------------------------------------------------+
//| Get stop loss for SELL (above entry)                              |
//+------------------------------------------------------------------+
double CRiskManager::GetStopLossSell(double entryPrice)
{
   double atrDist = GetATRStopDistance();
   double sl = entryPrice + atrDist;
   return NormalizeDouble(sl, m_symbolInfo.Digits());
}

//+------------------------------------------------------------------+
//| Calculate lot size based on risk and SL distance (in price)      |
//+------------------------------------------------------------------+
double CRiskManager::CalculateLotSize(double stopLossPoints)
{
   if(stopLossPoints <= 0)
      return 0;

   double accountBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskAmount = accountBalance * (m_riskPercent / 100.0);
   double tickValue = m_symbolInfo.TickValue();
   double tickSize = m_symbolInfo.TickSize();

   if(tickSize <= 0 || tickValue <= 0)
      return 0;

   double ticksPerPoint = (m_symbolInfo.Point() > 0) ? tickSize / m_symbolInfo.Point() : 1;
   double valuePerPoint = tickValue * ticksPerPoint;
   double riskPerLot = stopLossPoints * valuePerPoint;

   if(riskPerLot <= 0)
      return 0;

   double lots = riskAmount / riskPerLot;
   return NormalizeLot(lots);
}

//+------------------------------------------------------------------+
//| Calculate lot size from entry and SL price                        |
//+------------------------------------------------------------------+
double CRiskManager::CalculateLotSizeByRisk(double entryPrice, double stopLossPrice)
{
   double slDistance = MathAbs(entryPrice - stopLossPrice);
   double tickValue = m_symbolInfo.TickValue();
   double tickSize = m_symbolInfo.TickSize();

   if(tickSize <= 0 || tickValue <= 0)
      return 0;

   double accountBalance = AccountInfoDouble(ACCOUNT_BALANCE);
   double riskAmount = accountBalance * (m_riskPercent / 100.0);
   double tickCount = slDistance / tickSize;
   double riskPerLot = tickCount * tickValue;

   if(riskPerLot <= 0)
      return 0;

   double lots = riskAmount / riskPerLot;
   return NormalizeLot(lots);
}

//+------------------------------------------------------------------+
//| Normalize lot to symbol specs                                     |
//+------------------------------------------------------------------+
double CRiskManager::NormalizeLot(double lots)
{
   lots = MathFloor(lots / m_lotStep) * m_lotStep;
   lots = MathMax(m_minLotSize, MathMin(m_maxLotSize, lots));
   return NormalizeDouble(lots, 2);
}

//+------------------------------------------------------------------+
//| Check if we can open new trade (exposure limits)                  |
//+------------------------------------------------------------------+
bool CRiskManager::CanOpenTrade()
{
   double exposure = GetAccountRiskExposure();
   return (exposure < m_riskPercent * 2);  // Max 2x risk in market
}

//+------------------------------------------------------------------+
//| Count open positions for this symbol                              |
//+------------------------------------------------------------------+
int CRiskManager::GetOpenPositionsCount()
{
   int count = 0;
   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(m_positionInfo.SelectByIndex(i))
      {
         if(m_positionInfo.Symbol() == m_symbol)
            count++;
      }
   }
   return count;
}

//+------------------------------------------------------------------+
//| Get current risk exposure as % of balance                         |
//+------------------------------------------------------------------+
double CRiskManager::GetAccountRiskExposure()
{
   double totalRisk = 0;
   double balance = AccountInfoDouble(ACCOUNT_BALANCE);

   for(int i = PositionsTotal() - 1; i >= 0; i--)
   {
      if(m_positionInfo.SelectByIndex(i))
      {
         if(m_positionInfo.Symbol() == m_symbol)
         {
            double openPrice = m_positionInfo.PriceOpen();
            double sl = m_positionInfo.StopLoss();
            double volume = m_positionInfo.Volume();
            if(sl > 0)
            {
               double riskPerLot = MathAbs(openPrice - sl) * m_symbolInfo.TickValue() / m_symbolInfo.TickSize();
               totalRisk += riskPerLot * volume;
            }
         }
      }
   }

   return (balance > 0) ? (totalRisk / balance * 100.0) : 0;
}

#endif // __RISK_MANAGER_MQH__
