import std;
import agent_openai from "..";
import net;
import os;
var hits = 0;
fn fail(name: const u8[:], args: const u8[:]) -> bool { assert(name == "demo" && args == "{}"); hits += 1; return false; }
fn main() {
    let server = proc_spawn_ex("k\0run\0tests/peer.k\0\0", "", "", true, "", true, false); assert(server > 0); defer proc_close(server);
    var port = str(""); for tick in 500 { let flags = proc_poll(server, 20); if (flags & 1) != 0 { let n = proc_read_out(server, port, 80); if n > 0 && contains(port, 10) { break; } } }
    assert(port.len > 0);
    let p, ok = parse_int(trim(port)); assert(ok);
    var c = agent_openai::Client { requests: 2, tools: 1, .. }; var d = agent_openai::Client { requests: 1, tools: 1, .. }; var out = str("");
    assert(agent_openai::send_chat(c, p, "offline", "hi\"K", out, fail) == 0 && out[..] == "你好" && c.log[0].events == 2);
    assert(agent_openai::openai_diagnostic(agent_openai::send_chat(c, p, "offline", "hi\"K", out, fail)) == "tool failed" && hits == 1 && c.tools == 0 && c.log[1].status == 5);
    assert(agent_openai::send_chat(d, p, "offline", "hi\"K", out, fail) == 4 && d.tools == 1 && hits == 1);
    assert(agent_openai::send_chat(c, p, "offline", "hi\"K", out, fail) == 2 && c.count == 2 && out[..] == "你好");
    assert(proc_wait(server) == 0); print("E2E OK");
}
