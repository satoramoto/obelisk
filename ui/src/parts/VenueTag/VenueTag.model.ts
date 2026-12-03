// A venue's short code (Figma: Venue Tag). v1 venues: CB Coinbase, KR Kraken, CDC Crypto.com; GT Gate,
// watched read-only for where coins trade against USDT.
import { h } from '../../view';

export type Venue = 'CB' | 'KR' | 'CDC' | 'GT';
export const venues: Venue[] = ['CB', 'KR', 'CDC', 'GT'];
export const venueNames: Record<Venue, string> = { CB: 'Coinbase', KR: 'Kraken', CDC: 'Crypto.com', GT: 'Gate' };

export function venueTagView({ venue }: { venue: Venue }) {
  return h('abbr', { class: 'ob-venue-tag ob-num', title: venueNames[venue] }, venue);
}
