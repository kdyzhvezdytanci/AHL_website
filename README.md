# League site (Next.js · Vercel)

## Run
```
npm install
npm run dev
```
Deploy: push to GitHub → import the repo in Vercel (no settings needed).

## Where things live
| What | Where |
|---|---|
| Articles | `content/articles/*.md` (front matter: `title`, `date`, `summary`) |
| Images | `public/` → `![alt](/file.png)` |
| Leagues & teams (drives the Teams menu) | `data/teams.json` |
| Standings & team stats | `data/standings/<league-id>.json` |

## Updating standings from R
```r
jsonlite::write_json(
  list(updated = as.character(Sys.Date()),
       rows = df),            # columns: team, gp, w, l, otl, pts, gf, ga
  "data/standings/ahl.json", auto_unbox = TRUE, pretty = TRUE)
```
`team` must match a team `id` in `data/teams.json`. Commit and push; Vercel rebuilds.
