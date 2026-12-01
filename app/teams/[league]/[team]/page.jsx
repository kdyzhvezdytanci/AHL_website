import Link from 'next/link';
import { notFound } from 'next/navigation';
import { getLeague, getLeagues, getStandings } from '@/lib/data';

export const dynamicParams = false;

export function generateStaticParams() {
  return getLeagues().flatMap((l) => l.teams.map((t) => ({ league: l.id, team: t.id })));
}

export function generateMetadata({ params }) {
  return { title: getLeague(params.league)?.teams.find((t) => t.id === params.team)?.name };
}

export default function Team({ params }) {
  const league = getLeague(params.league);
  const team = league?.teams.find((t) => t.id === params.team);
  if (!team) notFound();

  const { updated, rows } = getStandings(league.id);
  const pos = rows.findIndex((r) => r.team === team.id);
  const r = rows[pos];

  const stats = r
    ? [
        ['Rank', `${pos + 1} / ${rows.length}`],
        ['Points', r.pts],
        ['GP', r.gp],
        ['Record', `${r.w}-${r.l}-${r.otl}`],
        ['Goals for', r.gf],
        ['Goals against', r.ga],
        ['Goal diff', r.diff > 0 ? `+${r.diff}` : r.diff],
      ]
    : [];

  return (
    <>
      <p className="muted small">
        <Link href={`/standings/${league.id}`}>{league.name}</Link>
      </p>
      <h1>{team.name}</h1>

      {stats.length ? (
        <div className="cards">
          {stats.map(([k, v]) => (
            <div key={k} className="card">
              <span className="muted small">{k}</span>
              <strong>{v}</strong>
            </div>
          ))}
        </div>
      ) : (
        <p className="muted">No stats yet.</p>
      )}
      {updated && <p className="muted small">Updated {updated}</p>}
    </>
  );
}
