-- Done on 2026-08-05, 2026-08-14 and 2026-08-18

-- Brazilian Jiu-Jitsu competition database that stores athletes, tournaments, divisions, matches, match results and final placements.

PRAGMA foreign_keys = ON;

-- ATHLETES
-- Stores the athletes participating in competitions.
-- An athlete's current belt is represented by "belt".
-- The belt under which an athlete competed in a historical tournament is represented by the corresponding division.
-- This allows the same athlete to appear as a White Belt in an earlier tournament and as a Blue Belt in a later one.

CREATE TABLE "athletes" (
    "id" INTEGER PRIMARY KEY AUTOINCREMENT,
    "first_name" TEXT NOT NULL,
    "last_name" TEXT NOT NULL,
    "country" TEXT,
    "academy" TEXT,

    -- Only the five standard BJJ belt levels are used in this project.
    "belt" TEXT NOT NULL
        CHECK ("belt" IN ('White', 'Blue', 'Purple', 'Brown', 'Black')),
    "gender" TEXT NOT NULL
        CHECK ("gender" IN ('Male', 'Female'))
);


-- TOURNAMENTS
-- Stores general information about tournaments.
-- A tournament can contain many divisions.
-- The actual division offered at a particular tournament is represented by "tournament_divisions".

CREATE TABLE "tournaments" (
    "id" INTEGER PRIMARY KEY AUTOINCREMENT,
    "name" TEXT NOT NULL,
    "organization" TEXT NOT NULL,

    -- Stored as TEXT because SQLite does not have a dedicated DATE data type. ISO format (YYYY-MM-DD) is used.
    "date" TEXT NOT NULL,
    "city" TEXT NOT NULL,
    "country" TEXT NOT NULL
);


-- DIVISIONS
-- ============================================================
-- Defines the characteristics of a competition division.
-- A division consists of: gender, belt, age group, weight class
-- Absolute divisions are an exception: They combine all weight classes and belts of the same gender.
-- Example (normal division): Male / Brown / Adult / -88kg
-- Example (absolute division): Male / NULL  / Adult / NULL

CREATE TABLE "divisions" (
    "id" INTEGER PRIMARY KEY AUTOINCREMENT,
    "gender" TEXT NOT NULL
        CHECK ("gender" IN ('Male', 'Female')),
    "belt" TEXT
        CHECK ("belt" IN ('White', 'Blue', 'Purple', 'Brown', 'Black')),
    "age_group" TEXT NOT NULL
        CHECK ("age_group" IN ('Adult', 'Master 1', 'Master 2', 'Master 3', 'Master 4', 'Master 5')),

    -- Normal weight classes are stored as TEXT because the exact class labels may vary between organizations.
    -- For Absolute divisions, weight_class is NULL
    "weight_class" TEXT,

    -- 0 = normal weight class
    -- 1 = Absolute division
    "is_absolute" INTEGER NOT NULL DEFAULT 0
        CHECK ("is_absolute" IN (0, 1)),
        -- Enforces the two valid division configurations:
        -- Absolute: is_absolute = 1; belt = NULL; weight_class = NULL
        -- Normal weight class: is_absolute = 0; belt IS NOT NULL; weight_class IS NOT NULL
        CHECK (( "is_absolute" = 1 AND "weight_class" IS NULL AND "belt" IS NULL)
            OR ("is_absolute" = 0 AND "weight_class" IS NOT NULL AND "belt" IS NOT NULL)),

    -- Prevents duplicate division definitions.
    UNIQUE ("gender", "belt", "age_group", "weight_class", "is_absolute")
);

-- Prevents duplicate Absolute division definitions.
CREATE UNIQUE INDEX "index_divisions_absolute_unique"
ON "divisions"("gender", "age_group")
WHERE "is_absolute" = 1;


-- TOURNAMENT DIVISIONS
-- Connects tournaments with the divisions actually offered at that tournament.
-- The same division definition can therefore be reused at many different tournaments.

CREATE TABLE "tournament_divisions" (
    "tournament_id" INTEGER NOT NULL,
    "division_id" INTEGER NOT NULL,

    -- "style" distinguishes Gi and No-Gi competition.
    "style" TEXT NOT NULL
        CHECK ("style" IN ('Gi', 'No-Gi')),

    -- A division can occur only once within a tournament.
    PRIMARY KEY ("tournament_id", "division_id", "style"),

     -- If a tournament is deleted, its tournament-division assignments are deleted as well.
    FOREIGN KEY ("tournament_id") REFERENCES "tournaments"("id") ON DELETE CASCADE,

    -- If a division definition is deleted, assignments using that division are deleted as well.
    FOREIGN KEY ("division_id") REFERENCES "divisions"("id") ON DELETE CASCADE
);


-- MATCHES
-- Stores individual matches.
-- The actual competitors and their scores are stored separately in "match_competitors".

CREATE TABLE "matches" (
    -- "id" is the global unique identifier of the match.
    "id" INTEGER PRIMARY KEY AUTOINCREMENT,
    "tournament_id" INTEGER NOT NULL,

    -- "match_number" identifies the match within a tournament.
    "match_number" INTEGER NOT NULL
        CHECK ("match_number" > 0),

    -- References the division in which the match took place.
    -- The composite foreign key below also guarantees that this division was actually offered at this tournament.
    "division_id" INTEGER NOT NULL,

    -- "round" is intentionally stored as free text. Different tournament systems can use different structures, so the database does not restrict the possible round names.
    -- Examples: Round 1, Quarterfinal, Semifinal, Final, Pool Match
    "round" TEXT,

    "style" TEXT NOT NULL
        CHECK ("style" IN ('Gi', 'No-Gi')),

    -- Every completed match must have a winner.
    "winner_id" INTEGER NOT NULL,

    -- Describes how the match ended. Only populated when result_type = Submission.
    "result_type" TEXT NOT NULL
        CHECK ("result_type" IN ('Points', 'Submission', 'Disqualification', 'Walkover', 'Referee Decision')),

    -- Only populated when result_type = Submission.
    "submission_method" TEXT,

    -- Match duration in seconds. NULL is allowed for Walkovers because no match actually took place.
    "duration_seconds" INTEGER,

    -- Match numbers only need to be unique within a tournament.
    UNIQUE ("tournament_id", "match_number"),

    -- The match must belong to an actual division offered by the tournament.
    FOREIGN KEY ("tournament_id", "division_id", "style") REFERENCES "tournament_divisions"("tournament_id", "division_id", "style") ON DELETE CASCADE,

    -- The athlete who won the match.
    -- No ON DELETE CASCADE here: deleting an athlete must not silently destroy historical match records.
    FOREIGN KEY ("winner_id") REFERENCES "athletes"("id"),

    -- Submission method is required for submissions and must otherwise remain NULL.
    CHECK (("result_type" = 'Submission' AND "submission_method" IS NOT NULL)
        OR ("result_type" <> 'Submission' AND "submission_method" IS NULL)),

    -- Walkovers have no duration. All other match types require a positive duration.
    CHECK (("result_type" = 'Walkover' AND "duration_seconds" IS NULL)
        OR ("result_type" <> 'Walkover' AND "duration_seconds" IS NOT NULL AND "duration_seconds" > 0))
);


-- MATCH COMPETITORS
-- Associates athletes with individual matches.
-- A match normally has two competitors.
-- The table is separate from "matches" because each competitor has individual statistics such as points, advantages and penalties.

CREATE TABLE "match_competitors" (
    "match_id" INTEGER NOT NULL,
    "athlete_id" INTEGER NOT NULL,
    "points" INTEGER NOT NULL DEFAULT 0
        CHECK ("points" >= 0),
    "advantages" INTEGER NOT NULL DEFAULT 0
        CHECK ("advantages" >= 0),
    "penalties" INTEGER NOT NULL DEFAULT 0
        CHECK ("penalties" >= 0),

    -- An athlete can occur only once in a given match.
    PRIMARY KEY ("match_id", "athlete_id"),
    -- Match competitors have no meaning without their match, therefore deleting a match deletes its competitors.
    FOREIGN KEY ("match_id") REFERENCES "matches"("id") ON DELETE CASCADE,
    -- No ON DELETE CASCADE here: historical athlete data should not be silently deleted when an athlete record is removed.
    FOREIGN KEY ("athlete_id") REFERENCES "athletes"("id")
);


-- PLACEMENTS
-- Stores the final placing of an athlete in a tournament division.
-- Placements are deliberately not restricted to 1-3. This allows us to represent 4th, 5th, 6th place, etc.
-- Third place can occur twice because BJJ commonly awards two bronze medals.

CREATE TABLE "placements" (
    "tournament_id" INTEGER NOT NULL,
    "division_id" INTEGER NOT NULL,
    "style" TEXT NOT NULL
        CHECK ("style" IN ('Gi', 'No-Gi')),
    "athlete_id" INTEGER NOT NULL,
    "placement" INTEGER NOT NULL
        CHECK ("placement" > 0),

    -- An athlete can have only one placement in a division and style.
    PRIMARY KEY ("tournament_id", "division_id", "style", "athlete_id"),

    -- The tournament/division/style combination must actually exist.
    FOREIGN KEY ("tournament_id", "division_id", "style") REFERENCES "tournament_divisions"("tournament_id", "division_id", "style") ON DELETE CASCADE,

    -- No ON DELETE CASCADE: deleting an athlete must not silently remove historical tournament results.
    FOREIGN KEY ("athlete_id") REFERENCES "athletes"("id")
);


-- TRIGGER: MEDAL PLACEMENT LIMIT
-- ============================================================
-- BJJ divisions normally have: 1x Gold (1st place), 1 x Silver (2nd place), 2x Bronze (3rd place)
-- Placements 4, 5, 6, ... are unrestricted.
-- A normal UNIQUE constraint cannot implement this because two athletes are allowed to have placement = 3.
-- Therefore a trigger is used.
-- This trigger prevents inserting a third 3rd-place athlete and prevents inserting a second 1st- or 2nd-place athlete.

CREATE TRIGGER "trigger_placements_limit_medals"
BEFORE INSERT ON "placements"
FOR EACH ROW
WHEN NEW."placement" IN (1, 2, 3)
BEGIN
    -- We raise an exception in the trigger
    SELECT RAISE(ABORT, 'Invalid medal placement.')
    -- Where the following condition is met
    WHERE (SELECT COUNT(*) FROM "placements"
        WHERE "tournament_id" = NEW."tournament_id"
          AND "division_id" = NEW."division_id"
          AND "style" = NEW."style"
          AND "placement" = NEW."placement")
          >= CASE
            WHEN NEW."placement" = 3 THEN 2
            ELSE 1
    END;
END;

-- This trigger applies the same medal placement limits when an existing placement is updated.
CREATE TRIGGER "trigger_placements_limit_medals_update"
BEFORE UPDATE OF "placement", "tournament_id", "division_id", "style" ON "placements"
FOR EACH ROW
WHEN NEW."placement" IN (1, 2, 3)
BEGIN
    SELECT RAISE(ABORT, 'Invalid medal placement.')
    WHERE (
        SELECT COUNT(*)
        FROM "placements"
        WHERE "tournament_id" = NEW."tournament_id"
          AND "division_id" = NEW."division_id"
          AND "style" = NEW."style"
          AND "placement" = NEW."placement"
          -- The current placement is excluded from the count so that an athlete can be moved to another valid medal position.
          AND NOT ("tournament_id" = OLD."tournament_id"
              AND "division_id" = OLD."division_id"
              AND "style" = OLD."style"
              AND "athlete_id" = OLD."athlete_id"))
        >= CASE
        WHEN NEW."placement" = 3 THEN 2
        ELSE 1
    END;
END;


-- INDEXES
-- Indexes improve lookup performance for columns frequently used in JOIN, WHERE and GROUP BY operations.
-- The PRIMARY KEY and UNIQUE constraints already create indexes where appropriate, so these are additional indexes for common query paths.
-- UNIQUE ("tournament_id", "match_number") already creates a composite index beginning with "tournament_id".
-- SQLite can use that index when searching for a tournament_id alone, so a separate index on "tournament_id" would be redundant.

-- Find all matches won by a particular athlete.
CREATE INDEX "index_matches_winner"
ON "matches"("winner_id");

-- Find all matches belonging to a division.
CREATE INDEX "index_matches_division"
ON "matches"("division_id");

-- Find all matches in which a particular athlete competed.
CREATE INDEX "index_match_competitors_athlete"
ON "match_competitors"("athlete_id");

-- Find all tournaments in which a particular division was offered.
CREATE INDEX "index_tournament_divisions_division"
ON "tournament_divisions"("division_id");