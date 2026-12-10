const std = @import("std");
const Io = std.Io;
const Allocator = std.mem.Allocator;

const myzql = @import("myzql");
const Conn = myzql.conn.Conn;
const OkPacket = myzql.protocol.generic_response.OkPacket;
const ResultSet = myzql.result.ResultSet;
const PreparedStatement = myzql.result.PreparedStatement;
const BinaryResultRow = myzql.result.BinaryResultRow;

pub const Topic = struct {
    id: u32 = 0,
    user_id: u32 = 0,
    title: []const u8 = "",
    content: []const u8 = "",
    views: u64 = 0,
    status: u16 = 0,
    add_time: u32 = 0,
    add_ip: []const u8 = "",
};

pub const TopicUser = struct {
    id: u32 = 0,
    user_id: u32 = 0,
    title: []const u8 = "",
    content: []const u8 = "",
    views: u64 = 0,
    status: u16 = 0,
    add_time: u32 = 0,
    add_ip: []const u8 = "",

    username: ?[]const u8 = "",
    user_sign: ?[]const u8 = "",
};

pub const QueryWhere = struct {
    offset: u32 = 0,
    limit: u32 = 10,
    keywords: []const u8 = "",
    status: ?u16 = null,
    order: []const u8 = "t.id ASC",
};

pub const ResultCount = struct {
    n: u64 = 0,
};

pub fn getList(alloc: Allocator, io: Io, conn: *Conn, where: QueryWhere) !ResultSet(BinaryResultRow) {
    if (where.status) |status| {
        const query =
            \\SELECT t.*, u.username, u.sign as user_sign
            \\FROM say_topic t
            \\LEFT JOIN say_user u ON u.id = t.user_id
            \\WHERE t.title LIKE ? AND t.status = ?
            \\ORDER BY ?
            \\LIMIT ?, ?
        ;

        const new_keywords = try alloc.print("%{s}%", .{where.keywords});
        const params = .{ new_keywords, status, where.order, where.offset, where.limit };

        const query_res = try conn.execute(io, query, params);
        const rows = try query_res.expect(.rows);

        return rows;
    }

    const query =
        \\SELECT t.*, u.username, u.sign as user_sign
        \\FROM say_topic t
        \\LEFT JOIN say_user u ON u.id = t.user_id
        \\WHERE t.title LIKE ?
        \\ORDER BY ?
        \\LIMIT ?, ?
    ;

    const new_keywords = try alloc.print("%{s}%", .{where.keywords});
    const params = .{ new_keywords, where.order, where.offset, where.limit };

    const query_res = try conn.execute(io, query, params);
    const rows = try query_res.expect(.rows);

    return rows;
}

pub fn getNewList(alloc: Allocator, io: Io, conn: *Conn, where: QueryWhere) !ResultSet(BinaryResultRow) {
    const query =
        \\SELECT t.*, u.username, u.sign as user_sign
        \\FROM say_topic t
        \\LEFT JOIN say_user u ON u.id = t.user_id
        \\WHERE t.title LIKE ? AND t.status = ?
        \\ORDER BY t.id DESC
        \\LIMIT ?, ?
    ;

    var status: u16 = 1;
    if (where.status) |s| {
        status = s;
    }

    const new_keywords = try alloc.print("%{s}%", .{where.keywords});
    const params = .{ new_keywords, status, where.offset, where.limit };

    const query_res = try conn.execute(io, query, params);
    const rows = try query_res.expect(.rows);

    return rows;
}

pub fn getCount(alloc: Allocator, io: Io, conn: *Conn, where: QueryWhere) !u64 {
    if (where.status) |status| {
        const query =
            \\SELECT count(id) as n
            \\FROM say_topic
            \\WHERE title LIKE ? AND status = ?
            \\LIMIT 1
        ;

        const new_keywords = try alloc.print("%{s}%", .{where.keywords});
        const params = .{ new_keywords, status };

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
        \\FROM say_topic
        \\WHERE title LIKE ?
        \\LIMIT 1
    ;

    const new_keywords = try alloc.print("%{s}%", .{where.keywords});
    const params = .{new_keywords};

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

pub fn getInfoById(_: Allocator, io: Io, conn: *Conn, id: u32) !TopicUser {
    const query =
        \\SELECT t.*, u.username, u.sign as user_sign
        \\FROM say_topic t
        \\LEFT JOIN say_user u ON u.id = t.user_id
        \\WHERE t.id = ?
        \\LIMIT 1
    ;

    const query_res = try conn.execute(io, query, .{id});
    const rows = try query_res.expect(.rows);

    const first_info = try rows.first(io);
    if (first_info) |val| {
        var topic: TopicUser = undefined;
        try val.scan(&topic);

        return topic;
    }

    return .{};
}

pub fn updateInfoById(_: Allocator, io: Io, conn: *Conn, id: u32, topic: Topic) !bool {
    const query =
        \\UPDATE say_topic
        \\SET user_id = ?, title = ?, content = ?, views = ?, status = ?, add_time = ?, add_ip = ?
        \\WHERE id = ?
    ;

    const exe_res = try conn.execute(io, query, .{
        topic.user_id,
        topic.title,
        topic.content,
        topic.views,
        topic.status,
        topic.add_time,
        topic.add_ip,

        id,
    });

    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;
    if (affected_rows == 0) {
        return false;
    }

    return true;
}

pub fn addInfo(_: Allocator, io: Io, conn: *Conn, topic: Topic) !bool {
    const query =
        \\INSERT INTO say_topic
        \\(user_id, title, content, views, status, add_time, add_ip)
        \\VALUES (?, ?, ?, ?, ?, ?, ?)
    ;

    const params = .{
        topic.user_id,
        topic.title,
        topic.content,
        topic.views,
        topic.status,
        topic.add_time,
        topic.add_ip,
    };

    const exe_res = try conn.execute(io, query, params);
    const ok: OkPacket = try exe_res.expect(.ok);
    const affected_rows: u64 = ok.affected_rows;

    if (affected_rows > 0) {
        return true;
    }

    return false;
}

pub fn deleteInfo(_: Allocator, io: Io, conn: *Conn, id: u32) !bool {
    const query =
        \\DELETE FROM say_topic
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
