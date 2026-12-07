-- One row per game. The header stuff, no stats.
--
-- Watch out: gameDetails.teamA and teamB are NOT the team records. They're RSC
-- pointers — literal strings like '$1c:props:gameDetails:c:0:Stats'. The real
-- records are at gameDetails.c[0] (home) and c[1] (away). Read `c`, always.

with source as (

    select
        game_id,
        source_url,
        fetched_at,
        payload
    from {{ latest_games() }}

),

unpacked as (

    select
        game_id,
        source_url,
        fetched_at,
        payload -> 'game'                          as game,
        payload -> 'gameDetails'                   as details,
        -- c[0] is home unless FIBA swapped them; see teams_swapped().
        payload -> 'gameDetails' -> 'c'
            -> (case when {{ teams_swapped('payload') }} then 1 else 0 end) as home,
        payload -> 'gameDetails' -> 'c'
            -> (case when {{ teams_swapped('payload') }} then 0 else 1 end) as away
    from source

)

select
    game_id,

    -- Absent values come through as the string '$undefined', not null.
    nullif(game ->> 'gameDateTime', '$undefined')::timestamptz   as tipoff_at,
    (nullif(game ->> 'gameDateTime', '$undefined'))::date        as game_date,

    game -> 'teamA' ->> 'officialName'                           as home_team,
    game -> 'teamA' ->> 'code'                                   as home_code,
    home ->> 'Id'                                                as home_team_id,
    (home ->> 'Score')::int                                      as home_score,

    game -> 'teamB' ->> 'officialName'                           as away_team,
    game -> 'teamB' ->> 'code'                                   as away_code,
    away ->> 'Id'                                                as away_team_id,
    (away ->> 'Score')::int                                      as away_score,

    -- FIBA names most competitions without the year ("FIBA Women's
    -- AmeriCup"), and every model keys on this name, so the 2021, 2023 and
    -- 2025 AmeriCups would merge into one tournament. Add the season's year
    -- unless the name already carries one ("... 2026 Qualifying Tournament",
    -- "Tokyo 2020 ...").
    case
        when nullif(game -> 'competition' ->> 'officialName', '$undefined') ~ '\d{4}'
        then game -> 'competition' ->> 'officialName'
        else nullif(game -> 'competition' ->> 'officialName', '$undefined') || ' '
             || coalesce(nullif(game -> 'competition' ->> 'season', '$undefined'),
                         left(game -> 'competition' ->> 'start', 4))
    end                                                            as competition,
    nullif(game -> 'competition' ->> 'fibaZone', '$undefined')     as fiba_zone,
    nullif(game -> 'round' ->> 'roundName', '$undefined')          as round_name,
    nullif(game ->> 'hostCity', '$undefined')                      as city,
    nullif(game ->> 'hostCountry', '$undefined')                   as country,

    -- Group phase puts a letter here. Knockout games reuse the field for a
    -- bracket slot number, so only keep it if it's actually a letter.
    case
        when nullif(game ->> 'groupPairingCode', '$undefined') ~ '^[A-Za-z]+$'
        then upper(game ->> 'groupPairingCode')
    end                                                          as group_code,

    jsonb_array_length(details -> 'quartersScores')              as periods_played,
    source_url,
    fetched_at

from unpacked
