const std = @import("std");
const httpz = @import("httpz");

const say = @import("say");
const config = say.global.config;
const views = say.views;
const auth = say.utils.auth;
const http = say.utils.http;
const captchas = say.utils.captcha;
const App = say.global.App;

const admin_model = say.app.model.admin;

pub fn captcha(app: *App, req: *httpz.Request, res: *httpz.Response) !void {
    _ = req;

    const random = (std.Random.IoSource{
        .io = app.io,
    }).interface();

    const result = try captchas.Captcha.create(res.arena, random, 4, 200, 90);

    const code_encoded = auth.encrypt(res.arena, result.code, config.auth.key, config.auth.iv) catch {
        res.status = 200;
        res.header("content-type", "text/html");
        res.body = "";
        return;
    };

    try http.setCookie(res, "captcha_id", code_encoded);

    res.status = 200;
    res.header("content-type", "image/png");
    res.body = result.data;
}

pub fn login(app: *App, req: *httpz.Request, res: *httpz.Response) !void {
    var cookies = req.cookies();
    const login_data = cookies.get("admin_login") orelse "";
    if (login_data.len > 0) {
        const login_username = auth.decrypt(res.arena, login_data, config.auth.key, config.auth.iv) catch "";
        if (login_username.len > 0) {
            res.status = 303;
            res.header("Location", "/admin/index");
            return;
        } else {
            try http.delCookie(res, "admin_login");
        }
    }

    const data = try views.datas(res.arena, .{});
    try views.view(app, res, "admin/auth/login", data);
}

pub fn loginSave(app: *App, req: *httpz.Request, res: *httpz.Response) !void {
    var cookies = req.cookies();
    const login_data = cookies.get("admin_login") orelse "";

    const login_username = auth.decrypt(res.arena, login_data, config.auth.key, config.auth.iv) catch "";
    if (login_username.len > 0) {
        try res.json(.{
            .code = 1,
            .msg = "你已经登录了",
        }, .{});
    }

    const captcha_id_data = cookies.get("captcha_id") orelse "";

    const captcha_id = auth.decrypt(res.arena, captcha_id_data, config.auth.key, config.auth.iv) catch "";
    if (captcha_id.len == 0) {
        try res.json(.{
            .code = 1,
            .msg = "验证码错误",
        }, .{});
        return;
    }

    const fd = try req.formData();

    const username = fd.get("username") orelse "";
    const password = fd.get("password") orelse "";
    const fd_captcha = fd.get("captcha") orelse "";

    if (username.len == 0 or password.len == 0) {
        try res.json(.{
            .code = 1,
            .msg = "账号或者密码不能为空",
        }, .{});
        return;
    }

    if (!captchas.Captcha.verify(captcha_id, fd_captcha)) {
        try res.json(.{
            .code = 1,
            .msg = "验证码错误",
        }, .{});
        return;
    }

    const admin_info = admin_model.getInfoByUsername(res.arena, app.io, app.db, username) catch {
        try res.json(.{
            .code = 1,
            .msg = "账号或者密码错误",
        }, .{});
        return;
    };
    if (admin_info.id == 0) {
        try res.json(.{
            .code = 1,
            .msg = "账号或者密码错误",
        }, .{});
        return;
    }

    if (!auth.checkPasswordHash(password, admin_info.password)) {
        try res.json(.{
            .code = 1,
            .msg = "账号或者密码错误",
        }, .{});
        return;
    }

    const username_encoded = auth.encrypt(res.arena, admin_info.username, config.auth.key, config.auth.iv) catch {
        try res.json(.{
            .code = 1,
            .msg = "账号或者密码错误",
        }, .{});
        return;
    };

    try http.setCookie(res, "admin_login", username_encoded);

    try res.json(.{
        .code = 0,
        .msg = "登录成功",
    }, .{});
}

pub fn logout(app: *App, req: *httpz.Request, res: *httpz.Response) !void {
    _ = app;

    var cookies = req.cookies();
    const login_data = cookies.get("admin_login") orelse "";

    const login_username = auth.decrypt(res.arena, login_data, config.auth.key, config.auth.iv) catch "";
    if (login_username.len > 0) {
        try http.delCookie(res, "admin_login");
    }

    res.status = 303;
    res.header("Location", "/admin/auth/login");
}
