{#- a rule is a generator followed by up to four transforms -#}
{%- set max_rule_steps = 5 -%}

with partial_specs as (
    select
        piece_id,
        instrument_name,
        (partials -> 'ratios') as _ratios_spec,
        (partials -> 'amplitudes') as _amplitudes_spec
    from {{ ref('piece_instruments') }}
),

/*
    Each list is written out, or a rule such as range(1, 9) or
    fibonacci() | reverse: a generator, then transforms, each a step of
    macros/list_generators.sql.
*/
partial_steps as (
    select
        piece_id,
        instrument_name,
        case
            when json_type(_ratios_spec) = 'ARRAY' then from_json(_ratios_spec, '["double"]')
        end as _written_ratios,
        case
            when json_type(_amplitudes_spec) = 'ARRAY' then from_json(_amplitudes_spec, '["double"]')
        end as _written_amplitudes,
        {{ list_rule_steps('_ratios_spec') }} as _ratio_steps,
        {{ list_rule_steps('_amplitudes_spec') }} as _amplitude_steps
    from partial_specs
),

-- null for a generator such as rolloff(k) or fibonacci() that has no length of its own and takes the other list's
partial_counts as (
    select
        *,
        coalesce(
            len(_written_ratios),
            {{ generator_length('_ratio_steps[1]') }}
        ) as _ratio_count,
        coalesce(
            len(_written_amplitudes),
            {{ generator_length('_amplitude_steps[1]') }}
        ) as _amplitude_count
    from partial_steps
),

ratios_generated as (
    select
        *,
        case
            when _written_ratios is not null then _written_ratios
            when len(_ratio_steps) <= {{ max_rule_steps }} then
                {{ generated_list('_ratio_steps[1]', 'coalesce(_ratio_count, _amplitude_count)', 'null') }}
        end as _ratios
    from partial_counts
),

{%- for step_index in range(2, max_rule_steps + 1) %}

ratios_transformed_{{ step_index }} as (
    select * replace ({{ transformed_list('_ratios', '_ratio_steps[' ~ step_index ~ ']') }} as _ratios)
    from {{ 'ratios_generated' if loop.first else 'ratios_transformed_' ~ (step_index - 1) }}
),
{%- endfor %}

-- amplitudes come second, so a generator such as rolloff(k) can read the finished ratios
amplitudes_generated as (
    select
        *,
        case
            when _written_amplitudes is not null then _written_amplitudes
            when len(_amplitude_steps) <= {{ max_rule_steps }} then
                {{ generated_list('_amplitude_steps[1]', 'coalesce(_amplitude_count, _ratio_count)', '_ratios') }}
        end as _amplitudes
    from ratios_transformed_{{ max_rule_steps }}
),

{%- for step_index in range(2, max_rule_steps + 1) %}

amplitudes_transformed_{{ step_index }} as (
    select * replace ({{ transformed_list('_amplitudes', '_amplitude_steps[' ~ step_index ~ ']') }} as _amplitudes)
    from {{ 'amplitudes_generated' if loop.first else 'amplitudes_transformed_' ~ (step_index - 1) }}
),
{%- endfor %}

/*
    The two lists pair up by position. Unlike a voice's beats, a short list
    doesn't repeat: the positions it lacks are null, which the test reports,
    as is a list from an unknown or misused rule. Every instrument gets at
    least one row, so one whose rules give no partials fails the test
    rather than going silent.
*/
partial_indexes as (
    select
        *,
        unnest(
            range(1, greatest(len(_ratios), len(_amplitudes), 1) + 1)
        ) as partial_index
    from amplitudes_transformed_{{ max_rule_steps }}
)

select
    piece_id,
    instrument_name,
    partial_index,
    _ratios[partial_index] as frequency_ratio,
    _amplitudes[partial_index] as partial_amplitude
from partial_indexes
