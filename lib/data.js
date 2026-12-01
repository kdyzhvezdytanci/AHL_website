import fs from 'fs';
import path from 'path';

const root = process.cwd();
const readJson = (...p) => JSON.parse(fs.readFileSync(path.join(root, ...p), 'utf8'));

export function getLeagues() {
  return readJson('data', 'teams.json').leagues;
}

export function getLeague(id) {
  return getLeagues().find((l) => l.id === id);
}

// data/standings/<league>.json -> { updated, rows: [{ team, gp, w, l, otl, pts, gf, ga }] }
export function getStandings(leagueId) {
  const file = path.join(root, 'data', 'standings', `${leagueId}.json`);
  if (!fs.existsSync(file)) return { updated: null, rows: [] };
  const league = getLeague(leagueId);
  const { updated, rows } = readJson('data', 'standings', `${leagueId}.json`);
  const named = rows.map((r) => ({
    ...r,
    name: league?.teams.find((t) => t.id === r.team)?.name ?? r.team,
    diff: r.gf - r.ga,
  }));
  named.sort((a, b) => b.pts - a.pts || b.diff - a.diff);
  return { updated, rows: named };
}
