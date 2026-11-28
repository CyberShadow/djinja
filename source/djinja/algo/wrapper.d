/**
  * Wrapper for translating Jinja calls into native D function calls
  *
  * Copyright:
  *     Copyright (c) 2018, Maxim Tyapkin.
  * Authors:
  *     Maxim Tyapkin
  * License:
  *     This software is licensed under the terms of the BSD 3-clause license.
  *     The full terms of the license can be found in the LICENSE.md file.
  */

module djinja.algo.wrapper;

private
{
    import std.algorithm : count, min;
    import std.format : fmt = format;
    import std.functional : toDelegate;
    import std.meta : Filter;
    import std.traits;
    import std.typecons : Tuple;
    import std.string : join;

    import djinja.exception : assertJinja = assertJinjaException;
    import djinja.uninode;
}


alias Function = UniNode delegate(UniNode);


/// Parameter UDA overriding the name exposed to templates, e.g. for D keywords.
struct jinjaName
{
    string name;
}


private enum isJinjaName(alias attr) = is(typeof(attr) == jinjaName);


template wrapper(alias F)
    if (isSomeFunction!F)
{
    alias ParameterIdents = ParameterIdentifierTuple!F;
    alias ParameterTypes = Parameters!F;
    alias ParameterDefs = ParameterDefaults!F;
    alias RT = ReturnType!F;
    alias PT = Tuple!ParameterTypes;

    alias NameOverrides(size_t i) =
        Filter!(isJinjaName, __traits(getAttributes, ParameterTypes[i .. i + 1]));

    // Parameter names as seen by the template author
    enum string[] ParameterNames = () {
        string[] names;
        static foreach (i; 0 .. PT.length)
        {
            static assert(NameOverrides!i.length <= 1,
                    "Multiple jinjaName on parameter `%s` of function `%s`"
                        .fmt(ParameterIdents[i], fullyQualifiedName!F));
            static if (NameOverrides!i.length)
                names ~= NameOverrides!i[0].name;
            else
                names ~= ParameterIdents[i];
        }
        return names;
    }();

    static foreach (i; 0 .. PT.length)
    {
        static if (NameOverrides!i.length)
        {
            static assert(ParameterIdents[i] != "varargs" && ParameterIdents[i] != "kwargs",
                    "jinjaName can't rename special parameter `%s` of function `%s`"
                        .fmt(ParameterIdents[i], fullyQualifiedName!F));
            static assert(ParameterNames[i] != "varargs" && ParameterNames[i] != "kwargs",
                    "Reserved jinjaName `%s` in function `%s`"
                        .fmt(ParameterNames[i], fullyQualifiedName!F));
            static assert(ParameterNames[].count(ParameterNames[i]) == 1,
                    "Duplicate parameter name `%s` in function `%s`"
                        .fmt(ParameterNames[i], fullyQualifiedName!F));
        }
    }


    Function wrapper()
    {
        UniNode func (UniNode params)
        {
            assertJinja(params.tag == UniNode.Tag.mapping, "Non object params");
            assertJinja(cast(bool)("varargs" in params), "Missing varargs in params");
            assertJinja(cast(bool)("kwargs" in params), "Missing kwargs in params");

            bool[string] filled;
            PT args;

            foreach(i, def; ParameterDefs)
            {
                static if (ParameterIdents[i] == "varargs")
                    args[i] = UniNode.emptySequence;
                else static if (ParameterIdents[i] == "kwargs")
                    args[i] = UniNode.emptyMapping;
                else static if (!is(def == void))
                    args[i] = def;
                else
                    filled[ParameterNames[i]] = false;
            }

            void fillArg(size_t idx, PType)(string key, UniNode val)
            {
                // TODO toBoolType, toStringType
                try
                    args[idx] = val.deserialize!PType;
                catch (Exception e)
                    assertJinja(0, "Can't deserialize param `%s` from `%s` to `%s` in function `%s`"
                                            .fmt(key, val.tag, PType.stringof, fullyQualifiedName!F));
            }

            UniNode varargs = UniNode.emptySequence;
            UniNode kwargs = UniNode.emptyMapping;

            bool isVarargs = false;
            int varargsFilled = 0;
            static foreach (int i; 0 .. PT.length)
            {
                static if (ParameterIdents[i] == "varargs" || ParameterIdents[i] == "kwargs")
                {
                    isVarargs = true;
                }
                if (params["varargs"].length > i)
                {
                    if (!isVarargs)
                    {
                        fillArg!(i, ParameterTypes[i])(ParameterNames[i], params["varargs"][i]);
                        filled[ParameterNames[i]] = true;
                    }
                    else
                        varargs ~= params["varargs"][i];
                    varargsFilled++;
                }
            }
            // Filled missed varargs
            if (varargsFilled < params["varargs"].length)
                foreach(i; varargsFilled .. params["varargs"].length)
                    varargs ~= params["varargs"][i];

            bool[string] kwargsFilled;
            static foreach(i, key; ParameterNames)
            {
                if (key in params["kwargs"])
                {
                    fillArg!(i, ParameterTypes[i])(key, params["kwargs"][key]);
                    filled[key] = true;
                    kwargsFilled[key] = true;
                }
            }
            // Filled missed kwargs
            foreach (string key, ref UniNode val; params["kwargs"])
            {
                if (key !in kwargsFilled)
                    kwargs[key] = val;
            }

            // Fill varargs/kwargs
            foreach(i, key; ParameterIdents)
            {
                static if (key == "varargs")
                    args[i] = varargs;
                else static if (key == "kwargs")
                    args[i] = kwargs;
            }

            string[] missedArgs = [];
            foreach(key, val; filled)
                if (!val)
                    missedArgs ~= key;

            if (missedArgs.length)
                assertJinja(0, "Missed values for args `%s`".fmt(missedArgs.join(", ")));

            static if (is (RT == void))
            {
                F(args.expand);
                return UniNode(null);
            }
            else
            {
                auto ret = F(args.expand);
                return ret.serialize!RT;
            }
        }

        return toDelegate(&func);
    }
}
