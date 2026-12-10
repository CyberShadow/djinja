module tests.statements.set_;

private
{
    import tests.asserts;
    import djinja.djinja : loadData, renderData;
    import djinja.render : Render;
    import djinja.uninode : UniNode;
}


long[] testFunc()
{
    return [1, 2]; 
}


unittest
{
    // Simple set
    assertRender(`{% set a = 10 %}{{a}}`, "10");
    assertRender(`{% set a, b = 10, 'str' %}{{a ~ b}}`, "10str");

    // Set from iterable
    assertRender(`{% set a, b, c = [1, 's', [2,3]] %}{{a ~ b ~ c}}`, "1s[2, 3]");
    assertRender(`{% set a, b, c = (1, 's', [2,3]) %}{{a ~ b ~ c}}`, "1s[2, 3]");
    assertRender!(testFunc)(`{% set a, b = testFunc() %}{{a ~ b}}`, "12");
}

// Intended scope behavior
unittest
{
    assertRender(
            `{% with %}` ~
                `{% set a = 10 %}` ~
                `{{ a is defined }}` ~
            `{% endwith %}` ~
            `{{ a is defined }}`
            ,
            "true" ~ "false");
}

// Set inside `with` stays local
unittest
{
    assertRender(
            `{% set a = 10 %}` ~
            `{% with %}` ~
                `{% set a = 15 %}` ~
            `{% endwith %}` ~
            `{{ a }}`
            ,
            "10");
}

// Namespace for compitability
unittest
{
    assertRender(
            `{% set ns = namespace(a=10) %}` ~
            `{% with %}` ~
                `{% set ns.a = 15 %}` ~
            `{% endwith %}` ~
            `{{ ns.a }}`
            ,
            "15");
}


// Caller data is unchanged
unittest
{
    auto data = UniNode(["xs": UniNode([UniNode(3), UniNode(1), UniNode(2)])]);
    assertRenderKeepsData(`{{ xs|sort }}{{ xs }}`, data, "[1, 2, 3][3, 1, 2]");

    data = UniNode(["ys": UniNode(1)]);
    assertRenderKeepsData(`{% set ys = 7 %}{{ ys }}`, data, "7");
    assertRenderKeepsData(`{% for i in [1] %}{% set ys = 2 %}{{ ys }}{% endfor %}{{ ys }}`, data, "21");

    data = UniNode(["d": UniNode(["a": UniNode(1)])]);
    assertRenderKeepsData(`{% set d.a = 2 %}{{ d.a }}`, data, "2");
    assertRenderKeepsData(`{% set d.b = 3 %}{{ d.b }}`, data, "3");
    assertRenderKeepsData(`{% macro f(m) %}{% set m.a = 5 %}{% endmacro %}{{ f(d) }}{{ d.a }}`, data, "5");

    data = UniNode(["n": UniNode(["l": UniNode([UniNode(["v": UniNode(1)])])]),
                    "e": UniNode.emptyMapping]);
    assertRenderKeepsData(`{% set n.l[0].v = 9 %}{% set n.l[0] = 4 %}{{ n.l }}`, data, "[4]");
    assertRenderKeepsData(`{% set x = n.l %}{% set x[0].v = 8 %}{{ n.l[0].v }}`, data, "8");
    assertRenderKeepsData(`{% macro f(m) %}{% set m.a = 1 %}{% endmacro %}{{ f(e) }}{{ e.a }}`, data, "1");
    // render twice from the same Render: second render starts from fresh copy
    auto r = new Render(loadData(`{% set d.a = d.a + 1 %}{{ d.a }}`));
    data = UniNode(["d": UniNode(["a": UniNode(1)])]);
    assert(r.render(data) == "2");
    assert(r.render(data) == "2");
}

UniNode stored;
UniNode getStored() { return stored; }

unittest
{
    stored = UniNode(["a": UniNode(1)]);
    assert(renderData!(getStored)(`{% set s = getStored() %}{% set s.a = 2 %}{{ s.a }}{{ getStored().a }}`) == "21");
    assert(stored["a"].get!long == 1);
    // renderData variable
    auto v = UniNode(["a": UniNode(1)]);
    assert(renderData!(v)(`{% set v.a = 2 %}{{ v.a }}`) == "2");
    assert(v["a"].get!long == 1);
}

// Jinja2 scoping
unittest
{
    assertRender(`{% set x = 1 %}{% for i in [1,2] %}{% set x = i %}{{ x }}{% endfor %}|{{ x }}`, "12|1");
    assertRender(`{% set x = 0 %}{% for i in [1,2] %}[{{ x }}]{% set x = i %}{% endfor %}`, "[0][0]");
    assertRender(`{% for i in [] %}{% else %}{% set x = 1 %}{% endfor %}[{{ x }}]`, "[]");

    assertRender(`{% if true %}{% set x = 1 %}{% endif %}{{ x }}`, "1");
    assertRender(`{% if false %}{% elif true %}{% set x = 2 %}{% endif %}{{ x }}`, "2");
    assertRender(`{% if false %}{% else %}{% set x = 3 %}{% endif %}{{ x }}`, "3");
    assertRender(`{% for i in [1,2] %}{% if true %}{% set x = i %}{% endif %}{{ x }}{% endfor %}[{{ x }}]`, "12[]");
    assertRender(`{% if true %}{% macro m() %}M{% endmacro %}{% endif %}{{ m() }}`, "M");

    assertRender(`{% set x = 1 %}{% macro m() %}{% set x = 2 %}{{ x }}{% endmacro %}{{ m() }}{{ x }}`, "21");
    assertRender(`{% macro m() %}{{ x }}{% endmacro %}{% set x = 2 %}{{ m() }}`, "2");
    assertRender(`{% macro m(a=1) %}{% set a = a + 1 %}{{ a }}{% endmacro %}{{ m() }}{{ m(5) }}`, "26");
    assertRender(`{% macro m() %}{{ caller() }}{% endmacro %}{% set x = 1 %}{% call m() %}{% set x = 2 %}{{ x }}{% endcall %}{{ x }}`, "21");

    assertRender(`{% filter upper %}{% set x = 'a' %}{{ x }}{% endfilter %}[{{ x }}]`, "A[]");
    assertRender(`{% with %}{% set x = 1 %}{{ x }}{% endwith %}[{{ x }}]`, "1[]");
    assertRender(`{% block b %}{% set x = 1 %}{{ x }}{% endblock %}[{{ x }}]`, "1[]");
}

// Dotted / index assignment
unittest
{
    assertRender(`{% set ns = namespace(c=0) %}{% for i in [1,2,3] %}{% set ns.c = ns.c + i %}{% endfor %}{{ ns.c }}`, "6");
    assertRender(`{% set ns = namespace() %}{% for i in [1,2] %}{% set ns.last = i %}{% endfor %}{{ ns.last }}`, "2");
    assertRender(`{% set ns = namespace(c=0) %}{% macro m() %}{% set ns.c = 5 %}{% endmacro %}{{ m() }}{{ ns.c }}`, "5");
    assertRender(`{% macro bump(n) %}{% set n.c = n.c + 1 %}{% endmacro %}{% set ns = namespace(c=0) %}{{ bump(ns) }}{{ bump(ns) }}{{ ns.c }}`, "2");
    assertRender(`{% macro mark(n) %}{% set n.hit = 1 %}{% endmacro %}{% set ns = namespace() %}{{ mark(ns) }}{{ ns.hit }}`, "1");
    assertRender(`{% set ns = namespace() %}{% set ns.a, ns.b = 1, 2 %}{{ ns.a }}{{ ns.b }}`, "12");
    assertRender(`{% set ns = namespace(a=1) %}{% set n2 = ns %}{% set n2.a = 9 %}{{ ns.a }}`, "9");
    assertRender(`{% set d = {} %}{% set e = d %}{% set e.a = 9 %}{{ d.a }}`, "9");
    assertRender(`{% set d = {'a': 1} %}{% for i in [1] %}{% set d.a = 2 %}{% endfor %}{{ d.a }}`, "2");
    assertRender(`{% set l = [1, 2] %}{% set l[0] = 5 %}{{ l }}`, "[5, 2]");
    assertRender(`{% set ns = namespace(a=namespace(b=1)) %}{% set ns.a.b = 2 %}{{ ns.a.b }}`, "2");
    assertException(`{% set u.a = 2 %}`);
    assertException(`{{ namespace({'a': 1}) }}`);
    assertRender(`{{ namespace(a=1).a }}`, "1");
    assertException(`{% set l = [1] %}{% set l[3] = 2 %}`);
}


unittest
{
    import djinja.algo : namespace;

    auto fields = UniNode(["x": UniNode(1)]);
    assert(namespace(fields)["x"].get!long == 1);
    assertRender(`{% set ns = namespace(varargs=1, kwargs=2) %}{{ ns.varargs }}{{ ns.kwargs }}`, "12");
    assertException(`{{ namespace(1, varargs=2, kwargs=3) }}`);
}


unittest
{
    auto mapping = UniNode(["ok": UniNode(1)]);
    mapping["self"] = mapping;
    auto sequence = UniNode([UniNode(0), UniNode(1)]);
    sequence.getSequence[0] = sequence;
    auto data = UniNode(["m": mapping, "alias": mapping, "s": sequence]);

    auto r = new Render(loadData(
            `{% set m.self.ok = 2 %}{{ m.ok }}{{ alias.ok }}` ~
            `{% set s[0][1] = 3 %}{{ s[1] }}`));
    assert(r.render(data) == "223");
    assert(mapping["ok"].get!long == 1);
    assert(sequence[1].get!long == 1);
}


private UniNode echoValue(UniNode value)
{
    return value;
}


unittest
{
    assertRender!echoValue(
            `{% set d = namespace(ok=1) %}{% set d.self = d %}` ~
            `{% set e = echoValue(d) %}{% set e.self.ok = 2 %}{{ e.ok }}{{ d.ok }}`,
            "21");
    assertRender!echoValue(
            `{% set d = [0, 1] %}{% set d[0] = d %}` ~
            `{% set e = echoValue(d) %}{% set e[0][1] = 2 %}{{ e[1] }}{{ d[1] }}`,
            "21");
}
