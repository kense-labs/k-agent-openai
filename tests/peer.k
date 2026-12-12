import std;
import os;
import net;
fn main() {
    let l = net::listen_tcp("127.0.0.1", 0); assert(l > 0); defer net::close(l); print(net::local_port(l)); flush_stdout();
    let word = "data: {\"choices\":[{\"delta\":{\"content\":\"你\"}}]}\n\n";
    let next = "data: {\"choices\":[{\"delta\":{\"content\":\"好\"}}]}\r\n\r\n";
    let call = "data: {\"choices\":[{\"delta\":{\"tool_calls\":[{\"index\":0,\"function\":{\"name\":\"demo\",\"arguments\":\"{\"}}]}}]}\n\n";
    let tail = "data: {\"choices\":[{\"delta\":{\"tool_calls\":[{\"index\":0,\"function\":{\"arguments\":\"}\"}}]}}]}\n\n";
    let done = "data: [DONE]\n\n";
    for i in 3 {
        let fd = net::accept(l, 6000); assert(fd > 0); defer net::close(fd); assert(net::set_timeout(fd, 3000, 3000));
        var req = str(""); while find(req, "}]}") < 0 { assert(net::read(fd, req, 4096) > 0 && req.len < 8192); }
        assert(starts_with(req, "POST /v1/chat/completions HTTP/1.1") && find(req, "\"stream\":true") >= 0 && find(req, "hi\\\"K") >= 0);
        if i == 0 {
            let body = str(word, next, done);
            assert(net::write_all(fd, "HTTP/1.1 200 OK\r\nTransfer-Encoding: chunked\r\nContent-Type: text/event-stream\r\nConnection: close\r\n\r\n"));
            for j in body.len { assert(net::write_all(fd, "1\r\n") && net::write_all(fd, body[j..j + 1]) && net::write_all(fd, "\r\n")); }
            assert(net::write_all(fd, "0\r\n\r\n"));
        } else {
            let body = str(word, call, tail, if i == 1 { done } else { "" });
            assert(net::write_all(fd, str("HTTP/1.1 200 OK\r\nContent-Length: ", body.len, "\r\nConnection: close\r\n\r\n", body)));
        }
    }
    assert(net::poll_read(l, 250) == 0);
}
