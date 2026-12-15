/// Ordered tab IDs for the public tournament detail screen.
///
/// The Results tab is always included (matching Web's public tournament layout).
List<String> publicTournamentTabIds({required bool hasSponsors}) => [
  'overview',
  'intro',
  'bracket',
  'teams',
  if (hasSponsors) 'sponsors',
  'results',
];
