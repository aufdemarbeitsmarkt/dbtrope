{% macro list_rule_steps(spec) %}
    case
        when json_type({{ spec }}) = 'VARCHAR' then list_transform(
            string_split({{ spec }} ->> '$', '|'),
            lambda step: {
                'step_name': case
                    when regexp_full_match(step, '\s*\w+\s*(\([^()]*\))?\s*') then regexp_extract(step, '^\s*(\w+)', 1)
                end,
                'arguments': case
                    when trim(regexp_extract(step, '\(([^()]*)\)', 1)) = '' then []::double[]
                    else list_transform(
                        string_split(regexp_extract(step, '\(([^()]*)\)', 1), ','),
                        lambda argument: try_cast(argument as double)
                    )
                end
            }
        )
    end
{% endmacro %}

{% macro generator_length(step) %}
    try_cast(
        case
            when list_contains({{ step }}.arguments, null) then null
            -- whole steps from start up to but not including stop, as in Python
            when {{ step }}.step_name = 'range' then greatest(
                ceil(({{ step }}.arguments[2] - {{ step }}.arguments[1]) / coalesce({{ step }}.arguments[3], 1)),
                0
            )
            when {{ step }}.step_name = 'fibonacci' then {{ step }}.arguments[1]
        end
        as integer
    )
{% endmacro %}

{% macro generated_list(step, length, paired_list) %}
    case
        when list_contains({{ step }}.arguments, null) then null
        when (
            {{ step }}.step_name = 'range'
            and len({{ step }}.arguments) in (2, 3)
            and coalesce({{ step }}.arguments[3], 1) <> 0
        ) then list_transform(
            range(0, {{ length }}),
            lambda i: {{ step }}.arguments[1] + (i * coalesce({{ step }}.arguments[3], 1))
        )
        -- 1, 1, 2, 3, 5 …, by Binet's formula
        when {{ step }}.step_name = 'fibonacci' and len({{ step }}.arguments) <= 1 then list_transform(
            range(1, {{ length }} + 1),
            lambda i: round(pow((1 + sqrt(5)) / 2, i) / sqrt(5))
        )
        when {{ step }}.step_name = 'rolloff' and len({{ step }}.arguments) = 1 then list_transform(
            {{ paired_list }},
            lambda paired_value: 1 / pow(paired_value, {{ step }}.arguments[1])
        )
    end
{% endmacro %}

{% macro transformed_list(list, step) %}
    case
        when {{ step }} is null then {{ list }}
        when len({{ step }}.arguments) <> 0 then null
        when {{ step }}.step_name = 'reverse' then list_reverse({{ list }})
        when {{ step }}.step_name = 'normalize' then list_transform({{ list }}, lambda value: value / list_max({{ list }}))
        when {{ step }}.step_name = 'reciprocal' then list_transform({{ list }}, lambda value: 1 / value)
    end
{% endmacro %}
