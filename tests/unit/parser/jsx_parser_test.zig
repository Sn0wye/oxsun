//! Tests for JSX and TSX parsing and lowering in the parser.
const std = @import("std");
const testing = std.testing;
const util = @import("../../util.zig");

fn renderTs(source: []const u8, alloc: std.mem.Allocator) ![]const u8 {
    var parsed = try util.parseTs(source, alloc);
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    return util.render(&parsed, alloc);
}

test "self-closing element followed by fragment keeps both statements" {
    const alloc = testing.allocator;
    const out = try renderTs("const a = <Comp x={1} />\nconst b = <><span>hi</span></>\n", alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "React.createElement(Comp") != null);
    try testing.expect(std.mem.indexOf(u8, out, "React.Fragment") != null);
    try testing.expect(std.mem.indexOf(u8, out, "\"span\"") != null);
}

test "jsx automatic runtime emits _jsx calls and runtime import" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const el = <div className=\"a\">{tpl}</div>\n", alloc, .{ .typescript = true, .jsx = true, .jsx_automatic = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "from \"react/jsx-runtime\"") != null);
    try testing.expect(std.mem.indexOf(u8, out, "_jsx(\"div\"") != null);
    try testing.expect(std.mem.indexOf(u8, out, "children: tpl") != null);
}

test "jsx custom factory is honored in classic mode" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const el = <div>{tpl}</div>\n", alloc, .{ .typescript = true, .jsx = true, .jsx_factory = "h" });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "h(\"div\"") != null);
}

test "empty JSX fragment parses in ts inputs but comparisons stay intact" {
    const alloc = testing.allocator;
    const out = try renderTs("const e = <>Hello</>;\nconst cmp = a < b > c;\nconst y = 1\n", alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "const cmp = a < b > c;") != null);
    try testing.expect(std.mem.indexOf(u8, out, "const y = 1;") != null);
}

test "nested JSX inside children container is transformed" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const x = <ul>{items.map((c) => (<li key={c}>{c}</li>))}</ul>;\n", alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "<li") == null);
    try testing.expect(std.mem.indexOf(u8, out, "createElement(\"li\"") != null);
}

test "non-null assertions in JSX attribute expressions are stripped" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const x = <meta content={c.a!.b} title={!flag} other={a !== b} />;\n", alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "c.a.b") != null);
    try testing.expect(std.mem.indexOf(u8, out, "!flag") != null);
    try testing.expect(std.mem.indexOf(u8, out, "a !== b") != null);
}

test "casts, satisfies and generic calls in JSX expressions are cleaned" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const a = <div className={foo as string} data={y as const} style={s satisfies CSSProperties} />;\nconst b = <div>{val as number}{foo<T>(1)}{a < b ? 1 : 2}</div>;\n", alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "as string") == null);
    try testing.expect(std.mem.indexOf(u8, out, "as const") == null);
    try testing.expect(std.mem.indexOf(u8, out, "satisfies") == null);
    try testing.expect(std.mem.indexOf(u8, out, "foo(1)") != null);
    try testing.expect(std.mem.indexOf(u8, out, "a < b ? 1 : 2") != null);
}

test "chained casts and arrow annotations in JSX expressions are cleaned" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const a = <div>{(v as unknown as string)}{items.map((c): string => c.name)}{items.map((c: Item) => c.name)}</div>;\n", alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "as unknown") == null);
    try testing.expect(std.mem.indexOf(u8, out, "as string") == null);
    try testing.expect(std.mem.indexOf(u8, out, "React.createElement(\"div\", null, v,") != null);
    try testing.expect(std.mem.indexOf(u8, out, ": string") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": Item") == null);
}

test "JSX tags starting with keywords parse" {
    const alloc = testing.allocator;
    var parsed = try util.parse("const x = <this._tagName>Hello</this._tagName>;\n", alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "this._tagName") != null);
}

test "jsx automatic runtime extracts key as third arg and quotes namespaced tags" {
    const alloc = testing.allocator;
    var parsed = try util.parse(
        "const a = <li key={id} className=\"x\">hi</li>;\nconst b = <svg:path d=\"M0\" />;\nconst c = <Foo>{...items}</Foo>;\n",
        alloc,
        .{ .typescript = true, .jsx = true, .jsx_automatic = true },
    );
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "_jsx(\"li\",") != null);
    try testing.expect(std.mem.indexOf(u8, out, "key:") == null);
    try testing.expect(std.mem.indexOf(u8, out, "}, id)") != null);
    try testing.expect(std.mem.indexOf(u8, out, "\"svg:path\"") != null);
    try testing.expect(std.mem.indexOf(u8, out, "...items") != null);
}

test "generic JSX tags strip type args" {
    const alloc = testing.allocator;
    var jsx_parsed = try util.parse("const x = <MyComp<Prop> a={10} b=\"hi\" />;\n", alloc, .{ .typescript = true, .jsx = true });
    defer jsx_parsed.deinit();
    try testing.expect(!jsx_parsed.diags.hasErrors());
    const jsx_out = try util.render(&jsx_parsed, alloc);
    defer alloc.free(jsx_out);
    try testing.expect(std.mem.indexOf(u8, jsx_out, "Prop") == null);
    try testing.expect(std.mem.indexOf(u8, jsx_out, "React.createElement(MyComp,") != null);
}

test "jsx automatic dev runtime emits _jsxDEV with source location metadata" {
    const alloc = testing.allocator;
    var parsed = try util.parse(
        "const el = <div key={k}><span>a</span><span>b</span></div>;\n",
        alloc,
        .{ .typescript = true, .jsx = true, .jsx_automatic = true, .jsx_dev = true },
    );
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "react/jsx-dev-runtime") != null);
    try testing.expect(std.mem.indexOf(u8, out, "_jsxDEV(\"div\",") != null);
    try testing.expect(std.mem.indexOf(u8, out, "fileName:") != null);
    try testing.expect(std.mem.indexOf(u8, out, "lineNumber:") != null);
    try testing.expect(std.mem.indexOf(u8, out, "columnNumber:") != null);
}

test "jsx expression containers use real AST parser for complex TS expressions" {
    const alloc = testing.allocator;
    var parsed = try util.parse(
        \\const el = <div title='hi' data-v={fn<Record<string, number>>((x: Foo): Bar => { const y: number = x.n as number; return y!; })} extra={new Map<string, number>()}>{/* comment */}{"brace } in string"}{((a as A) satisfies B)}</div>;
    , alloc, .{ .typescript = true, .jsx = true });
    defer parsed.deinit();
    try testing.expect(!parsed.diags.hasErrors());
    const out = try util.render(&parsed, alloc);
    defer alloc.free(out);
    try testing.expect(std.mem.indexOf(u8, out, "Record<") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": Foo") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": Bar") == null);
    try testing.expect(std.mem.indexOf(u8, out, ": number") == null);
    try testing.expect(std.mem.indexOf(u8, out, "as number") == null);
    try testing.expect(std.mem.indexOf(u8, out, "Map<") == null);
    try testing.expect(std.mem.indexOf(u8, out, "as A") == null);
    try testing.expect(std.mem.indexOf(u8, out, "satisfies B") == null);
    try testing.expect(std.mem.indexOf(u8, out, "comment") == null);
    try testing.expect(std.mem.indexOf(u8, out, "\"brace } in string\"") != null);
    try testing.expect(std.mem.indexOf(u8, out, "new Map()") != null);
}
