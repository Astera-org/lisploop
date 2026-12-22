#include "gl_loader.hpp"
#include <cstdio>

namespace v2viz {

#define V2_GL_DEF(Type, Name) Type p_##Name = nullptr;
V2_GL_LIST(V2_GL_DEF)
#undef V2_GL_DEF

bool loadGLFunctions(GLProcLoader loader) {
    bool ok = true;
#define V2_GL_LOAD(Type, Name) \
    p_##Name = reinterpret_cast<Type>(loader(#Name)); \
    if (!p_##Name) { std::fprintf(stderr, "[gl_loader] missing %s\n", #Name); ok = false; }
    V2_GL_LIST(V2_GL_LOAD)
#undef V2_GL_LOAD
    return ok;
}

} // namespace v2viz
