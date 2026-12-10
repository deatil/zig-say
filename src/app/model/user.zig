const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const myzql = @import("myzql");
const Conn = myzql.conn.Conn;
const OkPacket = myzql.protocol.generic_response.OkPacket;
const ResultSet = myzql.result.ResultSet;
const PreparedStatement = myzql.result.PreparedStatement;
const BinaryResultRow = myzql.result.BinaryResultRow;

pub const User = struct {
    id: u32 = 0,
    username: []const u8 = "",
    cookie: []const u8 = "",
    sign: []const u8 = "",
    status: u16 = 0,
    add_time: u32 = 0,
    add_ip: []const u8 = "",
};

pub const QueryWhere = struct {
    offset: u32 = 0,
    limit: u32 = 10,
    keywords: []const u8 = "",
    status: ?u16 = null,
    order: []const u8 = "id ASC",
};

pub const ResultCount = struct {
    n: u64 = 0,
};

pub fn getList(alloc: Allocator, io: Io, conn: *Conn, where: QueryWhere) !ResultSet(BinaryResultRow) {
    if (where.status) |status| {
        const query =
            \\SELECT id, username, cookie, sign, status, add_time, add_ip
            \\FROM say_user
            \\WHERE (username LIKE ? OR cookie LIKE ?) AND status = ?
            \\ORDER BY ?
            \\LIMIT ?, ?
        ;

        const new_keywords = try alloc.print("%{s}%", .{where.keywords});
        const params = .{ new_keywords, new_keywords, status, where.order, where.offset, where.limit };

        const query_res = try conn.execute(io, query, params);
        const rows = try query_res.expect(.rows);

        return rows;
    }

    const query =
        \\SELECT id, username, cookie, sign, status, add_time, add_ip
        \\FROM say_user
        \\WHERE (username LIKE ? OR cookie LIKE ?)
        \\ORDER BY ?
        \\LIMIT ?, ?
    ;

    const new_keywords = try alloc.print("%{s}%", .{where.keywords});
    const params = .{ new_keywords, new_keywords, where.order, where.offset, where.limit };

    const query_res = try conn.execute(io, query, params);
    const rows = try query_res.expect(.rows);

    return rows;
}

pub fn getCount(alloc: Allocator, io: Io, conn: *Conn, where: QueryWhere) !u64 {
    if (where.status) |status| {
        const query =
            \\SELECT count(id) as n
            \\FROM say_user
            \\WHERE (username LIKE ? OR cookie LIKE ?) AND status = ?
            \\LIMIT 1
        ;

        const new_keywords = try alloc.print("%{s}%", .{where.keywords});
        const params = .{ new_keywords, new_keywords, status };

        const query_res = try conn.execute(io, query, params);
        const rows = try query_res.expect(.rows);

        const first_info = try rows.first(io);
        if (first_info) |val| {
            var resultCount: ResultCount = undefined;
            try val.scan(&resultCount);

            return resultCount.n;
        }

        return 0;
    }

    const query =
        \\SELECT count(id) as n
        \\FROM say_user
        \\WHERE (username LIKE ? OR cookie LIKE ?)
        \\LIMIT 1
    ;

    const new_keywords = try alloc.print("%{s}%", .{where.keywords});
    const params = .{ new_keywords, new_keywords };

    const query_res = try conn.execute(io, query, params);
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var resultCount: ResultCount = undefined;
        try val.scan(&resultCount);

        return resultCount.n;
    }

    return 0;
}

pub fn getInfoByCookie(_: Allocator, io: Io, conn: *Conn, cookie: []const u8) !User {
    const query =
        \\SELECT id, username, cookie, sign, status, add_time, add_ip
        \\FROM say_user
        \\WHERE cookie = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{cookie});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var user: User = undefined;
        try val.scan(&user);

        return user;
    }

    return .{};
}

pub fn getInfoById(_: Allocator, io: Io, conn: *Conn, id: u32) !User {
    const query =
        \\SELECT id, username, cookie, sign, status, add_time, add_ip
        \\FROM say_user
        \\WHERE id = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{id});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var user: User = undefined;
        try val.scan(&user);

        return user;
    }

    return .{};
}

pub fn updateInfoById(_: Allocator, io: Io, conn: *Conn, id: u32, user: User) !bool {
    const query =
        \\UPDATE say_user
        \\SET username = ?, cookie = ?, sign = ?, status = ?, add_time = ?, add_ip = ?
        \\WHERE id = ?
    ;

    const exe_res = try conn.execute(io, query, .{
        user.username,
        user.cookie,
        user.sign,
        user.status,
        user.add_time,
        user.add_ip,

        id,
    });

    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;
    if (affected_rows == 0) {
        return false;
    }

    return true;
}

pub fn addInfo(_: Allocator, io: Io, conn: *Conn, user: User) !bool {
    const query =
        \\INSERT INTO say_user
        \\(username, cookie, sign, status, add_time, add_ip)
        \\VALUES (?, ?, ?, ?, ?, ?)
    ;

    const params = .{
        user.username,
        user.cookie,
        user.sign,
        user.status,
        user.add_time,
        user.add_ip,
    };

    const exe_res = try conn.execute(io, query, params);
    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;

    if (affected_rows > 0) {
        return true;
    }

    return false;
}

pub fn deleteUser(_: Allocator, io: Io, conn: *Conn, id: u32) !bool {
    const query =
        \\DELETE FROM say_user
        \\WHERE id = ?
    ;

    const param = .{id};
    const exe_res = try conn.execute(io, query, param);

    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;
    if (affected_rows > 0) {
        return true;
    }

    return false;
}
