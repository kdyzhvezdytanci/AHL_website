import fs from 'fs';
import path from 'path';
import matter from 'gray-matter';
import { remark } from 'remark';
import gfm from 'remark-gfm';
import html from 'remark-html';

const dir = path.join(process.cwd(), 'content', 'articles');

export function getArticles() {
  if (!fs.existsSync(dir)) return [];
  return fs
    .readdirSync(dir)
    .filter((f) => f.endsWith('.md'))
    .map((f) => {
      const { data } = matter(fs.readFileSync(path.join(dir, f), 'utf8'));
      return {
        slug: f.replace(/\.md$/, ''),
        title: data.title ?? f,
        date: data.date ? new Date(data.date).toISOString() : null,
        summary: data.summary ?? '',
      };
    })
    .sort((a, b) => (b.date ?? '').localeCompare(a.date ?? ''));
}

export async function getArticle(slug) {
  const file = path.join(dir, `${slug}.md`);
  if (!fs.existsSync(file)) return null;
  const { data, content } = matter(fs.readFileSync(file, 'utf8'));
  // sanitize:false allows raw HTML (e.g. tables exported from R) inside the markdown
  const body = String(await remark().use(gfm).use(html, { sanitize: false }).process(content));
 return {
  slug: f.replace(/\.md$/, ''),
  title: data.title ?? f,
  date: data.date ? new Date(data.date).toISOString() : null,
  summary: data.summary ?? '',
  image: data.image ?? null,
};
}

export function fmtDate(iso) {
  return iso
    ? new Date(iso).toLocaleDateString('en-GB', { day: 'numeric', month: 'short', year: 'numeric' })
    : '';
}
