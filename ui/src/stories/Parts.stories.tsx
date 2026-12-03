import type { Meta, StoryObj } from '@storybook/react-vite';
import { BookRow, ChangeBadge, PanelHeader, Sparkline, Tabs, TickerItem, TradeRow, VenueTag, WatchlistRow } from '../components';
import { linkGroups } from '../parts/PanelHeader/PanelHeader.model';
import { venues } from '../parts/VenueTag/VenueTag.model';
import { watchlist } from '../fixtures/sample';

const meta: Meta = { title: 'Parts' };
export default meta;

const column = { display: 'grid', gap: 12, width: 360 } as const;

/** Every widget's header, in each link group. None is a widget that follows no other. */
export const PanelHeaders: StoryObj = {
  render: () => (
    <div style={column}>
      {linkGroups.map((link) => <PanelHeader key={link} title="Order Book" symbol="BTC-USD" link={link} />)}
      <PanelHeader title="Watchlist" link="amber" />
      <PanelHeader title="Chart" symbol="BTC-USD" link="amber" expanded />
    </div>
  ),
};

/** More, open: the widget's market, its link group, and Expand. */
export const PanelMenu: StoryObj = {
  render: () => (
    <div style={{ ...column, paddingBottom: 280 }}>
      <PanelHeader title="Order Book" symbol="BTC-USD" link="amber" menu={{ markets: watchlist.map((row) => row.symbol), linkable: true }} />
    </div>
  ),
};

export const ChangeBadges: StoryObj = {
  render: () => (
    <div style={{ display: 'flex', gap: 12 }}>
      <ChangeBadge change={2.41} />
      <ChangeBadge change={-2.41} />
      <ChangeBadge change={0} />
    </div>
  ),
};

export const TabRow: StoryObj<typeof Tabs> = {
  name: 'Tabs',
  render: (args) => <Tabs {...args} />,
  args: { tabs: ['1m', '5m', '15m', '1H', '4H', '1D', '1W'], active: '1H', label: 'Interval' },
};

export const VenueTags: StoryObj = {
  render: () => <div style={{ display: 'flex', gap: 8 }}>{venues.map((venue) => <VenueTag key={venue} venue={venue} />)}</div>,
};

export const TickerItems: StoryObj = {
  render: () => (
    <div style={{ display: 'flex' }}>
      <TickerItem symbol="BTC-USD" last={97412.5} change={2.41} />
      <TickerItem symbol="BTC-USD" last={97412.5} change={-2.41} />
    </div>
  ),
};

export const Sparklines: StoryObj = {
  render: () => (
    <div style={{ display: 'flex', gap: 12 }}>
      {watchlist.slice(0, 4).map((row) => <Sparkline key={row.symbol} points={row.spark} />)}
    </div>
  ),
};

/** Default and selected, up and down (Figma: Watchlist Row). */
export const WatchlistRows: StoryObj = {
  render: () => {
    const [btc, , sol] = watchlist;
    return (
      <ul style={{ ...column, gap: 0, width: 300, padding: 0, margin: 0 }}>
        <WatchlistRow {...btc} />
        <WatchlistRow {...sol} />
        <WatchlistRow {...btc} selected />
        <WatchlistRow {...sol} selected />
      </ul>
    );
  },
};

export const BookRows: StoryObj = {
  render: () => (
    <div style={{ ...column, gap: 8, width: 320 }}>
      <BookRow side="ask" price={97412.5} size={0.4821} total={3.219} depth={0.4} />
      <BookRow side="bid" price={97412.5} size={0.4821} total={3.219} depth={0.4} />
    </div>
  ),
};

/** Buy and sell, and a large print filled in its side's colour. */
export const TradeRows: StoryObj = {
  render: () => (
    <div style={{ ...column, gap: 8, width: 320 }}>
      <TradeRow side="buy" price={97412.5} size={0.0215} venue="CB" time="15:30:42" />
      <TradeRow side="sell" price={97412.5} size={0.0215} venue="KR" time="15:30:42" />
      <TradeRow side="buy" price={97412.0} size={2.5022} venue="CDC" time="15:30:27" large />
    </div>
  ),
};
