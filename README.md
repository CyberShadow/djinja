# djinja


## About

This library is an attempt to implement [Jinja2 template engine](http://jinja.pocoo.org/docs/2.10/templates/) on D language.

### 1. Supported features

##### Default delimiters:

* Statements `{%` ... `%}`
* Expressions `{{` ... `}}`
* Comments `{#` ... `#}`
* Configurable line statements and line comments

##### Variables:

* Variable itself: `foo`
* Variable's field: `foo.bar` or `foo['bar']`
* Variables array: `foos[2]`

##### Expressions:

* Integer number: `42`
* Floating number `42.2`
* String: `"Some string"`, `'Another string'`
* Boolean: `true`/`false`, `True`/`False`
* Array: `[1, 'string', false]`
* List: `(1, 'string', false)` *note: internal list representation still is array*
* Dictionary: `{'a': 10, 'b': true}` or `{a: 10, b: true}` ***note: keys in dictionary can only be strings*** 
* Math Operators: `**`, `*`, `/`, `//`, `%`, `+`, `-`
* Logic operators: `(` ... `)`, `not`, `and`, `or`
* Comparison operators: `==`, `!=`, `>=`, `<=`, `>`, `<`
* Other operators: `in`, `is`, `|`, `~`, `...(...)`
* Ternary if: `... if ... else ...`

##### Statements:

* If: `if`/`elif`/`else`/`endif`
* For: `for`/`else`/`endfor`
* Macros: `macro`/`endmacro`
* Call: `call`/`endcall`
* Set: `set`
* Filter: `filter`
* Extending: `extends`, `block`/`endblock`
* Import: `import`
* Include: `include`
* With: `with`/`endwith` *note: without assignment*

##### Whitespace control:

Space control with `-` operator allowed only for statements: `{%- ... -%}`

### 2. Differences from Jinja2

Known differences from Python Jinja2 3.1.6. Most are unintended gaps that may be fixed in future versions; exceptions are noted.

* There is no loader abstraction. Jinja2 resolves `include`, `import`, `from … import`, and `extends` through a configured loader (and has none by default). djinja can only read paths directly from the filesystem, relative to the process working directory, and only when `JinjaConfig.allowFileLoading` is set; otherwise these tags are errors.
* Dotted and index assignment work on any mapping or list, including nested targets such as `{% set a.b[0].c = 1 %}` (see [Additional features](#3-additional-features)). Jinja2 allows attribute assignment only on `namespace()` objects. This is kept deliberately: enforcing the Jinja2 rule needs a distinct namespace value type, which UniNode cannot represent. Render data is copied, so these writes never reach the caller's data.
* djinja implements a subset of Jinja2's built-ins.
  * Functions — `range`, `length`/`count`, `namespace`
  * Filters — `default`/`d`, `escape`/`e`, `upper`, `lower`, `replace`, `indent`, `trim`, `sort`, `keys`
  * Tests — `defined`, `undefined`, `number`, `list`, `dict`
* The `sort` filter compares rendered strings case-sensitively. Sorting `[-10, 2, 10, -2, 0]` gives `[-10, -2, 0, 10, 2]`. Jinja2 sorts numbers numerically and strings case-insensitively by default.
* Mappings iterate in D associative-array order. A loop over a mapping yields `[key, value]` pairs. With `{% for x in {'b': 1} %}{{ x }}{% endfor %}`, djinja prints `['b', 1]` and Jinja2 prints `b`.
* A recursive `loop(...)` call sees `set` bindings from the iteration that invoked it. Jinja2 starts each recursive call from the scope enclosing the loop. With `{% set x='outer' %}{% for node in [[[]]] recursive %}[{{ x }}]{% set x='inner' %}{{ loop(node) }}{% endfor %}|{{ x }}`, djinja prints `[outer][inner]|outer` and Jinja2 prints `[outer][outer]|outer`.
* A block can see enclosing loop variables without `scoped`. With `{% for i in [1] %}{% block b %}[{{ i }}]{% endblock %}{% endfor %}`, djinja prints `[1]` and Jinja2 prints `[]`.
* `super()` can see local assignments in the overriding block. If `base.dj` contains `{% block body %}[{{ x }}]{% endblock %}` and the child extends it and defines `{% block body %}{% set x = 'child' %}{{ super() }}{% endblock %}`, djinja prints `[child]` and Jinja2 prints `[]`.
* Statements after `{% extends %}` in a child template are skipped. A top-level `set` after that tag has no effect on parent blocks.
* `from 'x' import name` can import macros only.
* Imports and includes using `without context` still see the caller's render data. Jinja2 exposes only globals in that case.
* Macros imported with `with context` read the importer's live bindings in their bodies and default expressions. Jinja2 uses the bindings from the time of import. If `macros.dj` defines `{% macro m(a=value) %}[{{ a }}][{{ value }}]{% endmacro %}`, setting `value` to `'before'` before `{% from 'macros.dj' import m with context %}` and to `'after'` before `{{ m() }}` prints `[after][after]` in djinja and `[before][before]` in Jinja2.
* Filter blocks apply the filter to each output chunk separately. A `replace` match cannot span literal text and the output of a `{{ … }}` expression.
* `namespace()` accepts keyword arguments only. Jinja2 also accepts a positional mapping.
* Namespaces are plain mappings. They print as `{a: 1}`, can be iterated, support `length` and `is dict`, and compare by contents.
* A macro called in an expression writes its body directly to the output at the call site. The expression receives the macro's explicit `return` value, or an undefined value if it has no `return`. Jinja2 returns the rendered body. If `other()` emits `CHUNK`, then `{% set n = other() %}[{{ n }}]` prints `CHUNK[]` in djinja and `[CHUNK]` in Jinja2. Output a macro writes while it is used as a filter is filtered again.
* The implicit `varargs` sequence and `kwargs` mapping mask macro parameters with those names in the macro body. Given `{% macro m(kwargs='K') %}[{{ kwargs }}]{% endmacro %}`, the calls `{{ m() }}{{ m('P') }}{{ m(kwargs='N') }}` print `[{}][{}][{}]` in djinja and `[K][P][N]` in Jinja2.
* Macro and call-block defaults run before the invocation's implicit `varargs`, `kwargs`, and `caller` bindings are installed. Jinja2 makes those bindings available to defaults when the body uses them. With `{% macro m(a=kwargs is defined) %}[{{ a }}]{{ kwargs }}{% endmacro %}{{ m() }}`, djinja prints `[false]{}` and Jinja2 prints `[True]{}`.
* Call syntax `name(...)` resolves functions and macros even when a variable or parameter has the same name. With `{% set range='x' %}{{ range(2) }}`, djinja prints `[0, 1]` and Jinja2 raises a type error.
* djinja prints lowercase `true` and `false`, unquoted mapping keys such as `{a: 1}`, and whole-valued floats such as `1.0` as `1`. Jinja2 prints `True`, `False`, `{'a': 1}`, and `1.0`.
* `none` and `None` are undefined names and print an empty string. Jinja2 treats them as literals and prints `None`.
* Integer arithmetic follows D. In djinja, `7 / 2` gives `3`, `-7 // 2` gives `-3`, and `-7 % 2` gives `-1`. In Jinja2 those expressions give `3.5`, `-4`, and `1`.
* String concatenation uses `~`. The expression `'a' + 'b'` raises an error in djinja and gives `ab` in Jinja2.
* Tuples such as `(1, 2)` are lists. A bare name in a dictionary literal is a literal key in djinja, so `{a: 1}` means `{'a': 1}`. Jinja2 looks up the variable `a`.
* djinja lacks block `set`, `raw`, assignments in `with` tags, subscripts on literals such as `'abc'[1]`, slices such as `l[1:]`, and whitespace control on expressions and comments.

### 3. Additional features

##### 1. Set variable fields / array members

Assignments can update mapping fields and array elements. Jinja2 only allows object assignment to namespace attributes.
A plain `set` inside a block or loop stays local, so use a namespace or mapping to share state across scopes.

```jinja
{% set foo = {} %}
{% set foo.bar = 10 %}
{{ foo.bar }} {# 10 #}
```

```jinja
{% set foos = [1, 2, 3] %}
{% set foos[2] = 30 %}
{{ foos }} {# [1, 2, 30] #}
```

##### 2. UFCS

It is possible to use Uniform Function Call Syntax for variables like in D:

```jinja
{% set foo = [1, 1, 1, 1, 1] %}
{{ range(length(foo)) }} {# [0, 1, 2, 3, 4] #}
{{ foo.length.range }}   {# [0, 1, 2, 3, 4] #}
```

##### 3. Macro return expression

You can return value from user defined macros due to `return` keyword in `endmacro` statement:

```jinja
{% macro sum(numbers) %}
    {% set ns = namespace(total=0) %}
    {% for num in numbers %}
        {% set ns.total = ns.total + num %}
    {% endfor %}
{% endmacro return ns.total %}

{{ sum([1, 2, 3, 4]) * 10 }} {# 100 #}
```

##### 4. Macro as function / test / filter

Since macros can return value, you can use them as functions / filters / tests:

```jinja
{% macro sum(numbers) %}
    {% set ns = namespace(total=0) %}
    {% for num in numbers %}
        {% set ns.total = ns.total + num %}
    {% endfor %}
{% endmacro return ns.total %}

{{ [0, 1, 2, 4] | sum }} {# 7 #}
```

```jinja
{% macro large(l) %}
{% endmacro return l is list and l.length > 10 %}

{{ 'yes' if [0, 1, 2] is large else 'no' }} {# no #}
```

##### 5. Macro as closure

It is possible to define macro inside another macro and inner macro has link to external contexts.
```jinja
{% set a = 1 %}
{% macro m1 %}  {# variables `a`, `b` are available inside #}
    {% set b = 2 %}
    {% macro m2 %}  {# variables `a`, `b`, `c` are available inside #}
    	{% set c = 3 %}
    {% endmacro %}
{% endmacro %}
```
```jinja
{% set c = namespace(n=0) -%}

{%- macro inc() -%}
    {% set c.n = c.n + 1 %}
{%- endmacro return c.n -%}

{{ inc() }} {# 1 #}
{{ inc() }} {# 2 #}
{{ inc() }} {# 3 #}
{{ inc() }} {# 4 #}
```


## Usage

##### 1. Public imported functions

###### renderData
```d 
string renderData(T...)(string tmpl);
```
Rendering data from the template

*Parameters:*
* `T...` - aliases for exported variables and functions
* `tmpl` - template to be rendered

*Returns:* rendered template

###### renderFile
```d 
string renderFile(T...)(string path);
```
Rendering data from the file

*Parameters:*
* `T...` - aliases for exported variables and functions
* `path` - path to template file

*Returns:* rendered template

###### loadData
```d 
TemplateNode loadData(JinjaConfig config = defaultConfig)(string tmpl);
```
Parsing template from string to AST for further rendering

*Parameters:*
* `config` - configuration for djinja
* `tmpl` - template to be parsed

*Returns:* parsed template

###### loadFile
```d 
TemplateNode loadFile(JinjaConfig config = defaultConfig)(string path);
```
Parsing template from file to AST for further rendering via `render` function

*Parameters:*
* `config` - configuration for djinja
* `path` - path to template file

*Returns:* parsed template

###### render
```d 
string render(T...)(TemplateNode tree);
```
Rendering data from the AST

*Parameters:*
* `T...` - aliases for exported variables and functions
* `tree` - parsed template

*Returns:* rendered template

###### JinjaConfig
Default configuration:
```d
struct JinjaConfig
{
    string exprOpBegin  = "{{";
    string exprOpEnd    = "}}";
    string stmtOpBegin  = "{%";
    string stmtOpEnd    = "%}";
    string cmntOpBegin  = "{#";
    string cmntOpEnd    = "#}";
    string cmntOpInline = "";
    string stmtOpInline = "";
    bool allowFileLoading = false;
}
```

Line statements and line comments are disabled by default, as in Jinja2.
Set either prefix to enable the corresponding syntax.

```d
enum JinjaConfig cfg = { cmntOpInline: "##", stmtOpInline: "#" };
auto tree = loadData!cfg("# set name = 'Jinja'\n{{ name }} ## comment");
auto result = render(tree);
```

Template file loading is disabled by default. Set `allowFileLoading` to `true`
to enable `include`, `import`, `from ... import`, and `extends`.
An explicit `loadFile` call can still read the top-level template with the
default configuration.

```d
enum JinjaConfig cfg = { allowFileLoading: true };
auto tree = loadFile!cfg("page.dj");
```

##### 2. Parameter names

Template keyword arguments match D parameter names. Use `@jinjaName` to expose
a parameter under another name, such as a D keyword:

```d
string wrap(string s, @jinjaName("delegate") string delegate_)
{
    return delegate_ ~ s ~ delegate_;
}

auto result = renderData!(wrap)("{{ wrap('a', delegate='*') }}"); // *a*
```

The special `varargs` and `kwargs` parameters can't be renamed.

##### 3. Examples

```d
import std.stdio;
import djinja;

int sum(int a, int b)
{
    return a + b;
}

void main()
{
    int num = 10;
    auto result = renderData!(num, sum)("{{ sum(num, 15) }}");
    writeln(result); // 25
}
```

```d
import std.stdio;
import djinja;

int sum(int a, int b)
{
    return a + b;
}

void main()
{

    enum JinjaConfig conf = { exprOpBegin: "<", exprOpEnd: ">" }; 

    auto ast = loadFile!(conf)("simple.dj"); // simple.dj: "< sum(1, 2) >"
    auto result = render!(sum)(ast);

    writeln(result); // 3
}
```

### Todo list

* Make a wrapper for UniNode that allows using macros as passed values
* Extend whitespace control behavior
* Add more tests
