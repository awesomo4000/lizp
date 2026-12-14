# Lizp at comptime

The [comptime module](../ct_lisp/src/lizp.zig) accepts Lisp source known
at build time. It can return a string, construct a Zig type, or compile
a function that takes runtime arguments. It has no Poolside dependency.

Run `mise exec -- zig build run` in `ct_lisp/` for the
[example program](../ct_lisp/src/example.zig). The snippets below share
the same import and can go together in a Zig file.

## Generate a Zig type

`read` parses the schema into a Lisp value. `synthesizeType` walks that
value and returns a Zig type. The compiler checks field names and types
wherever you construct or use a value.

```zig
const lizp = @import("lizp");

const User = lizp.synthesizeType(lizp.read(
    \\(struct (field name string) (field age int) (field active bool))
));
const user = User{ .name = "Ada", .age = 36, .active = true };

comptime {
    lizp.bridge.verifyType(User, lizp.read(
        "((has name string) (has age int) (field-count 3))",
    ));
}
```

Here `string` becomes `[]const u8` and `int` becomes `i64`. Nest forms to
express optional fields, fixed arrays, and tagged unions.

```zig
const Sample = lizp.synthesizeType(lizp.read(
    \\(union (variant reading (array 4 i32)) (variant missing void))
));
const sample = Sample{ .reading = .{ 2, 3, 5, 7 } };
const Color = lizp.synthesizeType(lizp.read("(enum red green blue)"));
const MaybeColor = lizp.synthesizeType(lizp.read("(optional (enum red green blue))"));
```

The [bridge tests](../ct_lisp/src/tests.zig) also show how to build a
message protocol, check effect sets, and compute vector lengths in Lisp.

## Evaluate source during compilation

`run` evaluates one expression and returns the printed result as a Zig
string. Use `runProgram` when later expressions need earlier definitions.
For macro expansion, call `expandAndEval` explicitly.

```zig
const result = lizp.run("(let [x 10 y 20] (+ x y))"); // "30"
const total = lizp.runProgram(
    \\(def base 100)
    \\(defn add-to-base [x] (+ base x))
    \\(add-to-base 10)
); // "110"
const threaded = lizp.expandAndEval("(-> 1 (+ 2) (* 3))"); // "9"

comptime {
    lizp.assertLisp("(= (+ 2 3) 5)");
    lizp.assertLispEq("(* 6 7)", "42");
}
```

A failed assertion stops the Zig build. The evaluator supports closures,
lists, quoted forms, and recursion by passing a function to itself.
The macro layer includes `when`, `unless`, `cond`, `->`, `->>`, `and`, and `or`.

## Compile a native function

The source and parameter names are known at comptime. The arguments
can arrive later. For example, `square` has Zig type `fn (i64) i64`.

```zig
const square = lizp.Fn1("(* x x)", "x");
const absolute = lizp.Fn1("(if (< x 0) (- 0 x) x)", "x");
const diffSq = lizp.Fn2("(* (+ a b) (- a b))", "a", "b");
const factorial = lizp.RecFn1(
    "(if (= n 0) 1 (* n (self (- n 1))))",
    "self", "n",
);

pub fn main() void {
    const print = @import("std").debug.print;
    print("{s} {d} {d} {d} {d}\n", .{
        user.name, square(7), absolute(-42), diffSq(10, 3), factorial(12),
    });
    // Ada 49 42 91 479001600
}
```

`Fn1`, `Fn2`, and `Fn3` compile integer expressions with one to three
parameters. `RecFn1` and `RecFn2` also take a name for recursive calls.
The [compiler](../ct_lisp/src/compiler.zig) handles arithmetic, comparisons,
`if`, `let`, and `do`. Use the evaluator for list operations and closures.

[Guide](README.md) · [Runtime interpreter](runtime.md)
