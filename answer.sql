-- SQLite. Run: sqlite3 -header -column shiptivity.db < answer.sql
-- Dates are UTC. The README gives June 2 as launch day, with no release hour.

CREATE TEMP VIEW daily_active_users AS
WITH RECURSIVE days(day) AS (
  SELECT date(MIN(login_timestamp), 'unixepoch') FROM login_history
  UNION ALL
  SELECT date(day, '+1 day') FROM days
  WHERE day < (SELECT date(MAX(login_timestamp), 'unixepoch') FROM login_history)
),
daily_logins AS (
  SELECT date(login_timestamp, 'unixepoch') AS day,
         COUNT(DISTINCT user_id) AS active_users
  FROM login_history
  GROUP BY day
)
SELECT days.day, COALESCE(daily_logins.active_users, 0) AS active_users
FROM days LEFT JOIN daily_logins USING (day)
WHERE days.day IS NOT NULL;

-- 1a. Daily active users and the release boundary.
SELECT day, active_users,
       CASE WHEN day < '2018-06-02' THEN 'Before' ELSE 'After' END AS period
FROM daily_active_users
ORDER BY day;

-- 1b. Compare equal seven-day windows. Include launch day in the second week.
SELECT CASE WHEN day < '2018-06-02' THEN 'Before' ELSE 'After' END AS period,
       MIN(day) AS first_day, MAX(day) AS last_day, COUNT(*) AS days,
       ROUND(AVG(active_users), 2) AS average_daily_active_users
FROM daily_active_users
WHERE day BETWEEN date('2018-06-02', '-7 days') AND date('2018-06-02', '+6 days')
GROUP BY period
ORDER BY first_day;

-- 2a. Daily lane moves per card. Initial status assignment and same-status
-- updates do not count. Include zero counts for every card and observed day.
CREATE TEMP VIEW daily_card_moves AS
WITH moves AS (
  SELECT date(timestamp, 'unixepoch') AS day, cardID AS card_id,
         COUNT(*) AS status_changes
  FROM card_change_history
  WHERE oldStatus IS NOT NULL AND newStatus IS NOT NULL AND oldStatus <> newStatus
  GROUP BY day, cardID
)
SELECT days.day, card.id AS card_id, card.name AS card_name,
       COALESCE(moves.status_changes, 0) AS status_changes
FROM daily_active_users AS days
CROSS JOIN card
LEFT JOIN moves ON moves.day = days.day AND moves.card_id = card.id
WHERE days.day >= '2018-06-02';

SELECT day, card_id, card_name, status_changes
FROM daily_card_moves
ORDER BY day, card_id;

-- 2b. Total moves per card across the observed post-launch period.
SELECT card_id, card_name, SUM(status_changes) AS status_changes
FROM daily_card_moves
GROUP BY card_id, card_name
ORDER BY status_changes DESC, card_id;
