{#- the piece var can be a name or a path to a .yml file; either way the piece's id is the file name #}
{%- set piece = (var('piece') or 'all').split('/') | last | replace('.yaml', '') | replace('.yml', '') %}
{%- set shape_width = 60 %}
{%- set shape_floor_db = -48 %}

with dry_instrument_samples as (
    select
        piece_id,
        instrument_name,
        sample_index,
        left_amplitude,
        right_amplitude
    from {{ ref('instrument_samples') }}
    {%- if piece != 'all' %}
    where piece_id = '{{ piece }}'
    {%- endif %}
),

written_samples as (
    select
        piece_id,
        sample_index,
        left_amplitude,
        right_amplitude
    from {{ ref('mixed_samples') }}
    {%- if piece != 'all' %}
    where piece_id = '{{ piece }}'
    {%- endif %}
),

-- the mix holds every sample of the piece, silence included, so its length is the piece's
piece_lengths as (
    select
        piece_id,
        (max(sample_index) + 1) as sample_count
    from written_samples
    group by piece_id
),

-- each instrument's own sound before its effects, then the mix as written to the WAV file
signal_samples as (
    select
        piece_id,
        1 as signal_order,
        instrument_name as signal,
        sample_index,
        greatest(abs(left_amplitude), abs(right_amplitude)) as _peak_amplitude,
        ((left_amplitude * left_amplitude + right_amplitude * right_amplitude) / 2) as _mean_square
    from dry_instrument_samples

    union all

    select
        piece_id,
        2 as signal_order,
        'mix' as signal,
        sample_index,
        greatest(abs(left_amplitude), abs(right_amplitude)) as _peak_amplitude,
        ((left_amplitude * left_amplitude + right_amplitude * right_amplitude) / 2) as _mean_square
    from written_samples
),

/*
    RMS is taken over the whole piece for every signal, counting an
    instrument's silent stretches (which have no rows) as zero, so an
    instrument's level and the mix's are averaged over the same time.
*/
signal_levels as (
    select
        signal_samples.piece_id,
        signal_samples.signal_order,
        signal_samples.signal,
        max(signal_samples._peak_amplitude) as peak_amplitude,
        sqrt(sum(signal_samples._mean_square) / any_value(piece_lengths.sample_count)) as rms_amplitude
    from signal_samples
    join piece_lengths
        on piece_lengths.piece_id = signal_samples.piece_id
    group by
        signal_samples.piece_id,
        signal_samples.signal_order,
        signal_samples.signal
),

-- the loudest sample in each of {{ shape_width }} equal slices of the piece, so every signal's shape shares one time axis
slice_peaks as (
    select
        signal_samples.piece_id,
        signal_samples.signal_order,
        signal_samples.signal,
        (signal_samples.sample_index * {{ shape_width }} // piece_lengths.sample_count) as slice_index,
        max(signal_samples._peak_amplitude) as peak_amplitude
    from signal_samples
    join piece_lengths
        on piece_lengths.piece_id = signal_samples.piece_id
    group by
        signal_samples.piece_id,
        signal_samples.signal_order,
        signal_samples.signal,
        slice_index
),

slices as (
    select
        piece_id,
        signal_order,
        signal,
        peak_amplitude as signal_peak_amplitude,
        unnest(range({{ shape_width }})) as slice_index
    from signal_levels
),

/*
    Each slice's peak in dB below the signal's own peak, so a quiet
    instrument's shape is as readable as a loud one's. The eight block
    heights are 6 dB apart, down to {{ shape_floor_db }} dB; anything quieter, or
    silent, is a space. A dB scale shows release tails and reverb that
    would vanish on a linear one.
*/
slice_levels as (
    select
        slices.piece_id,
        slices.signal_order,
        slices.signal,
        slices.slice_index,
        (20 * log10(slice_peaks.peak_amplitude / slices.signal_peak_amplitude)) as _db_below_peak
    from slices
    left join slice_peaks
        on slice_peaks.piece_id = slices.piece_id
        and slice_peaks.signal_order = slices.signal_order
        and slice_peaks.signal = slices.signal
        and slice_peaks.slice_index = slices.slice_index
        and slice_peaks.peak_amplitude > 0
),

signal_shapes as (
    select
        piece_id,
        signal_order,
        signal,
        string_agg(
            case
                when _db_below_peak > {{ shape_floor_db }}
                    then substr('▁▂▃▄▅▆▇█', ceil(8 * (_db_below_peak - {{ shape_floor_db }}) / {{ -shape_floor_db }})::integer, 1)
                else ' '
            end,
            ''
            order by slice_index
        ) as shape
    from slice_levels
    group by
        piece_id,
        signal_order,
        signal
)

select
    signal_levels.piece_id,
    signal_levels.signal,
    round(20 * log10(nullif(signal_levels.peak_amplitude, 0)), 1) as peak_db,
    round(20 * log10(nullif(signal_levels.rms_amplitude, 0)), 1) as rms_db,
    -- peak over RMS: high for sparse, spiky sound; reverb and sustain bring it down
    round(20 * log10(signal_levels.peak_amplitude / nullif(signal_levels.rms_amplitude, 0)), 1) as crest_db,
    signal_shapes.shape
from signal_levels
join signal_shapes
    on signal_shapes.piece_id = signal_levels.piece_id
    and signal_shapes.signal_order = signal_levels.signal_order
    and signal_shapes.signal = signal_levels.signal
order by
    signal_levels.piece_id,
    signal_levels.signal_order,
    signal_levels.signal
