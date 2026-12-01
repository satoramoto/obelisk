// A venue's short code (Figma: Venue Tag). v1 venues: CB Coinbase, KR Kraken, CDC Crypto.com.
import { h } from '../../view';

export type Venue = 'CB' | 'KR' | 'CDC';
export const venues: Venue[] = ['CB', 'KR', 'CDC'];
export const venueNames: Record<Venue, string> = { CB: 'Coinbase', KR: 'Kraken', CDC: 'Crypto.com' };

export function venueTagView({ venue }: { venue: Venue }) {
  return h('abbr', { class: 'ob-venue-tag ob-num', title: venueNames[venue] }, venue);
}
