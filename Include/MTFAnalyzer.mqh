//+------------------------------------------------------------------+
//|                                                   MTFAnalyzer.mqh |
//|                        SMC Trading Bot - Multi-Timeframe Analysis  |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __MTF_ANALYZER_MQH__
#define __MTF_ANALYZER_MQH__

#include "SMC/Structures.mqh"
#include "SMC/MSSDetector.mqh"
#include "SMC/FVGDetector.mqh"
#include "SMC/OrderBlockDetector.mqh"

//+------------------------------------------------------------------+
//| CMTFAnalyzer - H4/H1/M15 confluence analysis                      |
//+------------------------------------------------------------------+
class CMTFAnalyzer
{
private:
   string            m_symbol;
   ENUM_TIMEFRAMES   m_tfHigher;         // H4
   ENUM_TIMEFRAMES   m_tfMedium;         // H1
   ENUM_TIMEFRAMES   m_tfLower;          // M15

   CMSSDetector      m_mssH4;
   CMSSDetector      m_mssH1;
   CMSSDetector      m_mssM15;

   CFVGDetector      m_fvgH4;
   CFVGDetector      m_fvgH1;
   CFVGDetector      m_fvgM15;

   COrderBlockDetector m_obH4;
   COrderBlockDetector m_obH1;
   COrderBlockDetector m_obM15;

   bool              m_bullishConfluence;
   bool              m_bearishConfluence;
   int               m_confluenceScore;   // -3 to +3

public:
                     CMTFAnalyzer();
                    ~CMTFAnalyzer();

   void              SetSymbol(string symbol);

   void              Analyze();
   bool              HasBullishConfluence() const { return m_bullishConfluence; }
   bool              HasBearishConfluence() const { return m_bearishConfluence; }
   int               GetConfluenceScore() const { return m_confluenceScore; }

   // Entry zone validation
   bool              IsValidBuyZone(double price);
   bool              IsValidSellZone(double price);

   // Get SMC levels for entry
   bool              GetBuyEntryZone(double &zoneHigh, double &zoneLow);
   bool              GetSellEntryZone(double &zoneHigh, double &zoneLow);
};

//+------------------------------------------------------------------+
//| Constructor                                                       |
//+------------------------------------------------------------------+
CMTFAnalyzer::CMTFAnalyzer()
{
   m_symbol = _Symbol;
   m_tfHigher = PERIOD_H4;
   m_tfMedium = PERIOD_H1;
   m_tfLower = PERIOD_M15;
   m_bullishConfluence = false;
   m_bearishConfluence = false;
   m_confluenceScore = 0;
}

//+------------------------------------------------------------------+
//| Destructor                                                        |
//+------------------------------------------------------------------+
CMTFAnalyzer::~CMTFAnalyzer()
{
}

//+------------------------------------------------------------------+
//| Set symbol for all detectors                                      |
//+------------------------------------------------------------------+
void CMTFAnalyzer::SetSymbol(string symbol)
{
   m_symbol = symbol;
   m_mssH4.SetSymbol(symbol);
   m_mssH1.SetSymbol(symbol);
   m_mssM15.SetSymbol(symbol);
   m_fvgH4.SetSymbol(symbol);
   m_fvgH1.SetSymbol(symbol);
   m_fvgM15.SetSymbol(symbol);
   m_obH4.SetSymbol(symbol);
   m_obH1.SetSymbol(symbol);
   m_obM15.SetSymbol(symbol);
}

//+------------------------------------------------------------------+
//| Run full MTF analysis                                             |
//+------------------------------------------------------------------+
void CMTFAnalyzer::Analyze()
{
   m_confluenceScore = 0;
   m_bullishConfluence = false;
   m_bearishConfluence = false;

   // Configure and scan all timeframes
   m_mssH4.SetTimeframe(m_tfHigher);
   m_mssH4.SetLookback(50);
   m_mssH4.Scan();

   m_mssH1.SetTimeframe(m_tfMedium);
   m_mssH1.SetLookback(50);
   m_mssH1.Scan();

   m_mssM15.SetTimeframe(m_tfLower);
   m_mssM15.SetLookback(50);
   m_mssM15.Scan();

   m_fvgH4.SetTimeframe(m_tfHigher);
   m_fvgH4.SetLookback(50);
   m_fvgH4.Scan();

   m_fvgH1.SetTimeframe(m_tfMedium);
   m_fvgH1.SetLookback(50);
   m_fvgH1.Scan();

   m_fvgM15.SetTimeframe(m_tfLower);
   m_fvgM15.SetLookback(50);
   m_fvgM15.Scan();

   m_obH4.SetTimeframe(m_tfHigher);
   m_obH4.SetLookback(30);
   m_obH4.Scan();

   m_obH1.SetTimeframe(m_tfMedium);
   m_obH1.SetLookback(30);
   m_obH1.Scan();

   m_obM15.SetTimeframe(m_tfLower);
   m_obM15.SetLookback(30);
   m_obM15.Scan();

   // Calculate confluence: all 3 TFs must align
   bool h4Bull = m_mssH4.IsBullishBias();
   bool h1Bull = m_mssH1.IsBullishBias();
   bool m15Bull = m_mssM15.IsBullishBias();

   bool h4Bear = m_mssH4.IsBearishBias();
   bool h1Bear = m_mssH1.IsBearishBias();
   bool m15Bear = m_mssM15.IsBearishBias();

   if(h4Bull && h1Bull && m15Bull)
   {
      m_bullishConfluence = true;
      m_confluenceScore = 3;
   }
   else if(h4Bear && h1Bear && m15Bear)
   {
      m_bearishConfluence = true;
      m_confluenceScore = -3;
   }
   else
   {
      // Partial confluence
      int bullCount = (h4Bull ? 1 : 0) + (h1Bull ? 1 : 0) + (m15Bull ? 1 : 0);
      int bearCount = (h4Bear ? 1 : 0) + (h1Bear ? 1 : 0) + (m15Bear ? 1 : 0);
      m_confluenceScore = bullCount - bearCount;
      m_bullishConfluence = (m_confluenceScore >= 2);
      m_bearishConfluence = (m_confluenceScore <= -2);
   }
}

//+------------------------------------------------------------------+
//| Check if price is in valid buy zone (FVG/OB confluence)           |
//+------------------------------------------------------------------+
bool CMTFAnalyzer::IsValidBuyZone(double price)
{
   if(!m_bullishConfluence)
      return false;

   double fvgTop, fvgBottom, obHigh, obLow;
   bool inFVG = false;
   bool inOB = false;

   if(m_fvgM15.GetNearestBullishFVG(fvgTop, fvgBottom))
      inFVG = (price >= fvgBottom && price <= fvgTop);
   if(m_obM15.GetNearestBullishOB(obHigh, obLow))
      inOB = (price >= obLow && price <= obHigh);

   return (inFVG || inOB);
}

//+------------------------------------------------------------------+
//| Check if price is in valid sell zone                              |
//+------------------------------------------------------------------+
bool CMTFAnalyzer::IsValidSellZone(double price)
{
   if(!m_bearishConfluence)
      return false;

   double fvgTop, fvgBottom, obHigh, obLow;
   bool inFVG = false;
   bool inOB = false;

   if(m_fvgM15.GetNearestBearishFVG(fvgTop, fvgBottom))
      inFVG = (price >= fvgBottom && price <= fvgTop);
   if(m_obM15.GetNearestBearishOB(obHigh, obLow))
      inOB = (price >= obLow && price <= obHigh);

   return (inFVG || inOB);
}

//+------------------------------------------------------------------+
//| Get buy entry zone from M15 FVG/OB                                 |
//+------------------------------------------------------------------+
bool CMTFAnalyzer::GetBuyEntryZone(double &zoneHigh, double &zoneLow)
{
   if(!m_bullishConfluence)
      return false;

   double fvgTop = 0, fvgBottom = 0;
   double obHigh = 0, obLow = 0;
   bool hasFVG = m_fvgM15.GetNearestBullishFVG(fvgTop, fvgBottom);
   bool hasOB = m_obM15.GetNearestBullishOB(obHigh, obLow);

   if(hasFVG && hasOB)
   {
      zoneLow = MathMin(fvgBottom, obLow);
      zoneHigh = MathMax(fvgTop, obHigh);
      return true;
   }
   if(hasFVG)
   {
      zoneLow = fvgBottom;
      zoneHigh = fvgTop;
      return true;
   }
   if(hasOB)
   {
      zoneLow = obLow;
      zoneHigh = obHigh;
      return true;
   }
   return false;
}

//+------------------------------------------------------------------+
//| Get sell entry zone from M15 FVG/OB                                |
//+------------------------------------------------------------------+
bool CMTFAnalyzer::GetSellEntryZone(double &zoneHigh, double &zoneLow)
{
   if(!m_bearishConfluence)
      return false;

   double fvgTop = 0, fvgBottom = 0;
   double obHigh = 0, obLow = 0;
   bool hasFVG = m_fvgM15.GetNearestBearishFVG(fvgTop, fvgBottom);
   bool hasOB = m_obM15.GetNearestBearishOB(obHigh, obLow);

   if(hasFVG && hasOB)
   {
      zoneLow = MathMin(fvgBottom, obLow);
      zoneHigh = MathMax(fvgTop, obHigh);
      return true;
   }
   if(hasFVG)
   {
      zoneLow = fvgBottom;
      zoneHigh = fvgTop;
      return true;
   }
   if(hasOB)
   {
      zoneLow = obLow;
      zoneHigh = obHigh;
      return true;
   }
   return false;
}

#endif // __MTF_ANALYZER_MQH__
