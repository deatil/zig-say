const std = @import("std");
const Random = std.Random;
const Allocator = std.mem.Allocator;

const zigimg = @import("zigimg");

// pub const code_len = 6;
// pub const width = 240;
// pub const height = 90;
// 
// const result = try Captcha.create(alloc, random, 6, 240, 90);
// defer alloc.free(result.data_url);
// 
// std.debug.print(
//    "ca：{s}\nData URL：{s}\n",
//    .{ result.code, result.data_url },
// );
//
// std.debug.print(
//    "veri：{}\n",
//    .{Captcha.verify(&result.code, "A2B3C4")},
//);
pub const Captcha = struct {
    pub const charset = "ABCDEFGHJKLMNPQRSTUVWXYZ23456789";

    const scale = 6;

    const glyph = std.StaticStringMap([7]u5).initComptime(.{
        .{ "A", .{ 14, 17, 17, 31, 17, 17, 17 } },
        .{ "B", .{ 30, 17, 17, 30, 17, 17, 30 } },
        .{ "C", .{ 14, 17, 16, 16, 16, 17, 14 } },
        .{ "D", .{ 30, 17, 17, 17, 17, 17, 30 } },
        .{ "E", .{ 31, 16, 16, 30, 16, 16, 31 } },
        .{ "F", .{ 31, 16, 16, 30, 16, 16, 16 } },
        .{ "G", .{ 14, 17, 16, 23, 17, 17, 14 } },
        .{ "H", .{ 17, 17, 17, 31, 17, 17, 17 } },
        .{ "J", .{ 7, 2, 2, 2, 18, 18, 12 } },
        .{ "K", .{ 17, 18, 20, 24, 20, 18, 17 } },
        .{ "L", .{ 16, 16, 16, 16, 16, 16, 31 } },
        .{ "M", .{ 17, 27, 21, 21, 17, 17, 17 } },
        .{ "N", .{ 17, 25, 21, 19, 17, 17, 17 } },
        .{ "P", .{ 30, 17, 17, 30, 16, 16, 16 } },
        .{ "Q", .{ 14, 17, 17, 17, 21, 18, 13 } },
        .{ "R", .{ 30, 17, 17, 30, 20, 18, 17 } },
        .{ "S", .{ 15, 16, 16, 14, 1, 1, 30 } },
        .{ "T", .{ 31, 4, 4, 4, 4, 4, 4 } },
        .{ "U", .{ 17, 17, 17, 17, 17, 17, 14 } },
        .{ "V", .{ 17, 17, 17, 17, 17, 10, 4 } },
        .{ "W", .{ 17, 17, 17, 21, 21, 21, 10 } },
        .{ "X", .{ 17, 17, 10, 4, 10, 17, 17 } },
        .{ "Y", .{ 17, 17, 10, 4, 4, 4, 4 } },
        .{ "Z", .{ 31, 1, 2, 4, 8, 16, 31 } },
        .{ "2", .{ 14, 17, 1, 2, 4, 8, 31 } },
        .{ "3", .{ 30, 1, 1, 14, 1, 1, 30 } },
        .{ "4", .{ 2, 6, 10, 18, 31, 2, 2 } },
        .{ "5", .{ 31, 16, 16, 30, 1, 1, 30 } },
        .{ "6", .{ 6, 8, 16, 30, 17, 17, 14 } },
        .{ "7", .{ 31, 1, 2, 4, 8, 8, 8 } },
        .{ "8", .{ 14, 17, 17, 14, 17, 17, 14 } },
        .{ "9", .{ 14, 17, 17, 15, 1, 2, 12 } },
    });

    pub fn putPixel(
        image: *zigimg.Image,
        x: usize,
        y: usize,
        color: zigimg.color.Rgba32,
    ) void {
        if (x >= image.width or y >= image.height) return;
        image.pixels.rgba32[y * image.width + x] = color;
    }

    pub fn drawGlyph(
        image: *zigimg.Image,
        ch: u8,
        x0: usize,
        y0: usize,
        color: zigimg.color.Rgba32,
    ) !void {
        var key: [1]u8 = undefined;
        key[0] = ch;

        const rows = glyph.get(key[0..]) orelse
            return error.UnsupportedCaptchaCharacter;

        for (rows, 0..) |row_bits, row| {
            for (0..5) |col| {
                const mask = @as(u8, 1) << @as(u3, @intCast(4 - col));
                if ((@as(u8, row_bits) & mask) == 0) continue;

                for (0..scale) |dy| {
                    for (0..scale) |dx| {
                        putPixel(
                            image,
                            x0 + col * scale + dx,
                            y0 + row * scale + dy,
                            color,
                        );
                    }
                }
            }
        }
    }

    pub fn randomCode(random: Random, out: []u8) void {
        for (out) |*ch| {
            const index = @as(usize, random.int(u32)) % charset.len;
            ch.* = charset[index];
        }
    }

    pub fn verify(expected: []const u8, received: []const u8) bool {
        if (expected.len != received.len) return false;

        var result: u8 = 0;
        for (expected, received) |left, right| {
            result |= left ^ right;
        }
        return result == 0;
    }

    pub fn create(
        alloc: Allocator, 
        random: Random,
        code_len: usize,
        width: usize,
        height: usize,
    ) !struct {
        code: []u8,
        data: []u8,
        data_url: []u8,
    } {
        var image = try zigimg.Image.create(alloc, width, height, .rgba32);
        defer image.deinit(alloc);

        const background = zigimg.color.Rgba32.from.rgba(248, 248, 255, 255);
        @memset(image.pixels.rgba32, background);

        // 随机噪点。
        for (0..500) |_| {
            const x = @as(usize, random.int(u32)) % width;
            const y = @as(usize, random.int(u32)) % height;
            const shade: u8 = 170 + random.int(u8) % 86;
            putPixel(
                &image,
                x,
                y,
                zigimg.color.Rgba32.from.rgba(shade, shade, shade, 255),
            );
        }

        var code = try alloc.alloc(u8, code_len);
        randomCode(random, code);

        for (code, 0..) |ch, i| {
            const color = zigimg.color.Rgba32.from.rgba(
                20 + random.int(u8) % 100,
                20 + random.int(u8) % 100,
                20 + random.int(u8) % 100,
                255,
            );

            try drawGlyph(&image, ch, 10 + i * 36, 18, color);
        }

        var png_buffer: [256 * 1024]u8 = undefined;
        const png = try image.writeToMemory(alloc, png_buffer[0..], .{ .png = .{} });

        const encoder = std.base64.standard.Encoder;
        const encoded_len = encoder.calcSize(png.len);

        const prefix = "data:image/png;base64,";
        const data_url = try alloc.alloc(u8, prefix.len + encoded_len);

        @memcpy(data_url[0..prefix.len], prefix);
        _ = encoder.encode(data_url[prefix.len..], png);

        return .{
            .code = code[0..],
            .data = png,
            .data_url = data_url,
        };
    }
};

