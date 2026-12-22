#pragma once
#include "json_mini.hpp"
#include <string>

namespace v2viz {

// Lightweight POSIX TCP client for viz/tap.lisp's (start-viz-server :port 7420).
class LiveClient {
public:
    LiveClient() = default;
    ~LiveClient() { disconnect(); }

    bool connectTo(const std::string& host, int port);
    void disconnect();
    bool connected() const { return fd_ >= 0; }

    bool sendSexpCommand(const std::string& sexp_line, Json& out_resp, std::string& err);

private:
    int fd_ = -1;
};

} // namespace v2viz
