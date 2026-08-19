-- Done on 2026-08-18

-- Typical queries for retrieving BJJ competition data and analyzing results:

-- (1.) Find an athlete by name.
SELECT
    "id",
    "first_name",
    "last_name",
    "country",
    "academy",
    "belt",
    "gender"
FROM "athletes"
WHERE "first_name" = 'John' AND "last_name" = 'Smith';


-- (2.) Find all tournaments in which an athlete competed.

-- DISTINCT prevents the same tournament from appearing multiple times
-- when an athlete competed in multiple matches at that tournament.
SELECT DISTINCT
    "tournaments"."name",
    "tournaments"."organization",
    "tournaments"."date",
    "tournaments"."city",
    "tournaments"."country"
FROM "tournaments"

JOIN "matches" ON "matches"."tournament_id" = "tournaments"."id"
JOIN "match_competitors" ON "match_competitors"."match_id" = "matches"."id"

WHERE "match_competitors"."athlete_id" = 123
ORDER BY "tournaments"."date";


-- (3.) Show all matches of an athlete and whether the athlete won or lost.
SELECT
    "tournaments"."name",
    "tournaments"."date",
    "matches"."round",
    "matches"."style",
    "matches"."result_type",
    "matches"."submission_method",
    "matches"."duration_seconds",
    -- Compare the match winner with the athlete being queried.
    -- Since the query only returns matches involving this athlete,
    -- a matching winner_id indicates a win and otherwise indicates a loss.
    CASE
        WHEN "matches"."winner_id" = "match_competitors"."athlete_id" THEN 'Win'
        ELSE 'Loss'
    END AS "result"
FROM "matches"

JOIN "tournaments" ON "matches"."tournament_id" = "tournaments"."id"
JOIN "match_competitors" ON "matches"."id" = "match_competitors"."match_id"

WHERE "match_competitors"."athlete_id" = 123
ORDER BY "tournaments"."date", "matches"."match_number";


-- (4.) Show all competitors and their scores in a particular match.
SELECT
    "athletes"."first_name",
    "athletes"."last_name",
    "match_competitors"."points",
    "match_competitors"."advantages",
    "match_competitors"."penalties",
    CASE
        WHEN "matches"."winner_id" = "athletes"."id" THEN 'Winner'
        ELSE 'Loser'
    END AS "result"
FROM "match_competitors"

JOIN "athletes" ON "match_competitors"."athlete_id" = "athletes"."id"
JOIN "matches" ON "match_competitors"."match_id" = "matches"."id"

WHERE "matches"."id" = 536;


-- (5.) Show an athlete's medal record.
SELECT
    "athletes"."first_name",
    "athletes"."last_name",
    -- Count gold, silver, and bronze placements separately using conditional aggregation.
    -- A value of 1 is returned when the placement matches the medal type and 0 otherwise.
    SUM(CASE WHEN "placements"."placement" = 1 THEN 1 ELSE 0 END) AS "gold",
    SUM(CASE WHEN "placements"."placement" = 2 THEN 1 ELSE 0 END) AS "silver",
    SUM(CASE WHEN "placements"."placement" = 3 THEN 1 ELSE 0 END) AS "bronze"

FROM "athletes"

JOIN "placements" ON "placements"."athlete_id" = "athletes"."id"

WHERE "athletes"."id" = 1
GROUP BY "athletes"."id";


-- (6.) Find the athletes with the most gold medals.
SELECT
    "athletes"."first_name",
    "athletes"."last_name",
    COUNT(*) AS "gold_medals"
FROM "athletes"

JOIN "placements" ON "placements"."athlete_id" = "athletes"."id"

-- Count first-place finishes for each athlete then sort by the total.
WHERE "placements"."placement" = 1
GROUP BY "athletes"."id"
ORDER BY "gold_medals" DESC
-- LIMIT returns only the top 10 athletes.
LIMIT 10;


-- (7.) Calculate the average match duration for each result type.
SELECT
    "result_type",
    COUNT(*) AS "matches",
    ROUND(AVG("duration_seconds"), 1) AS "average_duration_seconds"
FROM "matches"
-- Walkovers have no duration in this database so they are excluded from the average duration calculation.
WHERE "duration_seconds" IS NOT NULL
GROUP BY "result_type"
ORDER BY "average_duration_seconds" DESC;


-- (8.) Find the most frequently used submission methods.
SELECT
    "submission_method",
    COUNT(*) AS "submissions"
FROM "matches"
WHERE "result_type" = 'Submission'
GROUP BY "submission_method"
ORDER BY "submissions" DESC;


-- (9.) Add a new athlete.
INSERT INTO "athletes" ("first_name", "last_name", "country", "academy", "belt", "gender")
VALUES ('Alex', 'Miller', 'Germany', 'Example Academy', 'Blue', 'Male');