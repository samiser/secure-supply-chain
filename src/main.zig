const std = @import("std");
const net = std.net;
const posix = std.posix;

const port = 8080;

pub fn main() !void {
    const address = net.Address.initIp4(.{ 0, 0, 0, 0 }, port);
    var server = try address.listen(.{ .reuse_address = true });
    defer server.deinit();

    std.debug.print("Listening on http://0.0.0.0:{d}\n", .{port});

    while (true) {
        var conn = server.accept() catch |err| {
            std.debug.print("Accept error: {}\n", .{err});
            continue;
        };
        defer conn.stream.close();

        handleRequest(conn.stream, conn.address) catch |err| {
            std.debug.print("Request error: {}\n", .{err});
        };
    }
}

fn handleRequest(stream: net.Stream, client_addr: net.Address) !void {
    var read_buf: [4096]u8 = undefined;
    var write_buf: [4096]u8 = undefined;
    var reader = stream.reader(&read_buf);
    var writer = stream.writer(&write_buf);
    var http = std.http.Server.init(reader.interface(), &writer.interface);

    var head = try http.receiveHead();

    var body_buf: [4096]u8 = undefined;
    var fbs = std.io.fixedBufferStream(&body_buf);
    const w = fbs.writer();

    var hostname_buf: [posix.HOST_NAME_MAX]u8 = undefined;
    const hostname = posix.gethostname(&hostname_buf) catch "unknown";

    try w.print("Hostname: {s}\n", .{hostname});
    try writeAddr(w, client_addr);
    try w.print("Method: {s}\n", .{@tagName(head.head.method)});
    try w.print("Path: {s}\n", .{head.head.target});
    try w.print("Version: HTTP/1.1\n\nHeaders:\n", .{});

    var it = head.iterateHeaders();
    while (it.next()) |header| {
        try w.print("  {s}: {s}\n", .{ header.name, header.value });
    }

    const body = fbs.getWritten();

    try head.respond(body, .{
        .extra_headers = &.{
            .{ .name = "Content-Type", .value = "text/plain" },
        },
    });
}

fn writeAddr(w: anytype, addr: net.Address) !void {
    const a = addr.in.sa.addr;
    const p = std.mem.bigToNative(u16, addr.in.sa.port);
    try w.print("Client: {d}.{d}.{d}.{d}:{d}\n", .{
        @as(u8, @truncate(a)),
        @as(u8, @truncate(a >> 8)),
        @as(u8, @truncate(a >> 16)),
        @as(u8, @truncate(a >> 24)),
        p,
    });
}
