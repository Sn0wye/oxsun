//! Tests for src/core/fast_strip.zig
const std = @import("std");
const testing = std.testing;

const fast_strip = @import("core").fast_strip;

test "poller: let with generic ReturnType union without semicolon followed by return function" {
    const alloc = testing.allocator;
    const src =
        \\export function createPoller<TParams extends unknown[]>(
        \\  task: (...params: TParams) => void,
        \\  intervalMs: number
        \\): (...params: TParams) => void {
        \\  let handle: ReturnType<typeof setInterval> | undefined
        \\
        \\  return function (...params: TParams) {
        \\    if (handle) clearInterval(handle)
        \\    handle = setInterval(() => task(...params), intervalMs)
        \\  }
        \\}
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        \\export function createPoller(
        \\  task,
        \\  intervalMs
        \\) {
        \\  let handle
        \\
        \\  return function (...params) {
        \\    if (handle) clearInterval(handle)
        \\    handle = setInterval(() => task(...params), intervalMs)
        \\  }
        \\}
    , out);
}

test "ASI: let/const/var union with undefined followed by return" {
    const alloc = testing.allocator;
    const cases = [_]struct { input: []const u8, expected: []const u8 }{
        .{
            .input =
            \\export function f() {
            \\  let x: string | undefined
            \\  return x
            \\}
            ,
            .expected =
            \\export function f() {
            \\  let x
            \\  return x
            \\}
            ,
        },
        .{
            .input =
            \\export function f() {
            \\  const x: string | undefined = undefined
            \\  return x
            \\}
            ,
            .expected =
            \\export function f() {
            \\  const x = undefined
            \\  return x
            \\}
            ,
        },
        .{
            .input =
            \\export function f() {
            \\  var x: number | undefined
            \\  return x
            \\}
            ,
            .expected =
            \\export function f() {
            \\  var x
            \\  return x
            \\}
            ,
        },
    };

    for (cases) |c| {
        const out = (try fast_strip.tryFastTsStrip(c.input, alloc)) orelse return error.ExpectedFastPath;
        defer alloc.free(out);
        try testing.expectEqualStrings(c.expected, out);
    }
}

test "ASI: let type annotation resets in_var_decl before returned object literal" {
    const alloc = testing.allocator;
    const src =
        \\export function f() {
        \\  let x: number
        \\  return { a: 1, b: x }
        \\}
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        \\export function f() {
        \\  let x
        \\  return { a: 1, b: x }
        \\}
    , out);
}

test "ASI: multiline union type followed by return" {
    const alloc = testing.allocator;
    const src =
        \\export function f() {
        \\  let x:
        \\    | string
        \\    | number
        \\    | undefined
        \\
        \\  return function () { return x }
        \\}
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        \\export function f() {
        \\  let x
        \\
        \\  return function () { return x }
        \\}
    , out);
}

test "ternary with parenthesized consequent keeps colon branch" {
    const alloc = testing.allocator;
    const src = "export const x = cond ? (a + b) : c;";
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);
    try testing.expectEqualStrings(src, out);
}

test "type alias without semicolon does not swallow next statement" {
    const alloc = testing.allocator;
    const src =
        \\type Foo = string | undefined
        \\export const x: Foo = "hi"
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);
    try testing.expectEqualStrings("\nexport const x = \"hi\"", out);
}

test "labeled statement at top level is preserved" {
    const alloc = testing.allocator;
    const src = "loop: while (true) { break loop; }";
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);
    try testing.expectEqualStrings(src, out);
}

test "arrow function with return type bails out to AST pipeline" {
    const alloc = testing.allocator;
    const src = "export const f = (x: number): string => x.toString();";
    const out = try fast_strip.tryFastTsStrip(src, alloc);
    if (out) |buf| {
        alloc.free(buf);
        return error.ExpectedFallback;
    }
}

test "multiline arrow function with typed params and defaults strips annotations" {
    const alloc = testing.allocator;
    const src =
        \\export function makeFn(cfg = {}) {
        \\  const ctx = init(cfg)
        \\
        \\  const run = (
        \\    a: Kind,
        \\    b: string,
        \\    c: Record<string, unknown> = {}
        \\  ) => {
        \\    return { a, b, c, ctx }
        \\  }
        \\}
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        \\export function makeFn(cfg = {}) {
        \\  const ctx = init(cfg)
        \\
        \\  const run = (
        \\    a,
        \\    b,
        \\    c = {}
        \\  ) => {
        \\    return { a, b, c, ctx }
        \\  }
        \\}
    , out);
}

test "single-line arrow function strips typed and optional params while keeping default object keys" {
    const alloc = testing.allocator;
    const src = "const fn = (a: string, b?: number, opts: Options = { x: 1 }) => ({ a, b, opts })";
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        "const fn = (a, b, opts = { x: 1 }) => ({ a, b, opts })",
        out,
    );
}

test "class methods named set and get with return types strip annotations in fast path" {
    const alloc = testing.allocator;
    const src =
        \\class MapLike {
        \\  set(k: string, v: unknown): this {
        \\    return this
        \\  }
        \\  get(k: string): unknown {
        \\    return k
        \\  }
        \\  get size(): number {
        \\    return 0
        \\  }
        \\  set size(v: number) {}
        \\}
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expect(std.mem.indexOf(u8, out, ": string") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": unknown") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": this") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": number") == null);
    try testing.expect(std.mem.indexOf(u8, out, "set(k, v)") != null);
    try testing.expect(std.mem.indexOf(u8, out, "get(k)") != null);
    try testing.expect(std.mem.indexOf(u8, out, "get size()") != null);
    try testing.expect(std.mem.indexOf(u8, out, "set size(v)") != null);
}

test "nested callbacks strip typed params at every level" {
    const alloc = testing.allocator;
    const src =
        \\d("a", (x: number) => {
        \\  d((1 + 2), (y: string, z?: number) => {
        \\    d(((w: number) => w)(3), g(h(x)))
        \\  });
        \\  d((v: number) => v);
        \\});
        \\d((u: number) => u);
    ;
    const out = (try fast_strip.tryFastTsStrip(src, alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);

    try testing.expectEqualStrings(
        \\d("a", (x) => {
        \\  d((1 + 2), (y, z) => {
        \\    d(((w) => w)(3), g(h(x)))
        \\  });
        \\  d((v) => v);
        \\});
        \\d((u) => u);
    , out);
}

test "typed arrow params after JSX text that does not lex as JS are stripped" {
    const alloc = testing.allocator;
    const src = "f(<p>don't</p>, (x: number) => g((y: number) => y));";
    const out = (try fast_strip.tryFastTsxStrip(src, true, "react", alloc)) orelse return error.ExpectedFastPath;
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "(x) => g((y) => y));") != null);
}
