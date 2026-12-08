import Link from 'next/link';
import { getArticles, fmtDate } from '@/lib/articles';

const leagueTiles = [
  {
    name: 'General hockey',
    label: 'ACROSS THE LEAGUES',
    href: '/articles',
    color: 'general',
  },
  {
    name: 'NHL',
    label: 'LEAGUE OVERVIEW',
    href: '/standings/nhl',
    color: 'nhl',
  },
  {
    name: 'AHL',
    label: 'LEAGUE OVERVIEW',
    href: '/standings/ahl',
    color: 'ahl',
  },
  {
    name: 'ECHL',
    label: 'LEAGUE OVERVIEW',
    href: '/standings/echl',
    color: 'echl',
  },
];

export default function Home() {
  const articles = getArticles().slice(0, 6);

  return (
    <div className="trapezoid-home">

      <section className="home-intro">
        <div className="home-eyebrow">
          HOCKEY DATA · RECENT FORM · STORIES
        </div>

        <h1>
          See the game beyond
          <br />
          the final score.
        </h1>

        <p>
          Standings, team performance and player statistics
          across the NHL, AHL and ECHL, with a closer look
          at the last five games.
        </p>
      </section>

      <section
        className="home-leagues"
        aria-label="Explore hockey leagues"
      >
        {leagueTiles.map((league) => (
          <Link
            key={league.name}
            href={league.href}
            className={`home-league-tile ${league.color}`}
          >
            <span className="tile-label">
              {league.label}
            </span>

            <strong>{league.name}</strong>

            <span className="tile-footer">
              Explore <span aria-hidden="true">↗</span>
            </span>
          </Link>
        ))}
      </section>

      <section className="home-articles">

        <div className="home-section-heading">
          <div className="home-eyebrow">EDITORIAL</div>
          <h2>Latest articles</h2>
        </div>

        <div className="home-article-grid">
          {articles.map((article) => (
            <Link
              key={article.slug}
              href={`/articles/${article.slug}`}
              className="home-article-card"
            >
              <div className="home-article-image">
                {article.image ? (
                  <img
                    src={article.image}
                    alt=""
                    loading="lazy"
                  />
                ) : (
                  <div className="home-image-placeholder">
                    TRAPEZOID.BLOG
                  </div>
                )}
              </div>

              <div className="home-article-content">

                <span className="home-article-category">
                  HOCKEY ANALYSIS
                </span>

                <h3>{article.title}</h3>

                {article.summary && (
                  <p>{article.summary}</p>
                )}

                <span className="home-article-date">
                  {fmtDate(article.date)}
                </span>

              </div>
            </Link>
          ))}
        </div>

        {articles.length === 0 && (
          <p>No articles available yet.</p>
        )}

        <div className="home-all-articles">
          <Link href="/articles">
            View all articles →
          </Link>
        </div>

      </section>

    </div>
  );
}
