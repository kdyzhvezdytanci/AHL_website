# =====================================================================
#  AHL DAILY UPDATE  -  games, player lines (from pbp), penalties, last-5 + season
# =====================================================================
library(tidyverse)
library(fastRhockey)
library(DBI)
library(RSQLite)

# ============================ CONFIG ============================
data_dir  <- "data"         # local folder (not OneDrive) avoids file locks
season_id <- 2027                   # 2026-27 season

plain <- function(x) tibble::as_tibble(as.data.frame(x))   # drop fastRhockey_data class
get_schedule <- function(season) plain(ahl_schedule(season = season))

map_sched <- c(game_id = "game_id", date = "game_date", status = "game_status",
               home_team = "home_team", away_team = "away_team",
               home_score = "home_score", away_score = "away_score")

# ============================ HELPERS ============================
dir.create(data_dir, showWarnings = FALSE, recursive = TRUE)
con <- dbConnect(SQLite(), file.path(data_dir, "ahl.sqlite"))

db_write <- function(name, df, ...) dbWriteTable(con, name, as.data.frame(df), ...)

div    <- function(a, b, mult = 1) if_else(b > 0, a / b * mult, NA_real_)
to_num <- function(x) suppressWarnings(as.numeric(as.character(x)))
flag   <- function(x) as.character(x) %in% c("1", "TRUE", "true", "Yes", "yes")

most_common <- function(x) {
  x <- x[!is.na(x) & x != ""]
  if (length(x) == 0) NA_character_ else names(sort(table(x), decreasing = TRUE))[1]
}

stat_cols <- c("goals", "assists", "points", "shots", "plus_minus", "pim", "ppg",
               "shg", "gwg", "saves", "shots_against", "goals_against", "toi")

# ============================ 1. GAMES ============================
games <- get_schedule(season_id) %>%
  rename(any_of(map_sched)) %>%
  transmute(game_id    = as.integer(game_id),
            date       = as.Date(date),
            status     = as.character(status),
            home_team  = as.character(home_team),
            away_team  = as.character(away_team),
            home_score = as.integer(home_score),
            away_score = as.integer(away_score),
            final = !is.na(home_score) & str_detect(status, regex("final", ignore_case = TRUE)),
            ot    = str_detect(status, regex("OT|SO", ignore_case = TRUE)))

db_write("games", games, overwrite = TRUE)

# ============== 2. PLAYER LINES + PENALTIES FROM PBP (only new games) ==============
build_game <- function(id) {
  gl  <- plain(ahl_game_summary(game_id = id)$goals) %>% mutate(across(everything(), as.character))
  pbp <- plain(ahl_pbp(game_id = id)) %>% mutate(across(everything(), as.character))
  if (nrow(pbp) == 0) stop("no play-by-play")
  # some games lack columns (e.g. no 5-skater goal) -> create them empty
  ks <- c("one", "two", "three", "four", "five")
  need <- c(outer(paste0(rep(c("plus_player_", "minus_player_"), each = 5), ks),
                  c("_id", "_first", "_last", "_position"), paste0),
            "player_team_id", "player_position", "goalie_id", "goalie_first", "goalie_last",
            "penalty_length", "power_play", "event_type", "goal", "home_team_id", "away_team_id")
  for (col in setdiff(need, names(pbp))) pbp[[col]] <- NA_character_
  gl_ok <- nrow(gl) > 0 && "goal_scorer_player_id" %in% names(gl)
  
  teams   <- tibble(team_id = c(pbp$home_team_id[1], pbp$away_team_id[1]),
                    team    = c(pbp$home_team[1],    pbp$away_team[1]))
  opp_of  <- function(t) ifelse(t == teams$team_id[1], teams$team_id[2], teams$team_id[1])
  team_of <- function(t) teams$team[match(t, teams$team_id)]
  ks <- c("one", "two", "three", "four", "five")
  
  # ---- everyone who appears in the game ----
  onice <- function(side, k, opp) {
    pre <- paste0(side, "_player_", k)
    pbp %>% transmute(player_id = .data[[paste0(pre, "_id")]],
                      first     = .data[[paste0(pre, "_first")]],
                      last      = .data[[paste0(pre, "_last")]],
                      pos       = .data[[paste0(pre, "_position")]],
                      team_id   = if (opp) opp_of(team_id) else team_id)
  }
  
  app <- bind_rows(
    pbp %>% transmute(player_id, first = player_name_first, last = player_name_last,
                      pos = player_position, team_id = coalesce(player_team_id, team_id)),
    pbp %>% transmute(player_id = goalie_id, first = goalie_first, last = goalie_last,
                      pos = "G", team_id = opp_of(team_id)),
    map(ks, ~ onice("plus",  .x, FALSE)) %>% list_rbind(),
    map(ks, ~ onice("minus", .x, TRUE))  %>% list_rbind()
  )
  if (gl_ok) {
    app <- bind_rows(app,
                     gl %>% transmute(player_id = goal_scorer_player_id, first = goal_scorer_first_name,
                                      last = goal_scorer_last_name, pos = NA_character_, team_id = goal_scorer_team_id),
                     gl %>% transmute(player_id = assist1_player_player_id, first = assist1_player_first_name,
                                      last = assist1_player_last_name, pos = NA_character_, team_id = assist1_player_team_id),
                     gl %>% transmute(player_id = assist2_player_player_id, first = assist2_player_first_name,
                                      last = assist2_player_last_name, pos = NA_character_, team_id = assist2_player_team_id))
  }
  
  roster <- app %>%
    filter(!is.na(player_id), !player_id %in% c("", "0")) %>%
    group_by(player_id) %>%
    summarise(player_name = paste(first(na.omit(first)), first(na.omit(last))),
              position    = if (any(pos == "G", na.rm = TRUE)) "G" else coalesce(most_common(pos), "F"),
              team_id     = most_common(team_id),
              .groups = "drop")
  
  # ---- shots (skaters) and shots/goals against (goalies) ----
  sh <- pbp %>%
    mutate(ev = tolower(event), g = flag(goal)) %>%
    filter(str_detect(ev, "shot"), !str_detect(ev, "block|miss"))
  
  shots_for <- sh %>% filter(!is.na(player_id)) %>% count(player_id, name = "shots")
  goalie    <- sh %>% filter(!is.na(goalie_id), goalie_id != "") %>%
    group_by(player_id = goalie_id) %>%
    summarise(shots_against = n(), goals_against = sum(g), .groups = "drop")
  
  # ---- goals / assists / special goals ----
  if (gl_ok) {
    gs <- gl %>% group_by(player_id = goal_scorer_player_id) %>%
      summarise(goals = n(), ppg = sum(flag(power_play)), shg = sum(flag(short_handed)),
                gwg = sum(flag(game_winning)), .groups = "drop")
    ast <- tibble(player_id = c(gl$assist1_player_player_id, gl$assist2_player_player_id)) %>%
      filter(!is.na(player_id), player_id != "") %>% count(player_id, name = "assists")
  } else {
    gs  <- tibble(player_id = character())
    ast <- tibble(player_id = character())
  }
  
  # ---- plus / minus ----
  pmv <- c(map(ks, ~ tibble(player_id = pbp[[paste0("plus_player_",  .x, "_id")]], v =  1)),
           map(ks, ~ tibble(player_id = pbp[[paste0("minus_player_", .x, "_id")]], v = -1))) %>%
    list_rbind() %>%
    filter(!is.na(player_id), player_id != "") %>%
    group_by(player_id) %>% summarise(plus_minus = sum(v), .groups = "drop")
  
  # ---- penalties ----
  pen <- pbp %>%
    mutate(len = to_num(penalty_length)) %>%
    filter(!is.na(len), len > 0) %>%
    transmute(game_id     = as.integer(id),
              period      = period_of_game,
              time        = time_of_period,
              team        = team_of(coalesce(player_team_id, team_id)),
              player_id   = as.integer(player_id),
              player_name = paste(player_name_first, player_name_last),
              pim         = if_else(len > 20, len / 60, len),     # seconds -> minutes if needed
              infraction  = event_type,
              is_pp       = power_play)
  
  pim_p <- pen %>% filter(!is.na(player_id)) %>%
    group_by(player_id = as.character(player_id)) %>%
    summarise(pim = sum(pim), .groups = "drop")
  
  # ---- one row per player ----
  box <- roster %>%
    left_join(shots_for, by = "player_id") %>%
    left_join(goalie,    by = "player_id") %>%
    left_join(gs,        by = "player_id") %>%
    left_join(ast,       by = "player_id") %>%
    left_join(pmv,       by = "player_id") %>%
    left_join(pim_p,     by = "player_id")
  for (col in stat_cols) if (!col %in% names(box)) box[[col]] <- 0
  
  box <- box %>%
    mutate(across(all_of(stat_cols), ~ replace_na(as.numeric(.x), 0)),
           points    = goals + assists,
           saves     = shots_against - goals_against,
           game_id   = as.integer(id),
           player_id = as.integer(player_id),
           team      = team_of(team_id)) %>%
    select(game_id, player_id, player_name, team, position, all_of(stat_cols))
  
  list(box = box, pen = pen)
}

done <- if (dbExistsTable(con, "games_log")) dbGetQuery(con, "SELECT game_id FROM games_log")$game_id else integer()
new_ids <- setdiff(games$game_id[games$final], done)
message(length(new_ids), " new games to download")

fails <- 0
fetch_game <- function(id) {
  Sys.sleep(0.5)
  tryCatch({ out <- build_game(id); fails <<- 0; out },
           error = function(e) {
             message("failed: ", id, " -> ", conditionMessage(e))
             fails <<- fails + 1
             if (fails >= 3) stop("3 games failed in a row - stopping")
             NULL
           })
}

res <- map(new_ids, fetch_game, .progress = TRUE)
ok  <- !map_lgl(res, is.null)

if (any(ok)) {
  box_new <- map(res[ok], "box") %>% list_rbind()
  pen_new <- map(res[ok], "pen") %>% list_rbind()
  db_write("player_games", box_new, append = TRUE)
  if (nrow(pen_new) > 0) db_write("penalties", pen_new, append = TRUE)
  db_write("games_log", tibble(game_id = new_ids[ok]), append = TRUE)
}

penalties <- if (dbExistsTable(con, "penalties")) dbReadTable(con, "penalties") else
  tibble(game_id = integer(), period = character(), time = character(), team = character(),
         player_id = integer(), player_name = character(), pim = numeric(),
         infraction = character(), is_pp = character())
penalties <- penalties %>% mutate(minor = pim %in% c(2, 4))

player_games <- dbReadTable(con, "player_games") %>%
  mutate(is_goalie = position == "G",
         played    = if_else(is_goalie, shots_against > 0, TRUE))

# ================= 3. TEAM GAMES (one row per team per game) =================
team_games <- games %>%
  filter(final) %>%
  { bind_rows(
    transmute(., game_id, date, team = home_team, opp = away_team, home = TRUE,
              gf = home_score, ga = away_score, ot),
    transmute(., game_id, date, team = away_team, opp = home_team, home = FALSE,
              gf = away_score, ga = home_score, ot)) } %>%
  mutate(result = case_when(gf > ga ~ "W", ot ~ "OTL", TRUE ~ "L")) %>%
  arrange(team, date, game_id) %>%
  group_by(team) %>%
  mutate(team_game_no = row_number(),
         games_back   = n() - team_game_no + 1) %>%
  ungroup()

# ================= 4. ROSTER x TEAM'S LAST 5 GAMES =================
current <- player_games %>%
  left_join(select(games, game_id, date), by = "game_id") %>%
  group_by(player_id) %>%
  slice_max(date, n = 1, with_ties = FALSE) %>%
  ungroup() %>%
  select(player_id, player_name, position, team, is_goalie)

grid <- current %>%
  inner_join(filter(team_games, games_back <= 5) %>%
               select(team, game_id, date, games_back, opp, result),
             by = "team", relationship = "many-to-many") %>%
  left_join(player_games %>% select(player_id, game_id, played, all_of(stat_cols)),
            by = c("player_id", "game_id")) %>%
  mutate(played = coalesce(played, FALSE),
         across(all_of(stat_cols), ~ replace_na(.x, 0)))

db_write("last5_grid", grid, overwrite = TRUE)

# ================= 5. PLAYER SUMMARY (last 5 + season) =================
l5 <- grid %>%
  arrange(player_id, desc(games_back)) %>%
  group_by(player_id, player_name, position, team, is_goalie) %>%
  summarise(gp_l5      = sum(played),
            played_str = paste(if_else(played, "✔", "–"), collapse = ""),
            across(all_of(stat_cols), ~ sum(.x[played]), .names = "{.col}_l5"),
            .groups = "drop")

season <- player_games %>%
  filter(played) %>%
  group_by(player_id) %>%
  summarise(gp = n(), across(all_of(stat_cols), sum), .groups = "drop")

pen_l5 <- grid %>%
  filter(played) %>%
  distinct(player_id, game_id) %>%
  inner_join(penalties, by = c("player_id", "game_id")) %>%
  group_by(player_id) %>%
  summarise(pen_l5            = n(),
            pen_minutes_l5    = sum(pim, na.rm = TRUE),
            top_infraction_l5 = most_common(infraction),
            .groups = "drop")

last5_players <- l5 %>%
  left_join(season, by = "player_id") %>%
  left_join(pen_l5, by = "player_id") %>%
  mutate(across(c(gp, pen_l5, pen_minutes_l5), ~ replace_na(.x, 0)),
         ppg_rate_l5     = div(points_l5, gp_l5),
         shooting_pct_l5 = div(goals_l5, shots_l5, 100),
         sv_pct_l5       = div(saves_l5, shots_against_l5),
         gaa_l5          = div(goals_against_l5, gp_l5),
         ppg_rate        = div(points, gp),
         shooting_pct    = div(goals, shots, 100),
         sv_pct          = div(saves, shots_against),
         gaa             = div(goals_against, gp),
         ppg_rate_before = div(points - points_l5, gp - gp_l5),
         sv_pct_before   = div(saves - saves_l5, shots_against - shots_against_l5),
         status = case_when(
           gp_l5 == 0 ~ "out",
           is_goalie  & sv_pct_l5   - sv_pct_before   >  0.010 ~ "hot",
           is_goalie  & sv_pct_l5   - sv_pct_before   < -0.010 ~ "cold",
           !is_goalie & ppg_rate_l5 - ppg_rate_before >  0.2   ~ "hot",
           !is_goalie & ppg_rate_l5 - ppg_rate_before < -0.2   ~ "cold",
           TRUE ~ "neutral"))

# ================= 6. TEAM SUMMARY (last 5 + season) =================
team_shots <- player_games %>%
  group_by(game_id, team) %>%
  summarise(sf = sum(shots), ppg_for = sum(ppg), .groups = "drop")

team_pen <- penalties %>%
  group_by(game_id, team) %>%
  summarise(pen_taken    = n(),
            pim_taken    = sum(pim, na.rm = TRUE),
            minors_taken = sum(minor, na.rm = TRUE),
            .groups = "drop")

tg <- team_games %>%
  left_join(team_shots, by = c("game_id", "team")) %>%
  left_join(team_pen,   by = c("game_id", "team")) %>%
  left_join(select(team_pen,   game_id, opp = team, pp_opps = minors_taken), by = c("game_id", "opp")) %>%
  left_join(select(team_shots, game_id, opp = team, ppg_against = ppg_for),  by = c("game_id", "opp")) %>%
  mutate(across(c(sf, ppg_for, pen_taken, pim_taken, minors_taken, pp_opps, ppg_against),
                ~ replace_na(.x, 0)))

sum_team <- function(df) df %>%
  arrange(team, desc(games_back)) %>%
  group_by(team) %>%
  summarise(gp       = n(),
            form     = paste(tail(result, 5), collapse = " "),
            w = sum(result == "W"), l = sum(result == "L"), otl = sum(result == "OTL"),
            pts      = 2 * w + otl,
            gf_pg    = mean(gf),
            ga_pg    = mean(ga),
            sf_pg    = mean(sf),
            pp_goals = sum(ppg_for),
            pp_opps  = sum(pp_opps),
            pp_pct   = div(sum(ppg_for), sum(pp_opps), 100),
            pk_pct   = 100 - div(sum(ppg_against), sum(minors_taken), 100),
            pen_pg   = mean(pen_taken),
            pim_pg   = mean(pim_taken),
            .groups  = "drop")

last5_teams  <- tg %>% filter(games_back <= 5) %>% sum_team()
season_teams <- tg %>% sum_team() %>% arrange(desc(pts), desc(gf_pg - ga_pg))

# ============================ 7. SAVE ============================
db_write("team_games",    tg,            overwrite = TRUE)
db_write("last5_players", last5_players, overwrite = TRUE)
db_write("last5_teams",   last5_teams,   overwrite = TRUE)
db_write("season_teams",  season_teams,  overwrite = TRUE)

write_csv(last5_players, file.path(data_dir, "last5_players.csv"))
write_csv(last5_teams,   file.path(data_dir, "last5_teams.csv"))
write_csv(season_teams,  file.path(data_dir, "season_teams.csv"))

dbDisconnect(con)
message("Done: ", Sys.time())


