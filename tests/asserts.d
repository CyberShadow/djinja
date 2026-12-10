module tests.asserts;


private
{
    import djinja.djinja;
    import djinja.render : Render;
    import djinja.uninode : UniNode;
}


void assertRender(T...)(string tmpl, string expected)
{
    auto result = renderData!(T)(tmpl);
    assert(expected == result, "Expected `"~expected~"`, got `"~result~"`");
}



void assertException(T...)(string tmpl)
{
    try
        renderData!(T)(tmpl);
    catch (Exception e)
        return;
    assert(0, "Exception throw was expected");
}


void assertRenderKeepsData(string tmpl, UniNode data, string expected)
{
    auto before = data.toString;
    auto result = new Render(loadData(tmpl)).render(data);
    assert(expected == result, "Expected `"~expected~"`, got `"~result~"`");
    assert(data.toString == before, "Render changed caller data");
}
