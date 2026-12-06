import type { BackfillMarket } from '../widgets/BackfillProgress/BackfillProgress.model';

export const backfillMarkets: BackfillMarket[] = [
  { venue: 'CB', pair: 'ETH-USD', state: 'reading', trades: 43820 },
  { venue: 'KR', pair: 'BTC-USD', state: 'reading', trades: 16800 },
  { venue: 'CB', pair: 'BTC-USD', state: 'queued' },
  { venue: 'CB', pair: 'SOL-USD', state: 'queued' },
  { venue: 'KR', pair: 'ETH-USD', state: 'queued' },
  { venue: 'KR', pair: 'SOL-USD', state: 'queued' },
  { venue: 'CDC', pair: 'BTC-USD', state: 'stopped', trades: 25050, minutes: 730, error: 'Rate limit after 4 attempts' },
  { venue: 'GT', pair: 'BTC-USDT', state: 'complete', trades: 103434, minutes: 4180 },
  { venue: 'CDC', pair: 'ETH-USD', state: 'complete', trades: 44396, minutes: 4087 },
];
