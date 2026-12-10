module tests.statements.other_;

private
{
    import tests.asserts;
    import djinja.djinja : JinjaConfig, loadData, render;
}


private void assertConfiguredRender(JinjaConfig config)(string tmpl, string expected)
{
    auto result = render(loadData!config(tmpl));
    assert(expected == result, "Expected `"~expected~"`, got `"~result~"`");
}


// Template-initiated file loading is disabled by default.
unittest
{
    import djinja.exception : JinjaParserException;
    import std.algorithm.searching : canFind;

    void assertFileLoadingDisabled(string tag, string tmpl)
    {
        try
            loadData(tmpl);
        catch (JinjaParserException error)
        {
            assert(error.msg.canFind(tag) && error.msg.canFind("disabled"), error.msg);
            return;
        }
        assert(0, "Expected file loading to be disabled for: " ~ tmpl);
    }

    assertFileLoadingDisabled("include", `{% include "./tests/files/raw.txt" %}`);
    assertFileLoadingDisabled("import", `{% import "./tests/files/test.dj" %}`);
    assertFileLoadingDisabled("from", `{% from "./tests/files/test.dj" import test %}`);
    assertFileLoadingDisabled("extends", `{% extends "./tests/files/template.dj" %}`);
    assertFileLoadingDisabled("include", `{% include "notexisting.txt" ignore missing %}`);
}


// Whitespace control
unittest
{
    assertRender(`{% if true %}`~" \n\t test \n\t "~`{% endif %}`, " \n\t test \n\t ");

    assertRender(`
        {%- for item in [1,2,3,4,5] -%}
            {{ item }}
        {%- endfor -%}
            `,
        "12345");

    assertRender(`
        {%- macro bubbleSort(l) %}
            {%- for i in l.length.range %}
                {%- for j in range(l.length - i - 1) %}
                    {%- if l[j] > l[j + 1]%}
                        {%- set l[j], l[j+1] = l[j+1], l[j] %}
                    {%- endif %}            
                {%- endfor %}
            {%- endfor %}
        {%- endmacro return l %}

        {%- set list = [5,4,3,2,1,0] -%}

        {{ bubbleSort(list) }}`,
        "[0, 1, 2, 3, 4, 5]");
}

// Hashes are ordinary text by default.
unittest
{
    enum text = "# Heading\n## Sub\n  # indented\nfoo # bar ## baz";
    assertRender(text, text);
}

unittest
{
    assertRender("# Heading {{ 1 }}\n## Sub\n  # indented\nfoo # {{ 2 }} ## baz",
                 "# Heading 1\n## Sub\n  # indented\nfoo # 2 ## baz");
}

// Inline statements
unittest
{
    enum JinjaConfig config = { stmtOpInline: "#", cmntOpInline: "##" };
    assertConfiguredRender!config(
`       # macro bubbleSort(l) ## comment
            # for i in l.length.range
                # for j in range(l.length - i - 1)
                    # if l[j] > l[j + 1]
                        # set l[j], l[j+1] = l[j+1], l[j]
                    # endif
                # endfor
            # endfor
        # endmacro return l ## inline comment

        #- set list = [5,4,3,2,1,0] -

        {{ bubbleSort(list) }}`,
        "[0, 1, 2, 3, 4, 5]");

    // Multiline inline statements
    assertConfiguredRender!config(
`# set a = [\
            1, \
               \
            2, \
               \
            3, \
          ] 
{{ a }}`,
        "[1, 2, 3]");
}

// Custom inline prefixes
unittest
{
    enum JinjaConfig config = { stmtOpInline: "%%", cmntOpInline: "%#" };
    assertConfiguredRender!config("%% set value = 7\n%# Hidden\n# Heading {{ value }}",
                                  "# Heading 7");
}

// Statement prefix enabled on its own
unittest
{
    enum JinjaConfig config = { stmtOpInline: "%%" };
    assertConfiguredRender!config("%% set value = 7\n## Sub\n{{ value }}",
                                  "## Sub\n7");
}

// Comment prefix enabled on its own
unittest
{
    enum JinjaConfig config = { cmntOpInline: "##" };
    assertConfiguredRender!config("## Hidden\n# Heading {{ 7 }}", "# Heading 7");
}


unittest
{
    assertRender(`{% filter replace('a', 'b') %}a{{ 'a' }}a{% endfilter %}`, "bbb");
}


unittest
{
    assertRender(`{% set xs = [3, 1, 2] %}{{ xs|sort }}{{ xs }}`, "[1, 2, 3][3, 1, 2]");
}


unittest
{
    import djinja.exception : JinjaRenderException;
    import djinja.render : Render;
    import djinja.uninode : UniNode;
    import std.exception : assertThrown;

    auto renderer = new Render(loadData(
            `{% macro m(x=seed.value) %}{{ x }}{% endmacro %}` ~
            `prefix|{% filter upper %}{{ m() }}{% endfilter %}|suffix`));
    assertThrown!JinjaRenderException(renderer.render(UniNode(["seed": UniNode.emptyMapping])));
    auto data = UniNode(["seed": UniNode(["value": UniNode("Mixed")])]);
    auto result = renderer.render(data);
    assert(result == "prefix|MIXED|suffix", result);
}
