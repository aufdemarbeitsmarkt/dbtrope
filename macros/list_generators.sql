{% macro list_generator(spec) %}
    case
        when json_type({{ spec }}) = 'VARCHAR' then {
            'generator_name': regexp_extract({{ spec }} ->> '$', '^\s*(\w+)\s*\(', 1),
            'arguments': try_cast(
                string_split(regexp_extract({{ spec }} ->> '$', '\(([^()]*)\)', 1), ',') as double[]
            )
        }
    end
{% endmacro %}

{% macro list_generator_length(generator) %}
    try_cast(
        case {{ generator }}.generator_name
            -- whole steps from start up to but not including stop, as in Python
            when 'range' then greatest(
                ceil(({{ generator }}.arguments[2] - {{ generator }}.arguments[1]) / coalesce({{ generator }}.arguments[3], 1)),
                0
            )
            when 'fibonacci' then {{ generator }}.arguments[1]
        end
        as integer
    )
{% endmacro %}

{% macro list_generator_value(generator, position, paired_value) %}
    case
        when (
            {{ generator }}.generator_name = 'range'
            and len({{ generator }}.arguments) in (2, 3)
            and coalesce({{ generator }}.arguments[3], 1) <> 0
        ) then (
            {{ generator }}.arguments[1]
            + (({{ position }} - 1) * coalesce({{ generator }}.arguments[3], 1))
        )
        -- 1, 1, 2, 3, 5 …, by Binet's formula
        when {{ generator }}.generator_name = 'fibonacci' and len({{ generator }}.arguments) = 1 then
            round(pow((1 + sqrt(5)) / 2, {{ position }}) / sqrt(5))
        when {{ generator }}.generator_name = 'rolloff' and len({{ generator }}.arguments) = 1 then
            (1 / pow({{ paired_value }}, {{ generator }}.arguments[1]))
    end
{% endmacro %}
