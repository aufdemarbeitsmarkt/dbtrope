with partial_lists as (
    select
        piece_id,
        instrument_name,
        from_json(partials -> 'ratios', '["double"]') as frequency_ratios,
        from_json(partials -> 'amplitudes', '["double"]') as partial_amplitudes
    from {{ ref('piece_instruments') }}
),

/*
    The two lists pair up by position. Unlike a voice's beats, a short list
    doesn't repeat: the positions it lacks are null, which the length test
    reports.
*/
partial_indexes as (
    select
        piece_id,
        instrument_name,
        frequency_ratios,
        partial_amplitudes,
        unnest(range(1, greatest(len(frequency_ratios), len(partial_amplitudes)) + 1)) as partial_index
    from partial_lists
)

select
    piece_id,
    instrument_name,
    partial_index,
    frequency_ratios[partial_index] as frequency_ratio,
    partial_amplitudes[partial_index] as partial_amplitude
from partial_indexes
