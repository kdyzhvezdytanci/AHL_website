import Link from 'next/link';
import { getArticles, fmtDate } from '@/lib/articles';
import { getLeagues } from '@/lib/data';

export default function Home() {
  const latest = getArticles().slice(0, 3);
  const leagues = getLeagues();
  return (
    <>
      <h1>Latest articles</h1>
      <ul className="list">
        {latest.map((a) => (
          <li key={a.slug}>
            <Link href={`/articles/${a.slug}`}>{a.title}</Link>
            <span className="muted">{fmtDate(a.date)}</span>
            {a.summary && <p>{a.summary}</p>}
          </li>
        ))}
        {latest.length === 0 && <li className="muted">No articles yet.</li>}
      </ul>

      <h2>Standings</h2>
      <p className="chips">
        {leagues.map((l) => (
          <Link key={l.id} href={`/standings/${l.id}`}>{l.name}</Link>
        ))}
      </p>
    </>
  );
}
