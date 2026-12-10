const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const myzql = @import("myzql");
const Conn = myzql.conn.Conn;
const OkPacket = myzql.protocol.generic_response.OkPacket;
const ResultSet = myzql.result.ResultSet;
const PreparedStatement = myzql.result.PreparedStatement;
const BinaryResultRow = myzql.result.BinaryResultRow;

pub const Admin = struct {
    id: u32 = 0,
    username: []const u8 = "",
    password: []const u8 = "",
    add_time: u32 = 0,
};

pub fn getInfoByUsername(_: Allocator, io: Io, conn: *Conn, username: []const u8) !Admin {
    const query =
        \\SELECT id, username, password, add_time
        \\FROM say_admin
        \\WHERE username = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{username});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var admin: Admin = undefined;
        try val.scan(&admin);

        return admin;
    }

    return .{};
}

pub fn getInfoById(_: Allocator, io: Io, conn: *Conn, id: u32) !Admin {
    const query =
        \\SELECT id, username, password, add_time
        \\FROM say_admin
        \\WHERE id = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{id});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var admin: Admin = undefined;
        try val.scan(&admin);

        return admin;
    }

    return .{};
}

pub fn updatePassword(alloc: Allocator, io: Io, conn: *Conn, id: u32, password: []const u8) !bool {
    _ = alloc;

    const query =
        \\UPDATE say_admin
        \\SET password = ?
        \\WHERE id = ?
    ;

    const exe_res = try conn.execute(io, query, .{ password, id });

    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;
    if (affected_rows == 0) {
        return false;
    }

    return true;
}
