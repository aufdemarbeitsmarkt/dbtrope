with partial_specs as (
    select
        piece_id,
        instrument_name,
        (partials -> 'ratios') as _ratios_spec,
        (partials -> 'amplitudes') as _amplitudes_spec
    from {{ ref('piece_instruments') }}
),

-- each list is written out, or a rule such as range(1, 16, 2) (macros/list_generators.sql)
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
        {{ list_generator('_ratios_spec') }} as _ratios_generator,
        {{ list_generator('_amplitudes_spec') }} as _amplitudes_generator
    from partial_specs
),

-- null for a rule such as rolloff(k) that has no length of its own and takes the other list's
partial_counts as (
    select
        *,
        coalesce(
            len(_written_ratios),
            {{ list_generator_length('_ratios_generator') }}
        ) as _ratio_count,
        coalesce(
            len(_written_amplitudes),
            {{ list_generator_length('_amplitudes_generator') }}
        ) as _amplitude_count
    from partial_lists
),

/*
    The two lists pair up by position. Unlike a voice's beats, a short list
    doesn't repeat: the positions it lacks are null, which the test reports,
    as are the values of an unknown or misused rule. Every instrument gets
    at least one row, so one whose rules give no partials fails the test
    rather than going silent.
*/
partial_indexes as (
    select
        *,
        unnest(
            range(1, greatest(_ratio_count, _amplitude_count, 1) + 1)
        ) as partial_index
    from partial_counts
),

partial_ratios as (
    select
        *,
        case
            when _written_ratios is not null then _written_ratios[partial_index]
            when _ratio_count is null or partial_index <= _ratio_count then
                {{ list_generator_value('_ratios_generator', 'partial_index', 'null') }}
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
        when _amplitude_count is null or partial_index <= _amplitude_count then
            {{ list_generator_value('_amplitudes_generator', 'partial_index', 'frequency_ratio') }}
    end as partial_amplitude
from partial_ratios
