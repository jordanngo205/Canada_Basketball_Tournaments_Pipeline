{#
  Whether gameDetails.c lists the away team first.

  c[0] is the home team (game.teamA) almost everywhere. FIBA's archive for
  Tokyo 2020 swaps them in 6 of 26 games, so the box score Korea scored 61
  with sat under Serbia's name. Each c entry's Id is 'T_' plus the team's
  organisationId, which says which team it really is.
#}
{% macro teams_swapped(payload) -%}
    coalesce(
        ({{ payload }} -> 'gameDetails' -> 'c' -> 0 ->> 'Id')
            = 'T_' || ({{ payload }} -> 'game' -> 'teamB' ->> 'organisationId'),
        false)
{%- endmacro %}
