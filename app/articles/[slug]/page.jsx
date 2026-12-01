import { notFound } from 'next/navigation';
import { getArticle, getArticles, fmtDate } from '@/lib/articles';

export const dynamicParams = false;

export function generateStaticParams() {
  return getArticles().map((a) => ({ slug: a.slug }));
}

export async function generateMetadata({ params }) {
  const a = await getArticle(params.slug);
  return { title: a?.title };
}

export default async function Article({ params }) {
  const a = await getArticle(params.slug);
  if (!a) notFound();
  return (
    <article>
      <h1>{a.title}</h1>
      <p className="muted">{fmtDate(a.date)}</p>
      <div className="prose" dangerouslySetInnerHTML={{ __html: a.body }} />
    </article>
  );
}
