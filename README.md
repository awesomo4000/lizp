# Lizp

Write a Lisp expression. Get a Zig type or a native function at compile time.
Need to run scripts after startup? Embed the Lizp interpreter in your Zig app.

## From Lisp to Zig at comptime

```zig
const lizp = @import("lizp");

const Rect = lizp.synthesizeType(lizp.read(
    \\(struct (field width i64) (field height i64))
));
const area = lizp.Fn2("(* w h)", "w", "h");

pub fn main() void {
    const rect = Rect{ .width = 6, .height = 7 };
    @import("std").debug.print("Area = {d}\n", .{area(rect.width, rect.height)});
}
```

Zig checks the fields of `Rect` and compiles `area` into a native function.
The [comptime module](docs/comptime.md) leaves the interpreter out of the executable.

## Try it

[mise](https://mise.jdx.dev/) pins Zig 0.17.1 for both projects.

```sh
mise trust
mise install
(cd ct_lisp && mise exec -- zig build run)    # Area = 42
mise exec -- zig build run -- -e '(+ 20 22)'  # 42
```

The root project is the runtime interpreter. Run `mise exec -- zig build run`
for a REPL, or see the [embedding example](examples/embed.zig) and
[Lizp guide](docs/README.md) for native procedures, tail calls, and garbage collection.

For Zig 0.16.0, use the `zig-0.16.0-final` Git tag.
