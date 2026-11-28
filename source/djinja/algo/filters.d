/**
  * Description of global filters
  *
  * Copyright:
  *     Copyright (c) 2018, Maxim Tyapkin.
  * Authors:
  *     Maxim Tyapkin
  * License:
  *     This software is licensed under the terms of the BSD 3-clause license.
  *     The full terms of the license can be found in the LICENSE.md file.
  */

module djinja.algo.filters;

private
{
    import djinja.algo.wrapper;
    import djinja.uninode;
    import std.typecons : Nullable;
}


Function[string] globalFilters()
{
    return cast(immutable)
        [
            "default": wrapper!defaultVal,
            "d":       wrapper!defaultVal,
            "escape":  wrapper!escape,
            "e":       wrapper!escape,
            "upper":   wrapper!upper,
            // The shared table makes `x is lower` use the filter's string truthiness.
            "lower":   wrapper!lower,
            "replace": wrapper!replace,
            "indent":  wrapper!indent,
            "trim":    wrapper!trim,
            "sort":    wrapper!sort,
            "keys":    wrapper!keys,
        ];
}


UniNode defaultVal(UniNode value, UniNode default_value = UniNode(""), bool boolean = false)
{
    if (value.tag == UniNode.Tag.nil)
        return default_value;

    if (!boolean)
        return value;

    value.toBoolType;
    if (!value.get!bool)
        return default_value;

    return value;
}


string escape(string s)
{
    import std.array : appender;

    auto w = appender!string;
    w.reserve(s.length);

    foreach (char ch; s)
        switch (ch)
        {
            case '&':  w.put("&amp;");  break;
            case '\"': w.put("&quot;"); break;
            case '\'': w.put("&apos;"); break;
            case '<':  w.put("&lt;");   break;
            case '>':  w.put("&gt;");   break;
            default:   w.put(ch);       break;
        }

    return w.data;
}


string upper(string str)
{
    import std.uni : toUpper;
    return str.toUpper;
}


string lower(string s)
{
    import std.uni : toLower;
    // Phobos does not apply Python's contextual final-sigma mapping.
    return s.toLower;
}


// The wrapper exposes the replacement keyword as new_ because new is reserved in D.
string replace(string s, string old, string new_, Nullable!long count = Nullable!long.init)
{
    import std.array : appender;
    import std.string : indexOf;

    auto remaining = count.isNull ? -1L : count.get;
    if (remaining == 0)
        return s;

    auto result = appender!string;
    if (!old.length)
    {
        foreach (size_t offset, dchar character; s)
        {
            if (remaining == 0)
            {
                result.put(s[offset .. $]);
                return result.data;
            }
            result.put(new_);
            result.put(character);
            if (remaining > 0)
                --remaining;
        }
        if (remaining != 0)
            result.put(new_);
        return result.data;
    }

    while (remaining != 0)
    {
        auto match = s.indexOf(old);
        if (match < 0)
            break;
        result.put(s[0 .. match]);
        result.put(new_);
        s = s[match + old.length .. $];
        if (remaining > 0)
            --remaining;
    }
    result.put(s);
    return result.data;
}


string indent(string s, UniNode width = UniNode(4), bool first = false, bool blank = false)
{
    import std.array : appender, replicate;
    import std.string : lineSplitter;
    import djinja.exception : JinjaRenderException;

    string indentation;
    switch (width.tag) with (UniNode.Tag)
    {
        case text:
            indentation = width.get!string;
            break;
        case integer:
            auto spaces = width.get!long;
            if (spaces > 0)
                indentation = " ".replicate(cast(size_t)spaces);
            break;
        case uinteger:
            indentation = " ".replicate(cast(size_t)width.get!ulong);
            break;
        default:
            throw new JinjaRenderException("Indent width must be an integer or string");
    }

    // Phobos lineSplitter omits Python's U+001C through U+001E separators.
    auto lines = (s ~ "\n").lineSplitter;
    auto result = appender!string;
    if (first)
        result.put(indentation);
    result.put(lines.front);
    lines.popFront();
    foreach (line; lines)
    {
        result.put('\n');
        if (blank || line.length)
            result.put(indentation);
        result.put(line);
    }
    return result.data;
}


string trim(string s, Nullable!string chars = Nullable!string.init)
{
    import std.range.primitives : back, front, popBack, popFront;
    import std.string : strip;
    import std.uni : isWhite;

    if (!chars.isNull)
        return s.strip(chars.get);

    bool isPythonWhitespace(dchar c)
    {
        return isWhite(c) || (c >= 0x1C && c <= 0x1F);
    }

    while (s.length && isPythonWhitespace(s.front))
        s.popFront();
    while (s.length && isPythonWhitespace(s.back))
        s.popBack();
    return s;
}


UniNode sort(UniNode value)
{
    import std.algorithm : sort;

    switch (value.tag) with (UniNode.Tag)
    {
        case sequence:
            auto arr = value.getSequence;
            sort!((a, b) => a.getAsString < b.getAsString)(arr);
            return UniNode(arr);

        case mapping:
            UniNode[] arr;
            foreach (string key, UniNode val; value)
                arr ~= UniNode([UniNode(key), val]);
            sort!"a[0].get!string < b[0].get!string"(arr);
            return UniNode(arr);

        default:
            return value;
    }
}


UniNode keys(UniNode value)
{
    if (value.tag != UniNode.Tag.mapping)
        return UniNode(null);

    UniNode[] arr;
    foreach (string key, UniNode val; value)
        arr ~= UniNode(key);
    return UniNode(arr);
}
