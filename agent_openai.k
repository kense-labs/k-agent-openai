namespace agent_openai;
import std;
import os;
import net;
import json;
import .internal.val;
struct Entry { status: i64 = 0, events: i64 = 0, tool: bool = false, }
root struct Client { requests: i64 = 0, tools: i64 = 0, count: i64 = 0, log: Entry[128] = [Entry { .. }; 128], }
fn openai_diagnostic(rc: i64) -> const u8[:] {
    let msg = ["ok", "invalid request", "budget exhausted", "transport failed", "invalid stream", "tool failed", "HTTP error"];
    if rc < 0 || rc >= msg.len { return "unknown"; } return msg[rc];
}
fn decode_body(buf: const u8[:], body: u8[>..]&) -> i64 {
    let end = find(buf, "\r\n\r\n"); if end < 0 || end > 16384 { return 4; }
    let headers = split(buf[0..end], "\r\n");
    if !starts_with(headers[0], "HTTP/1.1 200 ") { return 6; }
    var size = -1; var chunked = false;
    for i in 1..headers.len {
        let key, v, ok = split_once(headers[i], 58); if !ok { return 4; }
        var lower = str(""); lower.append(key); to_lower(lower);
        if lower[..] == "content-length" { if size >= 0 { return 4; } let n, valid = parse_int(trim(v)); if !valid || n < 0 { return 4; } size = n; }
        if lower[..] == "transfer-encoding" { if chunked || trim(v) != "chunked" { return 4; } chunked = true; }
    }
    var at = end + 4;
    if !chunked { if size >= 0 && size != buf.len - at { return 4; } body.append(buf[at..]); return 0; }
    if size >= 0 { return 4; }
    loop {
        let stop = find(buf[at..], "\r\n"); if stop < 1 || stop > 8 { return 4; }
        var n = 0; for c in buf[at..at + stop] {
            n *= 16; if c >= 48 && c <= 57 { n += c - 48; } else if c >= 97 && c <= 102 { n += c - 87; } else if c >= 65 && c <= 70 { n += c - 55; } else { return 4; }
        }
        at += stop + 2; if n > buf.len - at - 2 || buf[at + n..at + n + 2] != "\r\n" { return 4; }
        if n == 0 { return if at + 2 == buf.len { 0 } else { 4 }; }
        body.append(buf[at..at + n]); at += n + 2;
    }
}
fn events<Tool>(body: const u8[:], tools: i64&, entry: Entry&, out: u8[>..]&) -> i64 {
    var text = str(""); var name = str(""); var args = str(""); var done = false; var call = false;
    for line in split(body, 10) {
        let row = trim(line); if row.len == 0 || row[0] == 58 { continue; }
        if done || !starts_with(row, "data:") || entry.events >= 256 { return 4; }
        let data = trim(row[5..]); if data == "[DONE]" { done = true; continue; }
        var p = val::Pool { .. }; let obj, err = val::parse_json(p, data); if obj < 0 || err.len > 0 { return 4; }
        let choices = val::obj_get(p, obj, "choices"); if val::arr_len(p, choices) != 1 { return 4; }
        let delta = val::obj_get(p, val::arr_get(p, choices, 0), "delta");
        if delta < 0 || p.vals[delta].kind != val::KIND_OBJ { return 4; }
        text.append(val::obj_get_str(p, delta, "content")); entry.events += 1;
        let calls = val::obj_get(p, delta, "tool_calls");
        if calls >= 0 {
            if val::arr_len(p, calls) != 1 { return 4; } let item = val::arr_get(p, calls, 0);
            if val::obj_get_int(p, item, "index", 0) != 0 { return 4; }
            let function = val::obj_get(p, item, "function"); if function < 0 { return 4; }
            call = true; name.append(val::obj_get_str(p, function, "name")); args.append(val::obj_get_str(p, function, "arguments"));
        }
    }
    if !done || entry.events == 0 { return 4; }
    if call {
        if name.len == 0 { return 4; } if tools <= 0 { return 2; }
        var checked = val::Pool { .. }; let parsed, problem = val::parse_json(checked, args); if parsed < 0 || problem.len > 0 || checked.vals[parsed].kind != val::KIND_OBJ { return 4; }
        tools -= 1; entry.tool = true; if !Tool(name[..], args[..]) { return 5; }
    }
    out.append(text); return 0;
}
fn exchange<Tool>(port: i64, model: const u8[:], prompt: const u8[:], tools: i64&, entry: Entry&, out: u8[>..]&) -> i64 {
    var m = str(""); var t = str(""); json::format_string(m, model); json::format_string(t, prompt);
    let body = str("{\"model\":", m, ",\"stream\":true,\"messages\":[{\"role\":\"user\",\"content\":", t, "}]}");
    let req = str("POST /v1/chat/completions HTTP/1.1\r\nHost: 127.0.0.1:", port, "\r\nConnection: close\r\nContent-Type: application/json\r\nContent-Length: ", body.len, "\r\n\r\n", body);
    let fd = net::connect_tcp("127.0.0.1", port as i32, 3000); if fd <= 0 { return 3; } defer net::close(fd);
    if !net::set_timeout(fd, 3000, 3000) || !net::write_all(fd, req) { return 3; }
    let start = clock_ns(); var buf = str("");
    loop {
        if clock_ns() - start > 5000000000 || buf.len > 1048576 { return 3; }
        let n = net::read(fd, buf, 4096); if n < 0 { return 3; } if n == 0 { break; }
    }
    var decoded = str(""); let rc = decode_body(buf, decoded); if rc != 0 { return rc; }
    return events(decoded, tools, entry, out, Tool);
}
fn send_chat<Tool>(client: Client&, port: i64, model: const u8[:], prompt: const u8[:], out: u8[>..]&) -> i64 {
    if port <= 0 || port > 65535 || model.len == 0 || model.len > 256 || prompt.len == 0 || prompt.len > 65536 || client.count < 0 { return 1; }
    let i = reserve_call(client); if i < 0 { return 2; }
    var entry = Entry { .. }; let rc = exchange(port, model, prompt, client.tools, entry, out, Tool); entry.status = rc; client.log[i] = entry; return rc;
}

fn reserve_call(client: Client&) -> i64 {
    if client.requests <= 0 || client.count < 0 || client.count >= 128 { return -1; }
    let i = client.count; client.count += 1; client.requests -= 1; return i;
}
