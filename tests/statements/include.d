module tests.statements.include_;

private
{
    import djinja.djinja : JinjaConfig;
    import tests.asserts;

    enum JinjaConfig config = { allowFileLoading: true };
}


// Basic includes
unittest
{
    // Include raw data file
    assertRender!config(
            `{% include "./tests/files/raw.txt" %}`
            ,
            "RAWDATA"
        );

    // Ignore missing file
    assertRender!config(
            `{% include "notexisting.txt" ignore missing %}`
            ,
            ""
        );

    // Include first exists file
    assertRender!config(
            `{% include ["notexisting.txt", "./tests/files/raw.txt"] %}`
            ,
            "RAWDATA"
        );

    // Include first exists file or ignore if all missing
    assertRender!config(
            `{% include ["notexisting1.txt", "notexisting2.txt"] ignore missing %}`
            ,
            ""
        );
}


// Exception cases
unittest
{
    // Include non-existing files
    assertException!config(`{% include "notexisting.txt" %}`);
    assertException!config(`{% include ["notexisting1.txt", "notexisting2.txt"] %}`);
}


// Context bahavior
unittest
{
    // Include with context by default
    assertRender!config(
            `{% set a = 10 %}` ~
            `{% include "./tests/files/context.dj" %}`
            ,
            "10"
        );

    // Include with context manually
    assertRender!config(
            `{% set a = 10 %}` ~
            `{% include "./tests/files/context.dj" with context %}`
            ,
            "10"
        );

    // Include without context manually
    assertRender!config(
            `{% set a = 10 %}` ~
            `{% include "./tests/files/context.dj" without context %}`
            ,
            ""
        );
}
