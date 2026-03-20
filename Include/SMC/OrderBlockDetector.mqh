//+------------------------------------------------------------------+
//|                                            OrderBlockDetector.mqh |
//|                        SMC Trading Bot - Order Block Detection    |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __SMC_ORDERBLOCK_DETECTOR_MQH__
#define __SMC_ORDERBLOCK_DETECTOR_MQH__

#include "Structures.mqh"

//+------------------------------------------------------------------+
//| COrderBlockDetector - Detects Order Blocks (last opposite candle) |
//+------------------------------------------------------------------+
class COrderBlockDetector
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_lookback;
   int               m_obStrength;      // Number of candles in OB
   SOrderBlock       m_obs[];
   int               m_obCount;

   bool              IsBullishOB(const MqlRates &candle, const MqlRates &prev);
   bool              IsBearishOB(const MqlRates &candle, const MqlRates &prev);

public:
                     COrderBlockDetector();
                    ~COrderBlockDetector();

   void              SetSymbol(string symbol) { m_symbol = symbol; }
   void              SetTimeframe(ENUM_TIMEFRAMES tf) { m_timeframe = tf; }
   void              SetLookback(int bars) { m_lookback = bars; }
   void              SetOBStrength(int strength) { m_obStrength = MathMax(1, strength); }

   int               Scan();
   int               GetOBCount() const { return m_obCount; }
   bool              GetOB(int index, SOrderBlock &ob) const;
   void              CheckMitigation();

   // Get valid OBs for trade entry
   bool              GetNearestBullishOB(double &high, double &low);
   bool              GetNearestBearishOB(double &high, double &low);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
COrderBlockDetector::COrderBlockDetector()
{
   m_symbol = _Symbol;
   m_timeframe = PERIOD_CURRENT;
   m_lookback = 50;
   m_obStrength = 1;
   m_obCount = 0;
   ArrayResize(m_obs, 0);
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
COrderBlockDetector::~COrderBlockDetector()
{
   ArrayFree(m_obs);
}

//+------------------------------------------------------------------+
//| Bullish OB: Last bearish candle before strong bullish move        |
//+------------------------------------------------------------------+
bool COrderBlockDetector::IsBullishOB(const MqlRates &candle, const MqlRates &prev)
{
   // Candle must be bearish (close < open)
   if(candle.close >= candle.open)
      return false;
   // Next candle must be strongly bullish
   if(prev.close <= prev.open)
      return false;
   double bodySize = MathAbs(prev.close - prev.open);
   double prevBody = MathAbs(candle.close - candle.open);
   return (bodySize > prevBody * 0.5);  // Strong momentum
}

//+------------------------------------------------------------------+
//| Bearish OB: Last bullish candle before strong bearish move        |
//+------------------------------------------------------------------+
bool COrderBlockDetector::IsBearishOB(const MqlRates &candle, const MqlRates &prev)
{
   if(candle.close <= candle.open)
      return false;
   if(prev.close >= prev.open)
      return false;
   double bodySize = MathAbs(prev.close - prev.open);
   double prevBody = MathAbs(candle.close - candle.open);
   return (bodySize > prevBody * 0.5);
}

//+------------------------------------------------------------------+
//| Scan for Order Blocks                                             |
//+------------------------------------------------------------------+
int COrderBlockDetector::Scan()
{
   ArrayFree(m_obs);
   m_obCount = 0;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(m_symbol, (ENUM_TIMEFRAMES)m_timeframe, 0, m_lookback + 5, rates);

   if(copied < 4)
      return 0;

   for(int i = 1; i < copied - 1; i++)
   {
      if(IsBullishOB(rates[i+1], rates[i]))
      {
         SOrderBlock ob;
         ob.high = rates[i+1].high;
         ob.low = rates[i+1].low;
         ob.open = rates[i+1].open;
         ob.close = rates[i+1].close;
         ob.time = rates[i+1].time;
         ob.type = OB_BULLISH;
         ob.timeframe = m_timeframe;
         ob.valid = true;
         ob.barIndex = i + 1;

         ArrayResize(m_obs, m_obCount + 1);
         m_obs[m_obCount] = ob;
         m_obCount++;
      }

      if(IsBearishOB(rates[i+1], rates[i]))
      {
         SOrderBlock ob;
         ob.high = rates[i+1].high;
         ob.low = rates[i+1].low;
         ob.open = rates[i+1].open;
         ob.close = rates[i+1].close;
         ob.time = rates[i+1].time;
         ob.type = OB_BEARISH;
         ob.timeframe = m_timeframe;
         ob.valid = true;
         ob.barIndex = i + 1;

         ArrayResize(m_obs, m_obCount + 1);
         m_obs[m_obCount] = ob;
         m_obCount++;
      }
   }

   CheckMitigation();
   return m_obCount;
}

//+------------------------------------------------------------------+
//| Get OB by index                                                   |
//+------------------------------------------------------------------+
bool COrderBlockDetector::GetOB(int index, SOrderBlock &ob) const
{
   if(index < 0 || index >= m_obCount)
      return false;
   ob = m_obs[index];
   return true;
}

//+------------------------------------------------------------------+
//| Check if OBs have been mitigated                                  |
//+------------------------------------------------------------------+
void COrderBlockDetector::CheckMitigation()
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);

   for(int i = 0; i < m_obCount; i++)
   {
      if(!m_obs[i].valid)
         continue;

      if(m_obs[i].type == OB_BULLISH && currentPrice <= m_obs[i].low)
         m_obs[i].valid = false;
      else if(m_obs[i].type == OB_BEARISH && currentPrice >= m_obs[i].high)
         m_obs[i].valid = false;
   }
}

//+------------------------------------------------------------------+
//| Get nearest valid bullish OB                                      |
//+------------------------------------------------------------------+
bool COrderBlockDetector::GetNearestBullishOB(double &high, double &low)
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double nearestDist = DBL_MAX;
   bool found = false;

   for(int i = 0; i < m_obCount; i++)
   {
      if(m_obs[i].valid && m_obs[i].type == OB_BULLISH)
      {
         if(currentPrice > m_obs[i].high)
         {
            double dist = currentPrice - m_obs[i].high;
            if(dist < nearestDist)
            {
               nearestDist = dist;
               high = m_obs[i].high;
               low = m_obs[i].low;
               found = true;
            }
         }
      }
   }
   return found;
}

//+------------------------------------------------------------------+
//| Get nearest valid bearish OB                                      |
//+------------------------------------------------------------------+
bool COrderBlockDetector::GetNearestBearishOB(double &high, double &low)
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double nearestDist = DBL_MAX;
   bool found = false;

   for(int i = 0; i < m_obCount; i++)
   {
      if(m_obs[i].valid && m_obs[i].type == OB_BEARISH)
      {
         if(currentPrice < m_obs[i].low)
         {
            double dist = m_obs[i].low - currentPrice;
            if(dist < nearestDist)
            {
               nearestDist = dist;
               high = m_obs[i].high;
               low = m_obs[i].low;
               found = true;
            }
         }
      }
   }
   return found;
}

#endif // __SMC_ORDERBLOCK_DETECTOR_MQH__
