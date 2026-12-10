module tests.statements.macro_;

private
{
    import tests.asserts;
}


unittest
{
    // Simple macro
    assertRender(`{% macro test %}MACRO{% endmacro %}{{test()}}`, "MACRO");

    // Macro with params
    assertRender(
            `{% macro test(a, b='', c='c', d=10) %}` ~
                `<test a="{{a}}" b="{{b}}" c="{{c}}" d={{d}} />` ~
            `{% endmacro %}` ~
            `{{test('A')}}` ~
            `{{test(10, 'b', 'c', 15) }}`
            , 
            `<test a="A" b="" c="c" d=10 />` ~
            `<test a="10" b="b" c="c" d=15 />`
        );

    // Simple call
    assertRender(
            `{% macro render_dialog(title, class='dialog') %}` ~
                `<div class="{{ class }}">` ~
                    `<h2>{{title}}</h2>` ~
                    `<div class="content">{{caller()}}</div>` ~
                `</div>` ~
            `{% endmacro %}` ~
            `{% call render_dialog("Hello world") %}` ~
                `Simple dialog render` ~
            `{% endcall %}` 
            , 
            `<div class="dialog">` ~
                `<h2>Hello world</h2>` ~
                `<div class="content">Simple dialog render</div>` ~
            `</div>`
        );

    // Call with params
    assertRender(
            `{% macro num_filter(numbers=[]) %}` ~
                `{% for n in numbers if n % 2 and n < 8 %}` ~
                    `{{caller(n, loop.cycle('#', '№'))}}` ~
                `{% endfor %}` ~
            `{% endmacro %}` ~
            `{% call(num, prefix='') num_filter([1,2,3,4,5,6,7,8,9]) %}` ~
                `Number: {{prefix}}{{num}}` ~
            `{% endcall %}` 
            , 
            `Number: #1` ~
            `Number: №3` ~
            `Number: #5` ~
            `Number: №7`
        );
}


unittest
{
    // varargs, kwargs
    assertRender(
            `{% macro test(a, b=0) %}` ~
                `A: {{a}} B: {{b}}`~
                `{{varargs}}` ~
                `{{kwargs | sort}}` ~
            `{% endmacro %}` ~
            `{{ test(1,2,3,4,c=5,d=6,e=7,f=8) }}`
            , 
            `A: 1 B: 2` ~
            `[3, 4]` ~
            `[['c', 5], ['d', 6], ['e', 7], ['f', 8]]`
        );
}


unittest
{
    // Each omitted macro argument gets a fresh mapping.
    assertRender(
            `{% macro bump(d={}) %}` ~
                `{% set d.x = 1 + (d.x if 'x' in d else 0) %}{{ d.x }}` ~
            `{% endmacro %}` ~
            `{{ bump() }}{{ bump() }}`
            ,
            `11`
        );

    // Repeated invocations of the same caller each get a fresh mapping.
    assertRender(
            `{% macro twice() %}{{ caller() }}{{ caller() }}{% endmacro %}` ~
            `{% call(d={}) twice() %}` ~
                `{% set d.x = 1 + (d.x if 'x' in d else 0) %}{{ d.x }}` ~
            `{% endcall %}`
            ,
            `11`
        );
}


unittest
{
    // A macro default sees its defining scope at invocation and earlier parameters.
    assertRender(
            `{% set offset = 1 %}` ~
            `{% macro add(a, b=a + offset) %}{{ b }}{% endmacro %}` ~
            `{% set offset = 2 %}` ~
            `{% with %}{% set offset = 10 %}{{ add(3) }}{% endwith %}`
            ,
            `5`
        );

    // A caller default resolves names where the call block was defined.
    assertRender(
            `{% macro invoke() %}{% set offset = 10 %}{{ caller(3) }}{% endmacro %}` ~
            `{% set offset = 2 %}` ~
            `{% call(a, b=a + offset) invoke() %}{{ b }}{% endcall %}`
            ,
            `5`
        );

    // Supplying the macro argument skips an expression that would fail.
    assertRender(
            `{% macro show(a=unknown.value) %}{{ a }}{% endmacro %}` ~
            `{{ show(a=7) }}`
            ,
            `7`
        );

    // Supplying the caller argument also skips its default expression.
    assertRender(
            `{% macro invoke() %}{{ caller(7) }}{% endmacro %}` ~
            `{% call(a=unknown.value) invoke() %}{{ a }}{% endcall %}`
            ,
            `7`
        );
}


// Extended behavior
unittest
{
    // Return value
    assertRender(
            `{% macro sum(a, b) %}` ~
            `{% endmacro return a + b %}` ~
            `{{ sum(1, 2) }}`
            , 
            `3`
        );

    // Macro as function/filter
    long a = 10;
    assertRender!(a)(
            `{% macro inc(a, b) %}` ~
            `{% endmacro return a + b %}` ~
            `{{ a.inc(10) }}` ~
            `{{ a | inc(15) }}`
            , 
            `20` ~ `25`
        );

    // Macro as test
    assertRender(
            `{% macro good(value) %}` ~
            `{% endmacro return value % 2 == 0 and value > 10 %}` ~
            `{{ 10 is good }}` ~
            `{{ 16 is good }}`
            , 
            `false` ~ `true`
        );
}


unittest
{
    // All formals shadow the defining scope before any default is evaluated.
    assertRender(
            `{% set a=9 %}{% macro m(a=a) %}[{{ a }}]{% endmacro %}{{ m() }}`,
            "[]");
    assertRender(
            `{% set b=9 %}{% macro m(a=b,b=2) %}[{{ a }}][{{ b }}]{% endmacro %}` ~
            `{{ m() }}|{{ m(b=3) }}|{{ m(b=unknown) }}`,
            "[][2]|[3][3]|[][]");
    assertRender(
            `{% set b=9 %}{% macro m() %}{{ caller() }}{% endmacro %}` ~
            `{% call(a=b,b=2) m() %}[{{ a }}][{{ b }}]{% endcall %}`,
            "[][2]");
}


unittest
{
    assertRender(
            `{% set varargs='V' %}{% set kwargs='K' %}` ~
            `{% macro m(a=varargs,b=kwargs) %}[{{ a }}][{{ b }}]{% endmacro %}{{ m() }}`,
            "[V][K]");
    assertRender(
            `{% set varargs='V' %}{% set kwargs='K' %}` ~
            `{% macro m() %}{{ caller() }}{% endmacro %}` ~
            `{% call(a=varargs,b=kwargs) m() %}[{{ a }}][{{ b }}]{% endcall %}`,
            "[V][K]");
    assertRender(
            `{% macro caller() %}{% endmacro return 'outer' %}` ~
            `{% macro m(a=caller()) %}[{{ a }}]{% endmacro %}` ~
            `{% call m() %}INNER{% endcall %}`,
            "[outer]");
}


unittest
{
    // Omitted formals with implicit body bindings stay undefined during defaults.
    assertRender(
            `{% set varargs='V' %}{% set kwargs='K' %}` ~
            `{% macro m(varargs, kwargs, a=varargs, b=kwargs) %}` ~
                `[{{ a }}][{{ b }}][{{ varargs }}][{{ kwargs }}]` ~
            `{% endmacro %}{{ m() }}`,
            "[][][[]][{}]");
    assertRender(
            `{% set varargs='V' %}{% set kwargs='K' %}` ~
            `{% macro m() %}{{ caller() }}{% endmacro %}` ~
            `{% call(varargs, kwargs, a=varargs, b=kwargs) m() %}` ~
                `[{{ a }}][{{ b }}][{{ varargs }}][{{ kwargs }}]` ~
            `{% endcall %}`,
            "[][][[]][{}]");
}


unittest
{
    import djinja.djinja : loadData;
    import djinja.exception : JinjaParserException;
    import std.exception : assertThrown;

    assertThrown!JinjaParserException(loadData(`{% macro m(a=1,a=2) %}{% endmacro %}`));
    assertThrown!JinjaParserException(loadData(`{% macro m(a,a=2) %}{% endmacro %}`));
    assertThrown!JinjaParserException(loadData(
            `{% macro m() %}{{ caller() }}{% endmacro %}{% call(a=1,a=2) m() %}{% endcall %}`));
}
