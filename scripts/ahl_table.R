suppressPackageStartupMessages({ library(tidyverse); library(gt) })

# ============================ SETTINGS ============================
data_dir     <- "data"
article_path <- "content/articles/ahl-last-5-games.md"   # <- your articles folder
n_playoff  <- 16
n_wildcard <- 4
z_cut      <- 0.5

pal <- c(W = "#16A34A", OTL = "#F59E0B", L = "#DC2626",
         playoff = "#16A34A", wildcard = "#F59E0B", out = "#D1D5DB")

mood_names <- c(free_fall = "Free fall", on_fire = "On fire", slump = "Slump",
                hot = "Hot", rolling = "Rolling", rising = "Rising",
                cooling = "Cooling", steady = "Steady")
mood_cols  <- c(free_fall = "#1E3A8A", on_fire = "#B91C1C", slump = "#2563EB",
                hot = "#EA580C", rolling = "#16A34A", rising = "#65A30D",
                cooling = "#0EA5E9", steady = "#6B7280")

# ============================ DATA ============================
l5  <- read_csv(file.path(data_dir, "last5_teams.csv"),   show_col_types = FALSE)
ssn <- read_csv(file.path(data_dir, "season_teams.csv"),  show_col_types = FALSE)
pl  <- read_csv(file.path(data_dir, "last5_players.csv"), show_col_types = FALSE)

rate <- function(x) {
  z <- (x - mean(x, na.rm = TRUE)) / sd(x, na.rm = TRUE)
  case_when(is.na(z) ~ "avg", z > z_cut ~ "good", z < -z_cut ~ "bad", TRUE ~ "avg")
}

goalies <- pl %>%
  filter(is_goalie) %>%
  group_by(team) %>%
  summarise(sv_l5 = sum(saves_l5) / sum(shots_against_l5),
            sa_l5 = sum(shots_against_l5), .groups = "drop")

playoff <- ssn %>%
  mutate(season_pct = pts / (2 * gp)) %>%
  arrange(desc(season_pct), desc(pts)) %>%
  mutate(po = case_when(row_number() <= n_playoff ~ "playoff",
                        row_number() <= n_playoff + n_wildcard ~ "wildcard",
                        TRUE ~ "out")) %>%
  select(team, season_pct, po)

tbl <- l5 %>%
  left_join(goalies, by = "team") %>%
  left_join(playoff, by = "team") %>%
  mutate(pct5  = pts / (2 * gp),
         trend = pct5 - season_pct,
         g = rate(sv_l5),
         d = rate(-(sa_l5 / gp)),
         o = rate(gf_pg),
         mood = case_when(
           pct5 == 0 | (pct5 <= 0.2 & trend < -0.3) ~ "free_fall",
           pct5 >= 0.8                              ~ "on_fire",
           pct5 <= 0.3                              ~ "slump",
           pct5 >= 0.6 & trend > 0.1                ~ "hot",
           pct5 >= 0.6                              ~ "rolling",
           trend > 0.15                             ~ "rising",
           trend < -0.15                            ~ "cooling",
           TRUE                                     ~ "steady")) %>%
  arrange(desc(pts), desc(gf_pg - ga_pg))

# ============================ GT TABLE ============================
dot <- function(col, size = 12) {
  sprintf("<span style='display:inline-block;width:%dpx;height:%dpx;border-radius:50%%;background:%s;margin:0 2px'></span>",
          size, size, col)
}
arrow <- function(lvl) {
  unname(c(good = "<span style='color:#16A34A'>&#9650;</span>",
           avg  = "<span style='color:#CBD5E1'>&#9679;</span>",
           bad  = "<span style='color:#DC2626'>&#9660;</span>")[lvl])
}

gt_tbl <- tbl %>%
  mutate(po_html   = dot(unname(pal[po]), 10),
         form_html = map_chr(str_split(form, " "), ~ paste(dot(unname(pal[.x])), collapse = "")),
         g_html = arrow(g), d_html = arrow(d), o_html = arrow(o),
         mood_html = sprintf("<span style='color:%s;font-weight:600'>%s</span>",
                             mood_cols[mood], mood_names[mood])) %>%
  select(po_html, team, pct5, form_html, g_html, d_html, o_html, mood_html)

t <- gt(gt_tbl) %>%
  fmt_passthrough(columns = c(po_html, form_html, g_html, d_html, o_html, mood_html), escape = FALSE) %>%
  fmt_percent(columns = pct5, decimals = 0) %>%
  cols_label(po_html = "", team = "TEAM", pct5 = "PTS%", form_html = "LAST 5",
             g_html = "G", d_html = "D", o_html = "O", mood_html = "FORM") %>%
  cols_align("center", columns = c(po_html, pct5, form_html, g_html, d_html, o_html)) %>%
  tab_header(title = "AHL · Last 5 games",
             subtitle = paste("Sorted by points in the last 5 games · updated",
                              format(Sys.Date(), "%d %b %Y"))) %>%
  tab_source_note(html(paste(
    dot(pal["playoff"], 8), "playoff &nbsp;", dot(pal["wildcard"], 8), "wildcard &nbsp;",
    dot(pal["out"], 8), "out &nbsp;·&nbsp; G goaltending · D defense · O offense ·",
    "&#9650; above / &#9660; below league average"))) %>%
  cols_width(po_html ~ px(24), team ~ px(190), pct5 ~ px(60), form_html ~ px(110),
             c(g_html, d_html, o_html) ~ px(32), mood_html ~ px(90)) %>%
  tab_style(style = cell_text(whitespace = "nowrap"),
            locations = cells_body(columns = c(form_html, team))) %>%
  tab_options(table.font.size = px(13), column_labels.font.weight = "bold",
              column_labels.border.top.color = "white", table.border.top.color = "white",
              heading.align = "left", data_row.padding = px(4))

# ---- HTML fragment safe for Markdown ----
frag <- as.character(as_raw_html(t, inline_css = TRUE))
frag <- gsub("\n\\s*\n", "\n", frag)     # no blank lines (they end an HTML block)
frag <- gsub("\n[ \t]+", "\n", frag)     # no indentation (4+ spaces = code block)
frag <- sub("^\\s+", "", frag)

# ============================ ARTICLE ============================
best  <- tbl %>% filter(pts == max(pts)) %>% pull(team)
worst <- tbl %>% filter(pts == min(pts)) %>% pull(team)
join  <- function(x) if (length(x) <= 2) paste(x, collapse = " and ") else
  paste0(paste(head(x, -1), collapse = ", "), " and ", tail(x, 1))

intro <- paste0(
  join(best), if (length(best) > 1) " lead" else " leads",
  " the league over the last five games with ", max(tbl$pts), " of 10 possible points, while ",
  join(worst), if (length(worst) > 1) " have" else " has",
  " collected just ", min(tbl$pts), ".")

md <- c(
  "---",
  'title: "AHL form table: who\'s hot over the last 5 games"',      # <- match your existing
  paste0('date: "', Sys.Date(), '"'),                               #    front matter fields
  'description: "AHL standings based on the last five games, with goaltending, defense and offense trends."',
  "---",
  "",
  "## Who's hot in the AHL",
  "",
  intro,
  "",
  frag,
  "",
  "*The table updates every day. Teams are sorted by points earned in their last five games.*",
  ""
)

dir.create(dirname(article_path), recursive = TRUE, showWarnings = FALSE)
writeLines(md, article_path, useBytes = TRUE)
message("Article written: ", article_path)
