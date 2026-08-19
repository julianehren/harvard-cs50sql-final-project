# Design Document
### Video Demo: <https://youtu.be/K1F5ByJSqsM>

## Scope

The purpose of this database is to store and analyze data from Brazilian Jiu-Jitsu (BJJ) competitions. It is designed to represent athletes, tournaments, competition divisions, individual matches, match results and final placements.

Included in the database's scope are:

* Athletes including their names, country, academy, current belt and gender
* Tournaments including their name, organization, date and location
* Competition divisions including gender, belt, age group, weight class and Absolute divisions
* Tournament divisions including whether a division was offered as Gi or No-Gi at a particular tournament
* Matches including their division, round, winner, result type, submission method and duration
* Match competitors including individual points, advantages and penalties
* Final placements including first place through additional recorded positions

Out of scope are elements such as athlete registration and payment information, coaches and referees, venues and spectators, detailed tournament scheduling and complete bracket trees. The database focuses on the competitive data needed to record and analyze BJJ tournaments rather than serving as a complete tournament-management system.

## Functional Requirements

This database will support:

* Storing and querying information about BJJ athletes and their current belt, gender, country and academy
* Storing tournaments and the divisions offered at each tournament including Gi and No-Gi variations
* Recording individual matches including competitors, scores, winner, result type, submission method and duration
* Recording final placements for athletes in tournament divisions
* Comparing an athlete's participation and results across multiple tournaments and divisions
* Representing historical competition data without changing the athlete's current belt when their belt changes over time

The database also enforces important competition rules and data-integrity requirements. For example, invalid division configurations, negative match statistics, inconsistent submission information and invalid medal counts are rejected.

## Representation

Entities are captured in SQLite tables with the following schema.

### Entities

The database includes the following entities:

#### Athletes

The `athletes` table includes:

* `id` which specifies the unique ID for an athlete as an `INTEGER`. This column is the `PRIMARY KEY` and is automatically generated using `AUTOINCREMENT`.
* `first_name` and `last_name` which store the athlete's name as `TEXT`.
* `country` which stores the athlete's country as `TEXT`. This column is optional because the country may not be known.
* `academy` which stores the athlete's academy as `TEXT`. This column is also optional.
* `belt` which stores the athlete's current BJJ belt as `TEXT`. A `CHECK` constraint restricts values to White, Blue, Purple, Brown or Black.
* `gender` which stores the athlete's gender as `TEXT`. A `CHECK` constraint restricts values to Male or Female.

The athlete's current belt is deliberately stored separately from historical competition data. The belt under which an athlete competed is represented by the division in which the athlete participated.

#### Tournaments

The `tournaments` table includes:

* `id` which specifies the unique tournament ID as an `INTEGER PRIMARY KEY`.
* `name` which stores the tournament name as `TEXT`.
* `organization` which stores the organizing organization as `TEXT`.
* `date` which stores the tournament date as `TEXT` in ISO `YYYY-MM-DD` format. SQLite does not provide a dedicated `DATE` data type.
* `city` and `country` which store the tournament location as `TEXT`.

All tournament attributes are required.

#### Divisions

The `divisions` table defines reusable competition division types.

It includes:

* `id` which specifies the unique division ID as an `INTEGER PRIMARY KEY`.
* `gender` which specifies the division's gender as `TEXT`.
* `belt` which specifies the belt level as `TEXT` for normal divisions and is `NULL` for Absolute divisions.
* `age_group` which specifies the age category as `TEXT`.
* `weight_class` which specifies the weight class as `TEXT` for normal divisions and is `NULL` for Absolute divisions.
* `is_absolute` which specifies whether the division is an Absolute division as an `INTEGER` where `0` represents a normal division and `1` represents an Absolute division.

`CHECK` constraints enforce valid belt, gender, age-group and Absolute-division combinations. A `UNIQUE` constraint prevents duplicate division definitions. A partial unique index additionally ensures that only one Absolute division can exist for a given gender and age group.

#### Tournament Divisions

The `tournament_divisions` table connects reusable division definitions to the tournaments in which they are actually offered.

It includes:

* `tournament_id` which references the `id` of a tournament.
* `division_id` which references the `id` of a division.
* `style` which specifies whether the competition is `Gi` or `No-Gi`.

The combination of `tournament_id`, `division_id` and `style` forms the `PRIMARY KEY`. This prevents the same division and style from being assigned to the same tournament more than once.

This table is necessary because a division definition can be reused at multiple tournaments.

#### Matches

The `matches` table stores individual matches.

It includes:

* `id` which specifies the global unique match ID as an `INTEGER PRIMARY KEY`.
* `tournament_id` which identifies the tournament.
* `match_number` which identifies the match within that tournament.
* `division_id` which identifies the division.
* `round` which stores the round name as `TEXT`.
* `style` which specifies `Gi` or `No-Gi`.
* `winner_id` which references the athlete who won the match.
* `result_type` which specifies how the match ended.
* `submission_method` which is populated only for submissions.
* `duration_seconds` which stores the match duration and is `NULL` for Walkovers.

A `UNIQUE` constraint ensures that match numbers are unique within a tournament.

The composite foreign key `(tournament_id, division_id, style)` references `tournament_divisions`. This ensures that a match can only be recorded for a division and style that were actually offered at that tournament.

Additional `CHECK` constraints ensure that submission methods and durations are consistent with the result type.

#### Match Competitors

The `match_competitors` table associates athletes with matches.

It includes:

* `match_id` which references the match.
* `athlete_id` which references the athlete.
* `points` which stores the competitor's points as a non-negative `INTEGER`.
* `advantages` which stores the competitor's advantages as a non-negative `INTEGER`.
* `penalties` which stores the competitor's penalties as a non-negative `INTEGER`.

The combination of `match_id` and `athlete_id` forms the `PRIMARY KEY` ensuring that an athlete can occur only once in a particular match.

#### Placements

The `placements` table stores final tournament results.

It includes:

* `tournament_id`, `division_id` and `style` which identify the tournament division in which the placement occurred.
* `athlete_id` which identifies the athlete.
* `placement` which stores the athlete's final position as a positive `INTEGER`.

The composite `PRIMARY KEY` ensures that an athlete can receive only one placement within the same tournament division and style.

Placements are not restricted to first, second and third place allowing additional positions such as fourth, fifth or sixth to be recorded.

Two triggers enforce the medal rules: first and second place may occur once while third place may occur twice to represent two bronze medals.

### Relationships

The below entity relationship diagram describes the relationships among the entities in the database.

![ER Diagram](ER_Diagram.png)

As detailed by the diagram:

* One tournament can have 0 to many tournament divisions. A tournament division belongs to one and only one tournament.
* One division can be offered at 0 to many tournaments while one tournament can offer 0 to many divisions. This many-to-many relationship is implemented through `tournament_divisions`.
* One tournament division can contain 0 to many matches while each match belongs to one and only one tournament division.
* One athlete can participate in 0 to many matches and one match can contain multiple athletes. This many-to-many relationship is implemented through `match_competitors`.
* One athlete can win 0 to many matches while each match has one and only one winner. This relationship is represented by `matches.winner_id`.
* One tournament division can have 0 to many placements while each placement belongs to one and only one tournament division.
* One athlete can have 0 to many placements across different tournaments and divisions while each placement belongs to one and only one athlete.

The composite foreign keys between `tournament_divisions`, `matches` and `placements` ensure that competition results cannot reference a division and style that were not actually offered at the corresponding tournament.

## Optimizations

Indexes were added based on common lookup and join operations.

An index on `matches.winner_id` improves queries that find all matches won by a particular athlete.

An index on `matches.division_id` improves queries that retrieve matches belonging to a particular division.

An index on `match_competitors.athlete_id` improves queries that find all matches in which a particular athlete participated.

An index on `tournament_divisions.division_id` improves queries that find all tournaments at which a particular division was offered.

The schema avoids redundant indexes where a `PRIMARY KEY` or `UNIQUE` constraint already creates an appropriate index. For example `UNIQUE (tournament_id, match_number)` already creates an index beginning with `tournament_id` so a separate index on `matches.tournament_id` is unnecessary for the intended query patterns.

## Limitations

The current schema focuses on competition results rather than complete tournament administration.

It does not explicitly represent tournament brackets as a tree. Matches and rounds can be stored but the database does not record which earlier match produced a competitor for a later match.

The schema also does not store registration details, entry fees, coaches, referees, venues or other administrative information.

The `round` attribute is intentionally stored as free text because different organizations may use different tournament structures and naming conventions such as numbered rounds, quarterfinals, semifinals, finals or pool matches.

Weight classes are also stored as text because organizations may use different naming conventions and class boundaries.

Finally, the database is implemented in SQLite. This makes it lightweight and well suited to the project but it does not provide some advanced database features available in larger database management systems.

Thank you for reading.