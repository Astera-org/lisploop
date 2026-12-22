#pragma once
#include <cctype>
#include <cstdint>
#include <cstdlib>
#include <string>
#include <unordered_map>
#include <utility>
#include <vector>

namespace v2viz {

// Minimal self-contained JSON value & parser (zero third-party dependencies).
struct Json {
    enum class Type : uint8_t { Null, Bool, Number, String, Array, Object };
    Type type = Type::Null;
    bool b = false;
    double num = 0.0;
    std::string str;
    std::vector<Json> arr;
    std::unordered_map<std::string, Json> obj;

    bool isNull() const { return type == Type::Null; }
    bool isBool() const { return type == Type::Bool; }
    bool isNum() const { return type == Type::Number; }
    bool isStr() const { return type == Type::String; }
    bool isArr() const { return type == Type::Array; }
    bool isObj() const { return type == Type::Object; }

    const Json* get(const std::string& k) const {
        if (type != Type::Object) return nullptr;
        auto it = obj.find(k);
        return it == obj.end() ? nullptr : &it->second;
    }

    std::string getStr(const std::string& k, const std::string& def = "") const {
        const Json* v = get(k);
        return (v && v->isStr()) ? v->str : def;
    }
    double getNum(const std::string& k, double def = 0.0) const {
        const Json* v = get(k);
        return (v && v->isNum()) ? v->num : def;
    }
    int64_t getInt(const std::string& k, int64_t def = 0) const {
        const Json* v = get(k);
        return (v && v->isNum()) ? static_cast<int64_t>(v->num) : def;
    }
    bool getBool(const std::string& k, bool def = false) const {
        const Json* v = get(k);
        return (v && v->isBool()) ? v->b : def;
    }
    bool hasNonNull(const std::string& k) const {
        const Json* v = get(k);
        return v && !v->isNull();
    }
};

class JsonParser {
public:
    explicit JsonParser(const std::string& s) : s_(s), n_(s.size()) {}

    bool parse(Json& out) {
        skipWs();
        if (!parseValue(out)) return false;
        skipWs();
        return pos_ <= n_;
    }

private:
    const std::string& s_;
    size_t n_ = 0;
    size_t pos_ = 0;

    void skipWs() {
        while (pos_ < n_ && (s_[pos_] == ' ' || s_[pos_] == '\t' || s_[pos_] == '\r' || s_[pos_] == '\n'))
            ++pos_;
    }

    bool parseValue(Json& out) {
        skipWs();
        if (pos_ >= n_) return false;
        char c = s_[pos_];
        if (c == '{') return parseObject(out);
        if (c == '[') return parseArray(out);
        if (c == '"') {
            out.type = Json::Type::String;
            return parseString(out.str);
        }
        if (c == 't' && pos_ + 4 <= n_ && s_.compare(pos_, 4, "true") == 0) {
            pos_ += 4; out.type = Json::Type::Bool; out.b = true; return true;
        }
        if (c == 'f' && pos_ + 5 <= n_ && s_.compare(pos_, 5, "false") == 0) {
            pos_ += 5; out.type = Json::Type::Bool; out.b = false; return true;
        }
        if (c == 'n' && pos_ + 4 <= n_ && s_.compare(pos_, 4, "null") == 0) {
            pos_ += 4; out.type = Json::Type::Null; return true;
        }
        if (c == '-' || (c >= '0' && c <= '9')) return parseNumber(out);
        return false;
    }

    bool parseString(std::string& out) {
        if (pos_ >= n_ || s_[pos_] != '"') return false;
        ++pos_;
        out.clear();
        while (pos_ < n_) {
            char c = s_[pos_++];
            if (c == '"') return true;
            if (c == '\\') {
                if (pos_ >= n_) return false;
                char e = s_[pos_++];
                switch (e) {
                    case '"': out.push_back('"'); break;
                    case '\\': out.push_back('\\'); break;
                    case '/': out.push_back('/'); break;
                    case 'n': out.push_back('\n'); break;
                    case 'r': out.push_back('\r'); break;
                    case 't': out.push_back('\t'); break;
                    case 'b': out.push_back('\b'); break;
                    case 'f': out.push_back('\f'); break;
                    case 'u':
                        if (pos_ + 4 <= n_) {
                            unsigned int code = 0;
                            for (int i = 0; i < 4; ++i) {
                                char h = s_[pos_++];
                                code <<= 4;
                                if (h >= '0' && h <= '9') code |= (h - '0');
                                else if (h >= 'a' && h <= 'f') code |= (h - 'a' + 10);
                                else if (h >= 'A' && h <= 'F') code |= (h - 'A' + 10);
                            }
                            if (code < 128) out.push_back(static_cast<char>(code));
                            else out.push_back('?');
                        }
                        break;
                    default: out.push_back(e); break;
                }
            } else {
                out.push_back(c);
            }
        }
        return false;
    }

    bool parseNumber(Json& out) {
        const char* start = s_.c_str() + pos_;
        char* end = nullptr;
        double v = std::strtod(start, &end);
        if (end == start) return false;
        pos_ = static_cast<size_t>(end - s_.c_str());
        out.type = Json::Type::Number;
        out.num = v;
        return true;
    }

    bool parseArray(Json& out) {
        ++pos_; // '['
        out.type = Json::Type::Array;
        out.arr.clear();
        skipWs();
        if (pos_ < n_ && s_[pos_] == ']') { ++pos_; return true; }
        while (pos_ < n_) {
            Json elem;
            if (!parseValue(elem)) return false;
            out.arr.push_back(std::move(elem));
            skipWs();
            if (pos_ < n_ && s_[pos_] == ',') { ++pos_; continue; }
            if (pos_ < n_ && s_[pos_] == ']') { ++pos_; return true; }
            return false;
        }
        return false;
    }

    bool parseObject(Json& out) {
        ++pos_; // '{'
        out.type = Json::Type::Object;
        out.obj.clear();
        skipWs();
        if (pos_ < n_ && s_[pos_] == '}') { ++pos_; return true; }
        while (pos_ < n_) {
            skipWs();
            std::string key;
            if (!parseString(key)) return false;
            skipWs();
            if (pos_ >= n_ || s_[pos_] != ':') return false;
            ++pos_;
            Json val;
            if (!parseValue(val)) return false;
            out.obj.emplace(std::move(key), std::move(val));
            skipWs();
            if (pos_ < n_ && s_[pos_] == ',') { ++pos_; continue; }
            if (pos_ < n_ && s_[pos_] == '}') { ++pos_; return true; }
            return false;
        }
        return false;
    }
};

inline bool parseJsonLine(const std::string& line, Json& out) {
    JsonParser p(line);
    return p.parse(out);
}

} // namespace v2viz
