//+------------------------------------------------------------------+
//|                                                    MSSDetector.mqh |
//|                        SMC Trading Bot - Market Structure Shift   |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __SMC_MSS_DETECTOR_MQH__
#define __SMC_MSS_DETECTOR_MQH__

#include "Structures.mqh"

//+------------------------------------------------------------------+
//| CMSSDetector - Detects Market Structure Shifts (Break of Structure)|
//+------------------------------------------------------------------+
class CMSSDetector
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_timeframe;
   int               m_lookback;
   int               m_swingStrength;   // Bars for swing detection
   SMSS              m_mss[];
   int               m_mssCount;
   double            m_lastSwingHigh;
   double            m_lastSwingLow;
   bool              m_bullishBias;
   bool              m_bearishBias;

   bool              IsSwingHigh(const MqlRates &rates[], int index);
   bool              IsSwingLow(const MqlRates &rates[], int index);
   void              UpdateBias();

public:
                     CMSSDetector();
                    ~CMSSDetector();

   void              SetSymbol(string symbol) { m_symbol = symbol; }
   void              SetTimeframe(ENUM_TIMEFRAMES tf) { m_timeframe = tf; }
   void              SetLookback(int bars) { m_lookback = bars; }
   void              SetSwingStrength(int strength) { m_swingStrength = MathMax(1, strength); }

   int               Scan();
   int               GetMSSCount() const { return m_mssCount; }
   bool              GetMSS(int index, SMSS &mss) const;

   // Market bias from structure
   bool              IsBullishBias() const { return m_bullishBias; }
   bool              IsBearishBias() const { return m_bearishBias; }
   double            GetLastSwingHigh() const { return m_lastSwingHigh; }
   double            GetLastSwingLow() const { return m_lastSwingLow; }
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CMSSDetector::CMSSDetector()
{
   m_symbol = _Symbol;
   m_timeframe = PERIOD_CURRENT;
   m_lookback = 50;
   m_swingStrength = 5;
   m_mssCount = 0;
   m_lastSwingHigh = 0;
   m_lastSwingLow = 0;
   m_bullishBias = false;
   m_bearishBias = false;
   ArrayResize(m_mss, 0);
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CMSSDetector::~CMSSDetector()
{
   ArrayFree(m_mss);
}

//+------------------------------------------------------------------+
//| Check if bar is swing high                                        |
//+------------------------------------------------------------------+
bool CMSSDetector::IsSwingHigh(const MqlRates &rates[], int index)
{
   if(index < m_swingStrength || index >= ArraySize(rates) - m_swingStrength)
      return false;

   double high = rates[index].high;
   for(int i = 1; i <= m_swingStrength; i++)
   {
      if(rates[index - i].high >= high || rates[index + i].high >= high)
         return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Check if bar is swing low                                         |
//+------------------------------------------------------------------+
bool CMSSDetector::IsSwingLow(const MqlRates &rates[], int index)
{
   if(index < m_swingStrength || index >= ArraySize(rates) - m_swingStrength)
      return false;

   double low = rates[index].low;
   for(int i = 1; i <= m_swingStrength; i++)
   {
      if(rates[index - i].low <= low || rates[index + i].low <= low)
         return false;
   }
   return true;
}

//+------------------------------------------------------------------+
//| Update market bias from structure                                 |
//+------------------------------------------------------------------+
void CMSSDetector::UpdateBias()
{
   if(m_mssCount == 0)
      return;

   SMSS lastMSS = m_mss[m_mssCount - 1];
   m_bullishBias = (lastMSS.type == MSS_BULLISH);
   m_bearishBias = (lastMSS.type == MSS_BEARISH);
}

//+------------------------------------------------------------------+
//| Scan for Market Structure Shifts                                  |
//+------------------------------------------------------------------+
int CMSSDetector::Scan()
{
   ArrayFree(m_mss);
   m_mssCount = 0;
   m_lastSwingHigh = 0;
   m_lastSwingLow = 0;

   MqlRates rates[];
   ArraySetAsSeries(rates, true);
   int copied = CopyRates(m_symbol, m_timeframe, 0, m_lookback + m_swingStrength * 2, rates);

   if(copied < m_swingStrength * 2 + 2)
      return 0;

   double prevSwingHigh = 0;
   double prevSwingLow = 0;
   bool hadSwingHigh = false;
   bool hadSwingLow = false;

   for(int i = m_swingStrength; i < copied - m_swingStrength; i++)
   {
      if(IsSwingHigh(rates, i))
      {
         m_lastSwingHigh = rates[i].high;
         if(hadSwingLow && prevSwingLow > 0)
         {
            // Check for bullish MSS: Price broke above previous swing high
            if(rates[i].high > prevSwingHigh && prevSwingHigh > 0)
            {
               SMSS mss;
               mss.breakLevel = rates[i].high;
               mss.time = rates[i].time;
               mss.type = MSS_BULLISH;
               mss.timeframe = m_timeframe;
               mss.prevHigh = prevSwingHigh;
               mss.prevLow = prevSwingLow;
               mss.barIndex = i;

               ArrayResize(m_mss, m_mssCount + 1);
               m_mss[m_mssCount] = mss;
               m_mssCount++;
            }
         }
         prevSwingHigh = rates[i].high;
         hadSwingHigh = true;
      }

      if(IsSwingLow(rates, i))
      {
         m_lastSwingLow = rates[i].low;
         if(hadSwingHigh && prevSwingHigh > 0)
         {
            // Check for bearish MSS: Price broke below previous swing low
            if(rates[i].low < prevSwingLow && prevSwingLow > 0)
            {
               SMSS mss;
               mss.breakLevel = rates[i].low;
               mss.time = rates[i].time;
               mss.type = MSS_BEARISH;
               mss.timeframe = m_timeframe;
               mss.prevHigh = prevSwingHigh;
               mss.prevLow = prevSwingLow;
               mss.barIndex = i;

               ArrayResize(m_mss, m_mssCount + 1);
               m_mss[m_mssCount] = mss;
               m_mssCount++;
            }
         }
         prevSwingLow = rates[i].low;
         hadSwingLow = true;
      }
   }

   UpdateBias();
   return m_mssCount;
}

//+------------------------------------------------------------------+
//| Get MSS by index                                                  |
//+------------------------------------------------------------------+
bool CMSSDetector::GetMSS(int index, SMSS &mss) const
{
   if(index < 0 || index >= m_mssCount)
      return false;
   mss = m_mss[index];
   return true;
}

#endif // __SMC_MSS_DETECTOR_MQH__
