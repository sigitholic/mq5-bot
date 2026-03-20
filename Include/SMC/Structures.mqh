//+------------------------------------------------------------------+
//|                                                    Structures.mqh |
//|                        SMC Trading Bot - Common Data Structures   |
//+------------------------------------------------------------------+
#property copyright "SMC Trading Bot"
#property version   "1.00"
#property strict

#ifndef __SMC_STRUCTURES_MQH__
#define __SMC_STRUCTURES_MQH__

//+------------------------------------------------------------------+
//| FVG (Fair Value Gap) Structure                                   |
//+------------------------------------------------------------------+
enum ENUM_FVG_TYPE
{
   FVG_BULLISH,   // Bullish FVG - price gap up
   FVG_BEARISH    // Bearish FVG - price gap down
};

struct SFVG
{
   double            top;           // Top of FVG
   double            bottom;        // Bottom of FVG
   datetime          time;          // Time of formation
   ENUM_FVG_TYPE     type;          // Bullish or Bearish
   ENUM_TIMEFRAMES   timeframe;     // Timeframe of formation
   bool              mitigated;     // Has FVG been filled
   int               barIndex;      // Bar index when formed
};

//+------------------------------------------------------------------+
//| Order Block Structure                                             |
//+------------------------------------------------------------------+
enum ENUM_OB_TYPE
{
   OB_BULLISH,     // Bullish Order Block
   OB_BEARISH     // Bearish Order Block
};

struct SOrderBlock
{
   double            high;          // High of OB candle
   double            low;           // Low of OB candle
   double            open;          // Open price
   double            close;         // Close price
   datetime          time;          // Time of formation
   ENUM_OB_TYPE     type;          // Bullish or Bearish
   ENUM_TIMEFRAMES   timeframe;     // Timeframe
   bool              valid;         // Still valid (not mitigated)
   int               barIndex;      // Bar index
};

//+------------------------------------------------------------------+
//| Market Structure Shift (MSS) Structure                            |
//+------------------------------------------------------------------+
enum ENUM_MSS_TYPE
{
   MSS_BULLISH,    // Bullish MSS - structure broke upward
   MSS_BEARISH    // Bearish MSS - structure broke downward
};

struct SMSS
{
   double            breakLevel;    // Level where structure broke
   datetime          time;          // Time of MSS
   ENUM_MSS_TYPE    type;          // Bullish or Bearish
   ENUM_TIMEFRAMES   timeframe;     // Timeframe
   double            prevHigh;      // Previous swing high
   double            prevLow;       // Previous swing low
   int               barIndex;      // Bar index
};

//+------------------------------------------------------------------+
//| Swing Point Structure                                             |
//+------------------------------------------------------------------+
enum ENUM_SWING_TYPE
{
   SWING_HIGH,
   SWING_LOW
};

struct SSwingPoint
{
   double            price;
   datetime          time;
   ENUM_SWING_TYPE  type;
   int               barIndex;
   ENUM_TIMEFRAMES   timeframe;
};

#endif // __SMC_STRUCTURES_MQH__
