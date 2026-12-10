const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const myzql = @import("myzql");
const Conn = myzql.conn.Conn;
const OkPacket = myzql.protocol.generic_response.OkPacket;
const ResultSet = myzql.result.ResultSet;
const PreparedStatement = myzql.result.PreparedStatement;
const BinaryResultRow = myzql.result.BinaryResultRow;

pub const SettingList = std.ArrayList(Setting);
pub const SettingHashMap = std.StringHashMap([]const u8);

pub const Setting = struct {
    name: []const u8 = "",
    value: []const u8 = "",
    remark: []const u8 = "",
};

pub const ResultCount = struct {
    n: u64 = 0,
};

pub fn getList(_: Allocator, io: Io, conn: *Conn) !ResultSet(BinaryResultRow) {
    const query =
        \\SELECT name, value, remark
        \\FROM say_setting
    ;

    const query_res = try conn.execute(io, query, .{});
    const rows = try query_res.expect(.rows);

    return rows;
}

pub fn getCount(_: Allocator, io: Io, conn: *Conn) !u64 {
    const query =
        \\SELECT count(name) as n
        \\FROM say_setting
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var resultCount: ResultCount = undefined;
        try val.scan(&resultCount);

        return resultCount.n;
    }

    return 0;
}

pub fn getInfoByName(_: Allocator, io: Io, conn: *Conn, name: []const u8) !Setting {
    const query =
        \\SELECT name, value, remark
        \\FROM say_setting
        \\WHERE name = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{name});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var setting: Setting = undefined;
        try val.scan(&setting);

        return setting;
    }

    return .{};
}

pub fn updateInfo(_: Allocator, io: Io, conn: *Conn, name: []const u8, value: []const u8) !bool {
    const query =
        \\UPDATE say_setting
        \\SET value = ?
        \\WHERE name = ?
    ;

    const exe_res = try conn.execute(io, query, .{ value, name });

    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;
    if (affected_rows == 0) {
        return false;
    }

    return true;
}
