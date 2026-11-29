with partial_specs as (
    select
        piece_id,
        instrument_name,
        (partials -> 'ratios') as _ratios_spec,
        (partials -> 'amplitudes') as _amplitudes_spec
    from {{ ref('piece_instruments') }}
),

/*
    Each list is either written out or a rule that writes it. A rule's
    settings are read with try_cast, so a wrong one is null and fails the
    test on every partial having a ratio and an amplitude.
*/
partial_lists as (
    select
        piece_id,
        instrument_name,
        case
            when json_type(_ratios_spec) = 'ARRAY' then from_json(_ratios_spec, '["double"]')
        end as _written_ratios,
        case
            when json_type(_amplitudes_spec) = 'ARRAY' then from_json(_amplitudes_spec, '["double"]')
        end as _written_amplitudes,
        (_ratios_spec ->> 'harmonics') as _harmonics,
        try_cast(_ratios_spec ->> 'count' as integer) as _ratio_count,
        try_cast(_amplitudes_spec ->> 'rolloff' as double) as _rolloff
    from partial_specs
),

/*
    The two lists pair up by position. Unlike a voice's beats, a short list
    doesn't repeat: the positions it lacks are null, which the test reports.
    A ratios rule writes count: ratios, or as many as a written amplitudes
    list has.
*/
partial_counts as (
    select
        *,
        coalesce(_ratio_count, len(_written_amplitudes)) as _rule_ratio_count,
        greatest(len(_written_ratios), len(_written_amplitudes), _ratio_count) as _partial_count
    from partial_lists
),

-- at least one row, so an instrument whose rules can't set a length fails the test rather than going silent
partial_indexes as (
    select
        *,
        unnest(range(1, coalesce(_partial_count, 1) + 1)) as partial_index
    from partial_counts
),

partial_ratios as (
    select
        *,
        case
            when _written_ratios is not null then _written_ratios[partial_index]
            when _rule_ratio_count is null or partial_index > _rule_ratio_count then null
            -- whole-number multiples of the note: every one, or the odd ones only
            when _harmonics = 'all' then partial_index
            when _harmonics = 'odd' then ((2 * partial_index) - 1)
        end as frequency_ratio
    from partial_indexes
)

select
    piece_id,
    instrument_name,
    partial_index,
    frequency_ratio,
    case
        when _written_amplitudes is not null then _written_amplitudes[partial_index]
        -- 1 / ratio^rolloff: 1 for a sawtooth's or square's spectrum, 2 for a triangle's
        else (1 / pow(frequency_ratio, _rolloff))
    end as partial_amplitude
from partial_ratios
