# Lizp guide

When do you know the Lisp source? If it ships with your program, Zig can
evaluate it during compilation. If a user supplies it later, pass it to
the embedded interpreter. The two projects share a name and much of their
syntax, but each has its own module and language.

| Goal | Entry point | Example |
| --- | --- | --- |
| Turn a schema into a Zig type | [Comptime type synthesis](comptime.md#generate-a-zig-type) | [Rectangle](../ct_lisp/src/example.zig) |
| Compute a constant or compile a function | [Comptime evaluation](comptime.md#evaluate-source-during-compilation) | [Fibonacci and factorial](../ct_lisp/src/example.zig) |
| Run scripts or call Zig from Lisp | [Runtime evaluation](runtime.md#the-evaluation-contract) | [Embedding host](../examples/embed.zig) |
| Limit which functions a script can call | [Capability environments](runtime.md#capability-attenuated-environments) | [Restricted environment](../examples/capabilities.zig) |
| Trace execution and garbage collection | [Observation](runtime.md#sans-io-observation-spine) | [Event journal](../examples/observe.zig) |

## Try the same calculation both ways

From the repository root, run `mise trust` and `mise install` to select Zig
0.17.1. The [comptime example](../ct_lisp/src/example.zig) uses a Lisp
schema to define a Zig rectangle, then multiplies its dimensions with
a function compiled from `(* w h)`.

```sh
(cd ct_lisp && mise exec -- zig build run)
# Area = 42, followed by more examples
```

The runtime CLI can define the same operation from a string supplied on
the command line. Change the expression and run it again without editing Zig.

```sh
mise exec -- zig build run -- -e '(do (defn area [w h] (* w h)) (area 6 7))'
# 42
```

For an interactive session, run `mise exec -- zig build run`. Enter `:help`
to see the commands or `:quit` to exit.

## Choose the import

Both build scripts register a module named `lizp`. The root build uses
[`src/root.zig`](../src/root.zig) and the nested build uses
[`ct_lisp/src/lizp.zig`](../ct_lisp/src/lizp.zig). Use the corresponding
build directory when running tests.

```sh
mise exec -- zig build test
(cd ct_lisp && mise exec -- zig build test)
```
