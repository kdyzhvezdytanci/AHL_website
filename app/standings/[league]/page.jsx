import Link from 'next/link';
import { notFound } from 'next/navigation';
import { getLeague, getLeagues, getStandings } from '@/lib/data';

export const dynamicParams = false;

export function generateStaticParams() {
  return getLeagues().map((l) => ({ league: l.id }));
}

export function generateMetadata({ params }) {
  return { title: `${getLeague(params.league)?.name ?? ''} standings` };
}

export default function Standings({ params }) {
  const league = getLeague(params.league);
  if (!league) notFound();
  const { updated, rows } = getStandings(league.id);

  return (
    <>
      <h1>Standings &amp; Stats</h1>
      <p className="chips">
        {getLeagues().map((l) => (
          <Link key={l.id} href={`/standings/${l.id}`} className={l.id === league.id ? 'on' : ''}>
            {l.name}
          </Link>
        ))}
      </p>

      {rows.length === 0 ? (
        <p className="muted">No data for {league.name} yet.</p>
      ) : (
        <div className="table-wrap">
          <table>
            <thead>
              <tr>
                <th>#</th><th className="l">Team</th>
                <th>GP</th><th>W</th><th>L</th><th>OTL</th><th>PTS</th><th>GF</th><th>GA</th><th>DIFF</th>
              </tr>
            </thead>
            <tbody>
              {rows.map((r, i) => (
                <tr key={r.team}>
                  <td>{i + 1}</td>
                  <td className="l"><Link href={`/teams/${league.id}/${r.team}`}>{r.name}</Link></td>
                  <td>{r.gp}</td><td>{r.w}</td><td>{r.l}</td><td>{r.otl}</td>
                  <td><b>{r.pts}</b></td><td>{r.gf}</td><td>{r.ga}</td>
                  <td>{r.diff > 0 ? `+${r.diff}` : r.diff}</td>
                </tr>
              ))}
            </tbody>
          </table>
        </div>
      )}
      {updated && <p className="muted small">Updated {updated}</p>}
    </>
  );
}
