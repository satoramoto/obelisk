// Read-only GraphQL queries shared by all Obelisk Worlds.

export const MINI_HOME_QUERY = /* GraphQL */ `
  query MiniHome {
    readAt
    dashboard {
      money { revenueH rentedH homeH spendH vastBilledH saladRentH profitH costPerDollar }
      prices { coin spotUsd targetUsd basis againstTarget }
      instances { provider state count spendH }
      history(hours: 24) { at running matched revenueH rentH netH }
    }
    vastEvents(limit: 40) { id kind instanceId gpuSummary detail occurredAt refusal }
  }
`;

export const MINI_GLANCE_QUERY = /* GraphQL */ `
  query MiniGlance {
    readAt
    dashboard {
      account { creditUsd billedH hoursLeft at }
    }
    vastGlance { id card stage core ths speed ageS netH }
  }
`;

const GQL_TOKENS = /#[^\r\n]*|"""[\s\S]*?"""|"(?:\\.|[^"\\])*"|[_A-Za-z][_0-9A-Za-z]*/g;

export function assertReadOnlyQuery(query) {
  for (const token of String(query).match(GQL_TOKENS) ?? []) {
    if (token === 'mutation' || token === 'subscription') {
      throw new Error('Worlds proxy only allows read-only GraphQL queries.');
    }
  }
}
