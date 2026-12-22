#include "live_client.hpp"
#include <arpa/inet.h>
#include <netinet/in.h>
#include <sys/socket.h>
#include <unistd.h>
#include <cstring>

namespace v2viz {

bool LiveClient::connectTo(const std::string& host, int port) {
    disconnect();
    int fd = ::socket(AF_INET, SOCK_STREAM, 0);
    if (fd < 0) return false;
    sockaddr_in addr{};
    addr.sin_family = AF_INET;
    addr.sin_port = htons(static_cast<uint16_t>(port));
    if (::inet_pton(AF_INET, host.c_str(), &addr.sin_addr) <= 0) {
        ::close(fd);
        return false;
    }
    if (::connect(fd, reinterpret_cast<sockaddr*>(&addr), sizeof(addr)) < 0) {
        ::close(fd);
        return false;
    }
    fd_ = fd;
    return true;
}

void LiveClient::disconnect() {
    if (fd_ >= 0) {
        ::close(fd_);
        fd_ = -1;
    }
}

bool LiveClient::sendSexpCommand(const std::string& sexp_line, Json& out_resp, std::string& err) {
    if (fd_ < 0) { err = "Not connected"; return false; }
    std::string wire = sexp_line;
    if (wire.empty() || wire.back() != '\n') wire.push_back('\n');
    size_t sent = 0;
    while (sent < wire.size()) {
        ssize_t n = ::send(fd_, wire.data() + sent, wire.size() - sent, 0);
        if (n <= 0) { disconnect(); err = "Socket send failed"; return false; }
        sent += static_cast<size_t>(n);
    }
    std::string line;
    char ch = 0;
    while (true) {
        ssize_t n = ::recv(fd_, &ch, 1, 0);
        if (n <= 0) { disconnect(); err = "Socket closed"; return false; }
        if (ch == '\n') break;
        if (ch != '\r') line.push_back(ch);
    }
    if (!parseJsonLine(line, out_resp)) {
        err = "Invalid JSON response: " + line;
        return false;
    }
    return true;
}

} // namespace v2viz
