//+------------------------------------------------------------------+
//|                                                    FVGDetector.mqh |
//|                        SMC Trading Bot - Fair Value Gap Detection  |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __SMC_FVG_DETECTOR_MQH__
#define __SMC_FVG_DETECTOR_MQH__

#include "Structures.mqh"

//+------------------------------------------------------------------+
//| CFVGDetector - Detects Fair Value Gaps on any timeframe           |
//+------------------------------------------------------------------+
class CFVGDetector
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_lookback;
   SFVG              m_fvgs[];
   int               m_fvgCount;

   bool              IsValidBullishFVG(double high1, double low2, double low3);
   bool              IsValidBearishFVG(double low1, double high2, double high3);

public:
                     CFVGDetector();
                    ~CFVGDetector();

   void              SetSymbol(string symbol) { m_symbol = symbol; }
   void              SetTimeframe(ENUM_TIMEFRAMES tf) { m_timeframe = tf; }
   void              SetLookback(int bars) { m_lookback = bars; }

   int               Scan();
   int               GetFVGCount() const { return m_fvgCount; }
   bool              GetFVG(int index, SFVG &fvg) const;
   void              CheckMitigation();

   // Get most recent unmitigated FVGs for trade entry
   bool              GetNearestBullishFVG(double &top, double &bottom);
   bool              GetNearestBearishFVG(double &top, double &bottom);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CFVGDetector::CFVGDetector()
{
   m_symbol = _Symbol;
   m_timeframe = PERIOD_CURRENT;
   m_lookback = 100;
   m_fvgCount = 0;
   ArrayResize(m_fvgs, 0);
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CFVGDetector::~CFVGDetector()
{
   ArrayFree(m_fvgs);
}

//+------------------------------------------------------------------+
//| Check if bullish FVG is valid (Candle 1 high < Candle 3 low)       |
//+------------------------------------------------------------------+
bool CFVGDetector::IsValidBullishFVG(double high1, double low2, double low3)
{
   return (low3 > high1 && low2 > high1);
}

//+------------------------------------------------------------------+
//| Check if bearish FVG is valid (Candle 1 low > Candle 3 high)      |
//+------------------------------------------------------------------+
bool CFVGDetector::IsValidBearishFVG(double low1, double high2, double high3)
{
   return (high3 < low1 && high2 < low1);
}

//+------------------------------------------------------------------+
//| Scan for FVGs in lookback period                                  |
//+------------------------------------------------------------------+
int CFVGDetector::Scan()
{
   ArrayFree(m_fvgs);
   m_fvgCount = 0;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(m_symbol, m_timeframe, 0, m_lookback + 5, rates);

   if(copied < 5)
      return 0;

   for(int i = 2; i < copied - 2; i++)
   {
      // Bullish FVG: Gap between candle 1 high and candle 3 low
      if(IsValidBullishFVG(rates[i+1].high, rates[i].low, rates[i-1].low))
      {
         SFVG fvg;
         fvg.bottom = rates[i+1].high;
         fvg.top = MathMin(rates[i].low, rates[i-1].low);
         fvg.time = rates[i].time;
         fvg.type = FVG_BULLISH;
         fvg.timeframe = m_timeframe;
         fvg.mitigated = false;
         fvg.barIndex = i;

         ArrayResize(m_fvgs, m_fvgCount + 1);
         m_fvgs[m_fvgCount] = fvg;
         m_fvgCount++;
      }

      // Bearish FVG: Gap between candle 1 low and candle 3 high
      if(IsValidBearishFVG(rates[i+1].low, rates[i].high, rates[i-1].high))
      {
         SFVG fvg;
         fvg.top = rates[i+1].low;
         fvg.bottom = MathMax(rates[i].high, rates[i-1].high);
         fvg.time = rates[i].time;
         fvg.type = FVG_BEARISH;
         fvg.timeframe = m_timeframe;
         fvg.mitigated = false;
         fvg.barIndex = i;

         ArrayResize(m_fvgs, m_fvgCount + 1);
         m_fvgs[m_fvgCount] = fvg;
         m_fvgCount++;
      }
   }

   CheckMitigation();
   return m_fvgCount;
}

//+------------------------------------------------------------------+
//| Get FVG by index                                                  |
//+------------------------------------------------------------------+
bool CFVGDetector::GetFVG(int index, SFVG &fvg) const
{
   if(index < 0 || index >= m_fvgCount)
      return false;
   fvg = m_fvgs[index];
   return true;
}

//+------------------------------------------------------------------+
//| Check if FVGs have been mitigated by price                        |
//+------------------------------------------------------------------+
void CFVGDetector::CheckMitigation()
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);

   for(int i = 0; i < m_fvgCount; i++)
   {
      if(m_fvgs[i].mitigated)
         continue;

      if(m_fvgs[i].type == FVG_BULLISH && currentPrice <= m_fvgs[i].bottom)
         m_fvgs[i].mitigated = true;
      else if(m_fvgs[i].type == FVG_BEARISH && currentPrice >= m_fvgs[i].top)
         m_fvgs[i].mitigated = true;
   }
}

//+------------------------------------------------------------------+
//| Get nearest unmitigated bullish FVG                               |
//+------------------------------------------------------------------+
bool CFVGDetector::GetNearestBullishFVG(double &top, double &bottom)
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double nearestDist = DBL_MAX;
   bool found = false;

   for(int i = 0; i < m_fvgCount; i++)
   {
      if(!m_fvgs[i].mitigated && m_fvgs[i].type == FVG_BULLISH)
      {
         if(currentPrice > m_fvgs[i].top)
         {
            double dist = currentPrice - m_fvgs[i].top;
            if(dist < nearestDist)
            {
               nearestDist = dist;
               top = m_fvgs[i].top;
               bottom = m_fvgs[i].bottom;
               found = true;
            }
         }
      }
   }
   return found;
}

//+------------------------------------------------------------------+
//| Get nearest unmitigated bearish FVG                               |
//+------------------------------------------------------------------+
bool CFVGDetector::GetNearestBearishFVG(double &top, double &bottom)
{
   double currentPrice = SymbolInfoDouble(m_symbol, SYMBOL_BID);
   double nearestDist = DBL_MAX;
   bool found = false;

   for(int i = 0; i < m_fvgCount; i++)
   {
      if(!m_fvgs[i].mitigated && m_fvgs[i].type == FVG_BEARISH)
      {
         if(currentPrice < m_fvgs[i].bottom)
         {
            double dist = m_fvgs[i].bottom - currentPrice;
            if(dist < nearestDist)
            {
               nearestDist = dist;
               top = m_fvgs[i].top;
               bottom = m_fvgs[i].bottom;
               found = true;
            }
         }
      }
   }
   return found;
}

#endif // __SMC_FVG_DETECTOR_MQH__
