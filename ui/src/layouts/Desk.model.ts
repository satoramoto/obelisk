// The Desk layout (Figma: Layouts / Desk 1920, read-only): Coinbase Advanced's arrangement on a
// 12-column snap grid. Strip across the top, watchlist left, chart centre with compare and
// positions under it, book and trades right. Sizes are the grid's at 1920 × 1080.
import { h } from '../view';
import { appBarView } from '../widgets/AppBar/AppBar.model';
import { marketStripView } from '../widgets/MarketStrip/MarketStrip.model';
import { watchlistView } from '../widgets/Watchlist/Watchlist.model';
import { priceChartView } from '../widgets/PriceChart/PriceChart.model';
import { marketCompareView } from '../widgets/MarketCompare/MarketCompare.model';
import { positionsBalancesView } from '../widgets/PositionsBalances/PositionsBalances.model';
import { orderBookView } from '../widgets/OrderBook/OrderBook.model';
import { recentTradesView } from '../widgets/RecentTrades/RecentTrades.model';
import { book, compare, sampleCandles, strip, trades, watchlist } from '../fixtures/sample';

export function deskView({ editing = false }: { editing?: boolean }) {
  const gap = 8;
  const sideW = 300;
  const rightW = 320;
  const centreW = 1920 - gap * 4 - sideW - rightW;
  const mainH = 1080 - 48 - gap - 52 - gap * 2;
  const chartH = 640;
  const lowerH = mainH - chartH - gap;
  const lowerW = (centreW - gap) / 2;
  const bookH = 560;
  return h(
    'div',
    { class: 'ob-desk', 'data-editing': editing ? 'true' : undefined },
    appBarView({ layouts: ['Desk', 'Compare', 'Majors 4-up'], layout: 'Desk', editing }),
    h('div', { class: 'ob-desk__body' },
      marketStripView({ markets: strip }),
      h('div', { class: 'ob-desk__main' },
        watchlistView({ rows: watchlist, selected: 'BTC-USD', width: sideW, height: mainH }),
        h('div', { class: 'ob-desk__column' },
          priceChartView({ symbol: 'BTC-USD', candles: sampleCandles(), width: centreW, height: chartH }),
          h('div', { class: 'ob-desk__row' },
            marketCompareView({ series: compare, width: lowerW, height: lowerH }),
            positionsBalancesView({ width: lowerW, height: lowerH }),
          ),
        ),
        h('div', { class: 'ob-desk__column' },
          orderBookView({ ...book, width: rightW, height: bookH }),
          recentTradesView({ symbol: 'BTC-USD', base: 'BTC', quote: 'USD', trades, width: rightW, height: mainH - bookH - gap }),
        ),
      ),
    ),
  );
}
