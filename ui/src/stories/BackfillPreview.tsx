import { useState, type FormEvent } from 'react';
import { Desk } from '../components';
import { backfillMarkets } from '../fixtures/backfill';
import { venueNames } from '../parts/VenueTag/VenueTag.model';
import { backfillMarketKey, prioritizeBackfill } from '../widgets/BackfillProgress/BackfillProgress.model';
import '../widgets/BackfillProgress/BackfillProgress.css';

export function BackfillPreview() {
  const [markets, setMarkets] = useState(backfillMarkets);
  const [announcement, setAnnouncement] = useState('');

  function prioritize(event: FormEvent<HTMLDivElement>) {
    event.preventDefault();
    const submitter = (event.nativeEvent as SubmitEvent).submitter;
    if (submitter instanceof HTMLButtonElement && submitter.name === 'market') {
      const market = markets.find((row) => backfillMarketKey(row) === submitter.value);
      if (!market) return;
      setMarkets((rows) => prioritizeBackfill(rows, 'market', submitter.value));
      setAnnouncement(`${market.pair} is next on ${venueNames[market.venue]}.`);
      return;
    }

    if (!(event.target instanceof HTMLFormElement)) return;
    const pair = new FormData(event.target).get('pair');
    if (typeof pair !== 'string' || !pair) return;
    setMarkets((rows) => prioritizeBackfill(rows, 'pair', pair));
    setAnnouncement(`${pair} is next on each venue where it was queued.`);
  }

  return (
    <div className="ob-backfill-preview" onSubmit={prioritize}>
      <Desk backfill={{ markets, hours: 72, open: true, announcement }} />
    </div>
  );
}
