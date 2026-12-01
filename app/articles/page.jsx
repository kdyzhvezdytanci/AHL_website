import Link from 'next/link';
import { getArticles, fmtDate } from '@/lib/articles';

export const metadata = { title: 'Articles' };

export default function Articles() {
  const articles = getArticles();
  return (
    <>
      <h1>Articles</h1>
      <ul className="list">
        {articles.map((a) => (
          <li key={a.slug}>
            <Link href={`/articles/${a.slug}`}>{a.title}</Link>
            <span className="muted">{fmtDate(a.date)}</span>
            {a.summary && <p>{a.summary}</p>}
          </li>
        ))}
        {articles.length === 0 && <li className="muted">No articles yet.</li>}
      </ul>
    </>
  );
}
