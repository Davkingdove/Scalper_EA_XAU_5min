//+------------------------------------------------------------------+
//| Gold Wick Reversal Scalper M5                                    |
//+------------------------------------------------------------------+
#property strict

#include <Trade/Trade.mqh>
CTrade trade;

// ================= INPUTS =================
input double LotSize      = 0.01;
input double TargetMinUSD = 0.7;
input double TargetMaxUSD = 1.0;
input int    WickPips     = 30;
input int    MaxSeconds   = 180; // first 3 minutes

// ================= GLOBALS =================
datetime candleTime;
double   candleOpen;
double   wickHigh, wickLow;
bool     tradeOpened = false;

// Pip calculation for GOLD
double PipValue()
{
   return (_Digits == 2 || _Digits == 3) ? 0.01 : 0.1;
}

// Spread loss threshold
double MaxLoss()
{
   double spread = SymbolInfoInteger(_Symbol, SYMBOL_SPREAD);
   return 3 * spread * LotSize;
}

//+------------------------------------------------------------------+
void OnTick()
{
 // Print initialization message
   Print("Gold Reversal Bot initialized on ", _Symbol);
   Print("Lot Size: ", LotSize);
   Print("Wick Height: ", WickPips , " pips");
   Print("Take Profit: $", TargetMinUSD);

   if(_Period != PERIOD_M5) return;

   datetime currentCandle = iTime(_Symbol, PERIOD_M5, 0);

   // New candle reset
   if(currentCandle != candleTime)
   {
      candleTime  = currentCandle;
      candleOpen  = iOpen(_Symbol, PERIOD_M5, 0);
      wickHigh    = candleOpen;
      wickLow     = candleOpen;
      tradeOpened = false;
   }

   // Only first 3 minutes
   if(TimeCurrent() - candleTime > MaxSeconds) return;

   double bid = SymbolInfoDouble(_Symbol, SYMBOL_BID);
   double ask = SymbolInfoDouble(_Symbol, SYMBOL_ASK);
   double pip = PipValue();

   wickHigh = MathMax(wickHigh, bid);
   wickLow  = MathMin(wickLow, bid);

   double wickSizeUp   = (wickHigh - candleOpen) / pip;
   double wickSizeDown = (candleOpen - wickLow) / pip;

   // ================= SELL SETUP =================
   if(!tradeOpened && wickSizeUp >= WickPips)
   {
      if(bid < wickHigh && bid < candleOpen)
      {
         if(trade.Sell(LotSize, _Symbol))
            tradeOpened = true;
      }
   }

   // ================= BUY SETUP =================
   if(!tradeOpened && wickSizeDown >= WickPips)
   {
      if(bid > wickLow && bid > candleOpen)
      {
         if(trade.Buy(LotSize, _Symbol))
            tradeOpened = true;
      }
   }

   // ================= TRADE MANAGEMENT =================
   if(PositionSelect(_Symbol))
   {
      double profit = PositionGetDouble(POSITION_PROFIT);
      double entry  = PositionGetDouble(POSITION_PRICE_OPEN);
      long   type   = PositionGetInteger(POSITION_TYPE);

      // Target reached
      if(profit >= TargetMinUSD && profit <= TargetMaxUSD)
      {
         trade.PositionClose(_Symbol);
         return;
      }

      // Wick retracement 70%
      if(type == POSITION_TYPE_SELL)
      {
         double retrace = wickHigh - (wickHigh - wickLow) * 0.7;
         if(bid > retrace) trade.PositionClose(_Symbol);
      }

      if(type == POSITION_TYPE_BUY)
      {
         double retrace = wickLow + (wickHigh - wickLow) * 0.7;
         if(bid < retrace) trade.PositionClose(_Symbol);
      }

      // Spread-based stop
      if(profit <= -MaxLoss())
         trade.PositionClose(_Symbol);
   }
}
//+------------------------------------------------------------------+
